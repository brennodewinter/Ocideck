// NOTICE: This file was modified by the OciDeck project.
// Original: desktop_multi_window (c) 2021 Mixin, Apache License 2.0 (see
// ../LICENSE), commit 0c9aa50455106503cacfdb54ef1acfd217af2614.
// Change: let GTK tear down the FlView with its window on destroy.
// Change (2026-11-10): prepare a GTK overlay for native video without reparenting FlView.
// Change: keep one reusable Wayland audience window alive between presentations.
// Modification notice per Apache-2.0 section 4(b); see ../MODIFICATIONS.md.

#include "multi_window_manager.h"

#include <iomanip>
#include <random>
#include <sstream>

#include "desktop_multi_window_plugin_internal.h"
#include "flutter_window.h"
#include "include/desktop_multi_window/desktop_multi_window_plugin.h"
#include "window_configuration.h"
#ifdef GDK_WINDOWING_WAYLAND
#include <gdk/gdkwayland.h>
#endif
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

namespace {

std::string GenerateWindowId() {
  std::random_device rd;
  std::mt19937_64 gen(rd());
  std::uniform_int_distribution<uint64_t> dis;

  uint64_t part1 = dis(gen);
  uint64_t part2 = dis(gen);

  part1 = (part1 & 0xFFFFFFFFFFFF0FFFULL) | 0x0000000000004000ULL;
  part2 = (part2 & 0x3FFFFFFFFFFFFFFFULL) | 0x8000000000000000ULL;

  char uuid_str[37];
  snprintf(uuid_str, sizeof(uuid_str), "%08x-%04x-%04x-%04x-%012llx",
           static_cast<uint32_t>(part1 >> 32),
           static_cast<uint16_t>(part1 >> 16), static_cast<uint16_t>(part1),
           static_cast<uint16_t>(part2 >> 48), part2 & 0xFFFFFFFFFFFFULL);

  return std::string(uuid_str);
}

WindowCreatedCallback _g_window_created_callback = nullptr;

}  // namespace

// static
MultiWindowManager* MultiWindowManager::Instance() {
  static auto manager = std::make_shared<MultiWindowManager>();
  return manager.get();
}

MultiWindowManager::MultiWindowManager() : windows_() {}

MultiWindowManager::~MultiWindowManager() = default;

std::string MultiWindowManager::Create(FlValue* args, bool reusable_wayland) {
  if (reusable_wayland) {
#ifdef GDK_WINDOWING_WAYLAND
    GdkDisplay* display = gdk_display_get_default();
    if (display == nullptr || !GDK_IS_WAYLAND_DISPLAY(display) ||
        main_window_ids_.empty()) {
      return {};
    }
#else
    return {};
#endif
    if (!reusable_wayland_window_id_.empty()) {
      return reusable_wayland_window_id_;
    }
  }

  WindowConfiguration config = WindowConfiguration::FromFlValue(args);
  std::string window_id = GenerateWindowId();

  // Create GTK window
  GtkApplication* app = GTK_APPLICATION(g_application_get_default());
  GtkWindow* window = GTK_WINDOW(gtk_application_window_new(app));
  gtk_application_add_window(app, window);

  gboolean use_header_bar = TRUE;
#ifdef GDK_WINDOWING_X11
  GdkScreen* screen = gtk_window_get_screen(window);
  if (GDK_IS_X11_SCREEN(screen)) {
    const gchar* wm_name = gdk_x11_screen_get_window_manager_name(screen);
    if (g_strcmp0(wm_name, "GNOME Shell") != 0) {
      use_header_bar = FALSE;
    }
  }
#endif
  if (use_header_bar) {
    GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
    gtk_widget_show(GTK_WIDGET(header_bar));
    gtk_header_bar_set_title(header_bar, "");
    gtk_header_bar_set_show_close_button(header_bar, TRUE);
    gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));
  } else {
    gtk_window_set_title(window, "");
  }

  gtk_window_set_default_size(window, 1280, 720);

  gtk_window_set_title(window, "");
  if (reusable_wayland || config.hidden_at_launch) {
    gtk_widget_realize(GTK_WIDGET(window));
  } else {
    gtk_widget_show(GTK_WIDGET(window));
  }

  // Create FlutterWindow instance
  auto w = std::make_unique<FlutterWindow>(window_id, config.arguments,
                                          GTK_WIDGET(window), reusable_wayland);
  windows_[window_id] = std::move(w);
  if (reusable_wayland) {
    reusable_wayland_window_id_ = window_id;
    if (!observes_shutdown_) {
      // SystemNavigator.pop can end the GTK loop without destroying the main
      // window. In that case teardown belongs to application shutdown.
      g_signal_connect_after(
          app, "shutdown", G_CALLBACK(+[](GApplication*, gpointer) {
            MultiWindowManager::Instance()->DestroyReusableWaylandWindow();
          }), nullptr);
      observes_shutdown_ = true;
    }
  }

  // Setup Flutter project
  g_autoptr(FlDartProject) project = fl_dart_project_new();
  const char* entrypoint_args[] = {"multi_window", window_id.c_str(),
                                   config.arguments.c_str(), nullptr};
  fl_dart_project_set_dart_entrypoint_arguments(
      project, const_cast<char**>(entrypoint_args));

  // Create Flutter view
  auto fl_view = fl_view_new(project);
  gtk_widget_show(GTK_WIDGET(fl_view));
  // Keep the Flutter graphics surface in one parent for its entire lifetime.
  // Native webviews are positioned in a sibling layer, prepared before realize.
  GtkWidget* video_overlay = gtk_overlay_new();
  GtkWidget* webview_layer = gtk_fixed_new();
  gtk_container_add(GTK_CONTAINER(video_overlay), GTK_WIDGET(fl_view));
  gtk_overlay_add_overlay(GTK_OVERLAY(video_overlay), webview_layer);
  // Empty overlay space must reach Flutter; native webview children still get input.
  gtk_overlay_set_overlay_pass_through(GTK_OVERLAY(video_overlay), webview_layer, TRUE);
  gtk_widget_show(webview_layer);
  gtk_widget_show(video_overlay);
  g_object_set_data(G_OBJECT(window), "ocideck-webview-container", webview_layer);
  gtk_container_add(GTK_CONTAINER(window), video_overlay);

  // Issues from flutter/engine: https://github.com/flutter/engine/pull/40033
  // Prevent delete-event from flutter engine shell, which will quit the whole
  // appplication when the window is closed. this can be done by
  // [window_manager] plugin, but we need it here if user is not using that
  // plugin.
  if (reusable_wayland) {
    // Consume the compositor close request so Dart can blank the audience
    // before hiding it. Flutter's own handler asks to close the application.
    g_signal_connect(
        window, "delete-event",
        G_CALLBACK(+[](GtkWidget*, GdkEvent*, gpointer data) -> gboolean {
          auto* audience = static_cast<FlutterWindow*>(data);
          audience->NotifyWindowEvent("onReusableAudienceClosed", nullptr);
          return TRUE;
        }), windows_[window_id].get());
  } else {
    guint handler_id = g_signal_handler_find(window, G_SIGNAL_MATCH_DATA, 0, 0,
                                            NULL, NULL, fl_view);
    if (handler_id > 0) {
      g_signal_handler_disconnect(window, handler_id);
    }
  }

  // Call window created callback
  if (_g_window_created_callback) {
    _g_window_created_callback(FL_PLUGIN_REGISTRY(fl_view));
  }

  ObserveWindowClose(window_id, window);
  // Register plugin
  g_autoptr(FlPluginRegistrar) desktop_multi_window_registrar =
      fl_plugin_registry_get_registrar_for_plugin(FL_PLUGIN_REGISTRY(fl_view),
                                                  "DesktopMultiWindowPlugin");

  desktop_multi_window_plugin_register_with_registrar_internal(
      desktop_multi_window_registrar, windows_[window_id].get());

  if (reusable_wayland) {
    // Start the audience isolate while hidden so the presenter can prepare
    // the session before coverScreen maps the window. Flutter connects its
    // delete handler during realize, after our audience handler above.
    gtk_widget_realize(GTK_WIDGET(fl_view));
    const guint delete_signal = g_signal_lookup("delete-event", GTK_TYPE_WIDGET);
    g_signal_handlers_disconnect_matched(
        window, static_cast<GSignalMatchType>(G_SIGNAL_MATCH_ID | G_SIGNAL_MATCH_DATA),
        delete_signal, 0, nullptr, nullptr, fl_view);
  }

  gtk_widget_grab_focus(GTK_WIDGET(fl_view));

  // Notify all windows about the change
  NotifyWindowsChanged();

  return window_id;
}

void MultiWindowManager::AttachMainWindow(GtkWidget* window_widget,
                                          FlPluginRegistrar* registrar) {
  // check window widget is in windows_
  for (const auto& pair : windows_) {
    if (pair.second->GetWindow() == GTK_WINDOW(window_widget)) {
      return;
    }
  }

  const std::string main_window_id = GenerateWindowId();
  auto window =
      std::make_unique<FlutterWindow>(main_window_id, "", window_widget);
  windows_[main_window_id] = std::move(window);
  main_window_ids_.insert(main_window_id);

  ObserveWindowClose(main_window_id, GTK_WINDOW(window_widget));
  desktop_multi_window_plugin_register_with_registrar_internal(
      registrar, windows_[main_window_id].get());

  // Notify all windows about the change
  NotifyWindowsChanged();
}

void MultiWindowManager::ObserveWindowClose(const std::string& window_id,
                                            GtkWindow* window) {
  g_signal_connect(
      GTK_WIDGET(window), "destroy",
      G_CALLBACK(+[](GtkWidget* widget, gpointer arg) {
        auto* window_id_ptr = static_cast<std::string*>(arg);

        // Let GTK tear down the FlView with the window; manually removing the
        // view first triggers FlutterEngineRemoveView errors on Linux.
        MultiWindowManager::Instance()->RemoveWindow(*window_id_ptr);
        delete window_id_ptr;
      }),
      new std::string(window_id));
}

FlutterWindow* MultiWindowManager::GetWindow(const std::string& window_id) {
  auto it = windows_.find(window_id);
  if (it != windows_.end()) {
    return it->second.get();
  }
  return nullptr;
}

FlValue* MultiWindowManager::GetAllWindows() {
  g_autoptr(FlValue) windows = fl_value_new_list();
  for (const auto& pair : windows_) {
    g_autoptr(FlValue) window_info = fl_value_new_map();
    fl_value_set_string_take(
        window_info, "windowId",
        fl_value_new_string(pair.second->GetWindowId().c_str()));
    fl_value_set_string_take(
        window_info, "windowArgument",
        fl_value_new_string(pair.second->GetWindowArgument().c_str()));
    fl_value_append_take(windows, fl_value_ref(window_info));
  }
  return fl_value_ref(windows);
}

std::vector<std::string> MultiWindowManager::GetAllWindowIds() {
  std::vector<std::string> window_ids;
  for (const auto& pair : windows_) {
    window_ids.push_back(pair.first);
  }
  return window_ids;
}

void MultiWindowManager::NotifyWindowsChanged() {
  auto window_ids = GetAllWindowIds();

  g_autoptr(FlValue) window_ids_list = fl_value_new_list();
  for (const auto& id : window_ids) {
    fl_value_append_take(window_ids_list, fl_value_new_string(id.c_str()));
  }

  g_autoptr(FlValue) data = fl_value_new_map();
  fl_value_set_string_take(data, "windowIds", fl_value_ref(window_ids_list));

  for (const auto& pair : windows_) {
    pair.second->NotifyWindowEvent("onWindowsChanged", data);
  }
}

void MultiWindowManager::RemoveWindow(const std::string& window_id) {
  const bool removed_main = main_window_ids_.erase(window_id) != 0;
  if (window_id == reusable_wayland_window_id_) {
    reusable_wayland_window_id_.clear();
  }
  g_warning("RemoveWindow: %s", window_id.c_str());
  windows_.erase(window_id);
  NotifyWindowsChanged();
  if (removed_main && main_window_ids_.empty() &&
      !reusable_wayland_window_id_.empty()) {
    // Let GTK finish destroying the last main view before destroying its
    // secondary engine. The GtkApplicationWindow keeps this idle runnable.
    g_idle_add(
        +[](gpointer) -> gboolean {
          auto* manager = MultiWindowManager::Instance();
          if (manager->main_window_ids_.empty()) {
            manager->DestroyReusableWaylandWindow();
          }
          return G_SOURCE_REMOVE;
        }, nullptr);
  }
}

void MultiWindowManager::DestroyReusableWaylandWindow() {
  auto* audience = GetWindow(reusable_wayland_window_id_);
  if (audience != nullptr) {
    gtk_widget_destroy(GTK_WIDGET(audience->GetWindow()));
  }
}

void desktop_multi_window_plugin_set_window_created_callback(
    WindowCreatedCallback callback) {
  _g_window_created_callback = callback;
}
