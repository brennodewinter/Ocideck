#include "my_application.h"

#include <string.h>

#include <epoxy/egl.h>
#include <flutter_linux/flutter_linux.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include "desktop_multi_window/desktop_multi_window_plugin.h"
#include "flutter/generated_plugin_registrant.h"
#include "presentation_window.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  // The clipboard write path: the pasteboard package has no Linux branch for
  // writeImage, so the Dart side calls this channel instead (issue #758).
  FlMethodChannel* clipboard_channel;
  FlMethodChannel* trash_channel;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

static void set_window_icon(GtkWindow* window) {
  gtk_window_set_default_icon_name(APPLICATION_ID);
  if (g_getenv("FLATPAK_ID") != nullptr) {
    gtk_window_set_icon_name(window, APPLICATION_ID);
    return;
  }

  g_autofree gchar* executable_path = g_file_read_link("/proc/self/exe", nullptr);
  if (executable_path == nullptr) {
    return;
  }

  g_autofree gchar* executable_dir = g_path_get_dirname(executable_path);
  g_autofree gchar* icon_path =
      g_build_filename(executable_dir, "data", "icons", "app_icon.png", nullptr);
  gtk_window_set_icon_from_file(window, icon_path, nullptr);
}

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  GtkWidget* top_level = gtk_widget_get_toplevel(GTK_WIDGET(view));
  gtk_widget_show(top_level);

  // Apply the minimum after the first frame so Wayland has mapped the
  // Flutter subsurface before it receives window geometry constraints.
  if (GTK_IS_WINDOW(top_level)) {
    GdkGeometry geometry = {};
    geometry.min_width = 1000;
    geometry.min_height = 650;
    gtk_window_set_geometry_hints(GTK_WINDOW(top_level), nullptr, &geometry,
                                  GDK_HINT_MIN_SIZE);
  }
}

static void schedule_renderer_rebuild(FlView* view);
static GtkWidget* find_renderer(FlView* view, const gchar* type_name);

static void window_method_call_cb(FlMethodChannel* channel,
                                  FlMethodCall* method_call,
                                  gpointer user_data) {
  GtkWindow* window = GTK_WINDOW(user_data);
  const gchar* method = fl_method_call_get_name(method_call);
  if (strcmp(method, "getPresentationWindowCenter") == 0) {
    double center[2];
    GdkWindow* surface = gtk_widget_get_window(GTK_WIDGET(window));
    g_autoptr(FlValue) result = PresentationWindowCenter(surface, center)
                                    ? fl_value_new_float_list(center, 2)
                                    : fl_value_new_null();
    fl_method_call_respond_success(method_call, result, nullptr);
    return;
  }
  if (strcmp(method, "activate") != 0) {
    fl_method_call_respond_not_implemented(method_call, nullptr);
    return;
  }

  // Leave the initial show to the first-frame handler if startup is in progress.
  if (gtk_widget_get_visible(GTK_WIDGET(window))) {
    GdkWindow* gdk_window = gtk_widget_get_window(GTK_WIDGET(window));
    const gboolean was_iconified =
        gdk_window != nullptr &&
        (gdk_window_get_state(gdk_window) & GDK_WINDOW_STATE_ICONIFIED) != 0;
    gtk_window_deiconify(window);
    gtk_window_present(window);
    FlView* view = FL_VIEW(
        g_object_get_data(G_OBJECT(window), "ocideck-flutter-view"));
    // X11 loses its cached GL frame when the window is iconified, while the
    // Wayland subsurface can remain attached to a stale surface after restore.
    if (view != nullptr && was_iconified) {
      schedule_renderer_rebuild(view);
    }
  }
  fl_method_call_respond_success(method_call, nullptr, nullptr);
}

// Puts encoded image bytes (PNG/JPEG/…) on the GTK clipboard as a pixbuf.
// Returns whether the bytes decoded to an image and were handed to GTK; a
// false result is what the Dart side reports to the user as a failed copy.
static gboolean write_image_to_clipboard(const uint8_t* bytes, size_t length) {
  GdkPixbufLoader* loader = gdk_pixbuf_loader_new();
  gboolean decoded = gdk_pixbuf_loader_write(loader, bytes, length, nullptr);
  // Always close the loader: required before reading the pixbuf, and it
  // releases the decoder state on the failure path too.
  decoded = gdk_pixbuf_loader_close(loader, nullptr) && decoded;
  GdkPixbuf* pixbuf =
      decoded ? gdk_pixbuf_loader_get_pixbuf(loader) : nullptr;
  if (pixbuf != nullptr) {
    GtkClipboard* clipboard = gtk_clipboard_get(GDK_SELECTION_CLIPBOARD);
    gtk_clipboard_set_image(clipboard, pixbuf);
    // Ask the clipboard manager (if any) to keep the content after exit.
    gtk_clipboard_store(clipboard);
  }
  g_object_unref(loader);
  return pixbuf != nullptr;
}

// Zet klembordinhoud naar UTF-8. Chromium op Linux levert text/html soms
// als UTF-16 (met of zonder BOM); de Dart-kant verwacht een gewone string.
static gchar* selection_to_utf8(const guchar* data, gint length) {
  if (data == nullptr || length <= 0) {
    return nullptr;
  }
  if (length >= 2 && data[0] == 0xFF && data[1] == 0xFE) {
    return g_utf16_to_utf8(reinterpret_cast<const gunichar2*>(data + 2),
                           (length - 2) / 2, nullptr, nullptr, nullptr);
  }
  if (length >= 2 && data[0] == 0xFE && data[1] == 0xFF) {
    const gint units = (length - 2) / 2;
    g_autofree gunichar2* swapped = static_cast<gunichar2*>(
        g_malloc(static_cast<gsize>(units) * sizeof(gunichar2)));
    const guchar* src = data + 2;
    for (gint i = 0; i < units; i++) {
      swapped[i] = static_cast<gunichar2>((src[2 * i] << 8) | src[2 * i + 1]);
    }
    return g_utf16_to_utf8(swapped, units, nullptr, nullptr, nullptr);
  }
  return g_strndup(reinterpret_cast<const gchar*>(data),
                   static_cast<gsize>(length));
}

// HTML-variant van het GTK-klembord. Het pasteboard-pakket leest die op
// Linux niet; webeditors zetten de neststructuur hier neer (#1595).
static gchar* read_html_from_clipboard() {
  GtkClipboard* clipboard = gtk_clipboard_get(GDK_SELECTION_CLIPBOARD);
  const char* atoms[] = {"text/html", "TEXT/HTML"};
  for (gsize i = 0; i < G_N_ELEMENTS(atoms); i++) {
    GdkAtom atom = gdk_atom_intern(atoms[i], FALSE);
    GtkSelectionData* sel = gtk_clipboard_wait_for_contents(clipboard, atom);
    if (sel == nullptr) {
      continue;
    }
    const guchar* data = gtk_selection_data_get_data(sel);
    const gint length = gtk_selection_data_get_length(sel);
    gchar* out = selection_to_utf8(data, length);
    gtk_selection_data_free(sel);
    if (out != nullptr && out[0] != '\0') {
      return out;
    }
    g_free(out);
  }
  return nullptr;
}

// Handles calls on the ocideck/clipboard channel (see ImageService in Dart).
static void clipboard_method_call_cb(FlMethodChannel* channel,
                                     FlMethodCall* method_call,
                                     gpointer user_data) {
  g_autoptr(FlMethodResponse) response = nullptr;
  if (strcmp(fl_method_call_get_name(method_call), "writeImage") == 0) {
    FlValue* args = fl_method_call_get_args(method_call);
    if (args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_UINT8_LIST) {
      gboolean ok = write_image_to_clipboard(fl_value_get_uint8_list(args),
                                             fl_value_get_length(args));
      g_autoptr(FlValue) result = fl_value_new_bool(ok);
      response = FL_METHOD_RESPONSE(fl_method_success_response_new(result));
    } else {
      response = FL_METHOD_RESPONSE(fl_method_error_response_new(
          "bad-args", "writeImage expects a byte list", nullptr));
    }
  } else if (strcmp(fl_method_call_get_name(method_call), "html") == 0) {
    g_autofree gchar* html = read_html_from_clipboard();
    g_autoptr(FlValue) result =
        html != nullptr ? fl_value_new_string(html) : fl_value_new_null();
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(result));
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }
  fl_method_call_respond(method_call, response, nullptr);
}

static void trash_method_call_cb(FlMethodChannel*, FlMethodCall* call,
                                 gpointer) {
  g_autoptr(FlMethodResponse) response = nullptr;
  if (strcmp(fl_method_call_get_name(call), "recycle") != 0) {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  } else {
    FlValue* args = fl_method_call_get_args(call);
    FlValue* path = args && fl_value_get_type(args) == FL_VALUE_TYPE_MAP
                        ? fl_value_lookup_string(args, "path")
                        : nullptr;
    if (path && fl_value_get_type(path) == FL_VALUE_TYPE_STRING &&
        g_path_is_absolute(fl_value_get_string(path))) {
      g_autoptr(GFile) file = g_file_new_for_path(fl_value_get_string(path));
      g_file_trash_async(
          file, G_PRIORITY_DEFAULT, nullptr,
          [](GObject* source, GAsyncResult* finished, gpointer data) {
            g_autoptr(FlMethodCall) pending = FL_METHOD_CALL(data);
            g_autoptr(GError) error = nullptr;
            g_autoptr(FlValue) result = fl_value_new_bool(
                g_file_trash_finish(G_FILE(source), finished, &error));
            g_autoptr(FlMethodResponse) reply =
                FL_METHOD_RESPONSE(fl_method_success_response_new(result));
            fl_method_call_respond(pending, reply, nullptr);
          },
          g_object_ref(call));
      return;
    }
    response = FL_METHOD_RESPONSE(fl_method_error_response_new(
        "invalid_path", "recycle requires an absolute path", nullptr));
  }
  fl_method_call_respond(call, response, nullptr);
}

// Workaround for Flutter #196476 (issue #3106): on Wayland, Flutter's
// FlViewRendererSubsurface sets the subsurface's buffer scale once when it is
// created and never updates it. GTK can change the widget's scale factor
// later — the window lands on an output with a different scale, or maps at
// one scale and settles on another — and the stale buffer scale leaves the
// content at half or double size in a corner with misaligned input. Cycling
// the renderer when FlView's scale changes recreates the
// subsurface at the current scale. Fails open on X11, the software renderer,
// and Flutter builds without the subsurface type. Remove once the engine
// applies scale changes itself.
struct RendererSearch {
  GType type;
  GtkWidget* found;
};

static void find_widget_by_type(GtkWidget* widget, gpointer data) {
  RendererSearch* search = static_cast<RendererSearch*>(data);
  if (search->found != nullptr) {
    return;
  }
  if (G_TYPE_CHECK_INSTANCE_TYPE(widget, search->type)) {
    search->found = widget;
    return;
  }
  if (GTK_IS_CONTAINER(widget)) {
    gtk_container_forall(GTK_CONTAINER(widget), find_widget_by_type, data);
  }
}

static GtkWidget* find_renderer(FlView* view, const gchar* type_name) {
  GType type = g_type_from_name(type_name);
  if (type == 0) {
    return nullptr;
  }
  RendererSearch search{type, nullptr};
  find_widget_by_type(GTK_WIDGET(view), &search);
  return search.found;
}

static void realize_wayland_renderer(GtkWidget* renderer) {
  const EGLContext context = eglGetCurrentContext();
  const EGLDisplay display = eglGetCurrentDisplay();
  const EGLSurface draw = eglGetCurrentSurface(EGL_DRAW);
  const EGLSurface read = eglGetCurrentSurface(EGL_READ);
  gtk_widget_realize(renderer);

  // Flutter 3.50 makes the engine's raster context current while realizing a
  // subsurface compositor. If GTK keeps it bound, the raster thread cannot
  // present to the new surface. Restore GTK's binding before mapping.
  const EGLDisplay restore_display =
      display != EGL_NO_DISPLAY ? display : eglGetCurrentDisplay();
  if (restore_display != EGL_NO_DISPLAY &&
      !eglMakeCurrent(restore_display, draw, read, context)) {
    g_warning(
        "Could not restore the GTK thread's EGL binding after realizing Flutter");
  }
}

// Recreate Flutter's Wayland subsurface renderer after a display-scale change
// or a window restore. This drops stale native surfaces and the renderer
// schedules a fresh frame when realized. FlView's own "realize" handler would
// restart the engine, so block that handler while cycling only the renderer.
static constexpr int kRebuildQueued = 1;
static constexpr int kRebuildOnMap = 2;

static gboolean rebuild_renderer_cb(gpointer user_data) {
  FlView* view = FL_VIEW(user_data);
  g_object_set_data(G_OBJECT(view), "ocideck-renderer-rebuild-pending", nullptr);
  if (gtk_widget_in_destruction(GTK_WIDGET(view))) return G_SOURCE_REMOVE;
  GtkWidget* subsurface = find_renderer(view, "FlViewRendererSubsurface");
  GtkWidget* renderer =
      subsurface != nullptr ? subsurface : find_renderer(view, "FlViewRenderer");
  if (subsurface != nullptr && !gtk_widget_get_mapped(subsurface)) {
    g_object_set_data(G_OBJECT(view), "ocideck-renderer-rebuild-pending",
                      GINT_TO_POINTER(kRebuildOnMap));
    return G_SOURCE_REMOVE;
  }
  if (renderer != nullptr && gtk_widget_get_mapped(renderer)) {
    guint realize = g_signal_lookup("realize", GTK_TYPE_WIDGET);
    GSignalMatchType match = static_cast<GSignalMatchType>(
        G_SIGNAL_MATCH_ID | G_SIGNAL_MATCH_DATA);
    g_signal_handlers_block_matched(renderer, match, realize, 0, nullptr,
                                    nullptr, view);
    gtk_widget_unrealize(renderer);
    if (subsurface != nullptr) {
      realize_wayland_renderer(renderer);
    }
    gtk_widget_map(renderer);
    g_signal_handlers_unblock_matched(renderer, match, realize, 0, nullptr,
                                      nullptr, view);
    if (subsurface != nullptr) {
      // Send fresh window metrics after the raster context is available again.
      // A frame scheduled inside realize may have arrived before its release.
      gtk_widget_queue_resize(renderer);
    }
  }
  return G_SOURCE_REMOVE;
}

static void schedule_renderer_rebuild(FlView* view) {
  if (g_object_get_data(G_OBJECT(view), "ocideck-renderer-rebuild-pending") !=
      nullptr) {
    return;
  }
  g_object_set_data(G_OBJECT(view), "ocideck-renderer-rebuild-pending",
                    GINT_TO_POINTER(kRebuildQueued));
  g_idle_add_full(G_PRIORITY_DEFAULT_IDLE, rebuild_renderer_cb,
                  g_object_ref(view), g_object_unref);
}

// Deferred to the main loop: "notify::scale-factor" can fire deep inside a
// size-allocation pass, where (un)realizing widgets is unsafe.
static void follow_subsurface_scale(FlView* view) {
  GtkWidget* renderer = find_renderer(view, "FlViewRendererSubsurface");
  if (renderer == nullptr) {
    return;
  }
  g_signal_connect_object(
      renderer, "notify::scale-factor",
      G_CALLBACK(+[](FlView* v) {
        schedule_renderer_rebuild(v);
      }), view, G_CONNECT_SWAPPED);
  g_signal_connect_object(
      renderer, "map",
      G_CALLBACK(+[](FlView* v) {
        if (GPOINTER_TO_INT(g_object_get_data(
                G_OBJECT(v), "ocideck-renderer-rebuild-pending")) ==
            kRebuildOnMap) {
          g_object_set_data(G_OBJECT(v), "ocideck-renderer-rebuild-pending",
                            nullptr);
          schedule_renderer_rebuild(v);
        }
      }), view, G_CONNECT_SWAPPED);
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
  set_window_icon(window);

  // Use a header bar when running in GNOME as this is the common style used
  // by applications and is the setup most users will be using (e.g. Ubuntu
  // desktop).
  // If running on X and not using GNOME then just use a traditional title bar
  // in case the window manager does more exotic layout, e.g. tiling.
  // If running on Wayland assume the header bar will work (may need changing
  // if future cases occur).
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
    gtk_header_bar_set_title(header_bar, "ocideck");
    gtk_header_bar_set_show_close_button(header_bar, TRUE);
    gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));
  } else {
    gtk_window_set_title(window, "ocideck");
  }

  gtk_window_set_default_size(window, 1280, 720);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);
  // Impeller's EGL-context botst met GTK3's eigen GL-context op Wayland
  // (Flutter #191775): eglMakeCurrent faalt tijdens een redraw en GDK
  // segfaults in gdk_window_end_draw_frame met rdi=0x0. Skia deelt die
  // context niet en heeft het probleem niet. Terug naar Skia tot het
  // engine-team de EGL-pad oplost. Zie issue #2058.
  fl_dart_project_set_enable_impeller(project, FALSE);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  // Keep the Flutter graphics surface in one parent for its entire lifetime.
  // Native webviews are positioned in a sibling layer, prepared before realize.
  GtkWidget* video_overlay = gtk_overlay_new();
  GtkWidget* webview_layer = gtk_fixed_new();
  gtk_container_add(GTK_CONTAINER(video_overlay), GTK_WIDGET(view));
  gtk_overlay_add_overlay(GTK_OVERLAY(video_overlay), webview_layer);
  // Empty overlay space must reach Flutter; native webview children still get input.
  gtk_overlay_set_overlay_pass_through(GTK_OVERLAY(video_overlay), webview_layer, TRUE);
  gtk_widget_show(webview_layer);
  gtk_widget_show(video_overlay);
  g_object_set_data(G_OBJECT(window), "ocideck-flutter-view", view);
  g_object_set_data(G_OBJECT(window), "ocideck-webview-container", webview_layer);
  gtk_container_add(GTK_CONTAINER(window), video_overlay);

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));
  follow_subsurface_scale(view);

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));
  desktop_multi_window_plugin_set_window_created_callback(
      [](FlPluginRegistry* registry) { fl_register_plugins(registry); });

  // The channel lives on the struct so it survives this scope; disposed with
  // the application.
  FlBinaryMessenger* messenger =
      fl_engine_get_binary_messenger(fl_view_get_engine(view));
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  self->clipboard_channel = fl_method_channel_new(
      messenger, "ocideck/clipboard", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(
      self->clipboard_channel, clipboard_method_call_cb, self, nullptr);

  self->trash_channel = fl_method_channel_new(
      messenger, "ocideck/trash", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(
      self->trash_channel, trash_method_call_cb, nullptr, nullptr);

  // A second launch activates this window, even while the audience window
  // has focus. Remove the handler as soon as its window is destroyed.
  g_autoptr(FlMethodChannel) window_channel = fl_method_channel_new(
      messenger, "ocideck/window", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(
      window_channel, window_method_call_cb, window, nullptr);
  g_signal_connect_object(
      window, "destroy",
      G_CALLBACK(+[](GtkWidget*, FlMethodChannel* channel) {
        fl_method_channel_set_method_call_handler(channel, nullptr, nullptr,
                                                nullptr);
      }),
      window_channel, G_CONNECT_DEFAULT);

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  g_clear_object(&self->clipboard_channel);
  g_clear_object(&self->trash_channel);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_NON_UNIQUE, nullptr));
}
