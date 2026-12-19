// NOTICE: This file was modified by the OciDeck project.
// Original: desktop_multi_window (c) 2021 Mixin, Apache License 2.0 (see
// ../LICENSE), commit 0c9aa50455106503cacfdb54ef1acfd217af2614.
// Change: implemented window_close, window_setFrame and window_coverScreen on GTK.
// Change: confirm audience placement after the X11 window manager maps it.
// Change: republish the X11 role before mapping and retry a wrong output once.
// Change: move a persistently misplaced XWayland audience on Sway (#3687).
// Change: confirm live presenter swaps on Sway before reporting success (#3689).
// Change: tolerate transient monitor-list churn and renumbered monitor objects
// in the placement watch, and give it a fair budget under load (#3730).
// Modification notice per Apache-2.0 section 4(b); see ../MODIFICATIONS.md.

#include "flutter_window.h"
#include "../display_selection.h"
#include "fullscreen_placement.h"

#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#include <gio/gunixsocketaddress.h>
#include <sys/un.h>
#include <unistd.h>
#include "sway_window_move.h"
#endif

#include <cmath>
#include <cstring>
#include <limits>

namespace {

constexpr char kPendingCover[] = "ocideck-pending-cover";

// XWayland may start observing properties after GTK initially sets the role
// at realize time. Send WM_WINDOW_ROLE again before the map request so the
// window manager can apply its assignment rule to this same X11 window.
void MapAudience(GtkWidget* widget) {
  GtkWindow* window = GTK_WINDOW(widget);
  GdkWindow* surface = gtk_widget_get_window(widget);
  const char* role = gtk_window_get_role(window);
  if (surface && role) gdk_window_set_role(surface, role);
  gtk_widget_show(widget);
}

#ifdef GDK_WINDOWING_X11
const char* SwaySocketPath(GdkDisplay* display) {
  const char* path = g_getenv("SWAYSOCK");
  if (!path || !g_path_is_absolute(path) ||
      std::strlen(path) >= sizeof(sockaddr_un::sun_path) ||
      !GDK_IS_X11_DISPLAY(display)) {
    return nullptr;
  }
  return path;
}

// Sway fullscreens XWayland clients in their current workspace, ignoring
// GTK's position request. Move only this window, without installing a rule.
GSocket* RequestSwayMove(GdkWindow* surface, GdkMonitor* target) {
  const char* path = SwaySocketPath(gdk_window_get_display(surface));
  if (!path || !GDK_IS_X11_WINDOW(surface)) return nullptr;
  // GTK 3's X11 backend uses the RandR output name as the monitor model.
  const char* name = gdk_monitor_get_model(target);
  if (!name) return nullptr;
  const auto message =
      SwayWindowMove(gdk_x11_window_get_xid(surface), getpid(), name);
  if (message.empty()) return nullptr;

  g_autoptr(GSocketAddress) address = g_unix_socket_address_new(path);
  g_autoptr(GSocket) socket = g_socket_new(
      G_SOCKET_FAMILY_UNIX, G_SOCKET_TYPE_STREAM, G_SOCKET_PROTOCOL_DEFAULT,
      nullptr);
  if (!socket) return nullptr;
  g_socket_set_blocking(socket, FALSE);
  if (!g_socket_connect(socket, address, nullptr, nullptr) ||
      g_socket_send(socket, message.data(), message.size(), nullptr, nullptr) !=
          static_cast<gssize>(message.size())) {
    return nullptr;
  }
  // Keep the connection alive until placement ends. Only the GTK checks
  // below can confirm the result, regardless of Sway's reply.
  return g_steal_pointer(&socket);
}
#endif

// X11 window managers can miss the first fullscreen request while a newly
// shown or parked window is being mapped. Keep GTK responsive and wait for
// the actual state before telling the presenter it can switch screens.
struct PendingCover {
  GtkWidget* widget;
  GdkMonitor* target;
  FlMethodCall* call;
  gint64 deadline;
  FullscreenPlacement placement;
  GSocket* sway_socket = nullptr;

  ~PendingCover() {
    if (g_object_get_data(G_OBJECT(widget), kPendingCover) == this) {
      g_object_set_data(G_OBJECT(widget), kPendingCover, nullptr);
    }
    g_clear_object(&sway_socket);
    g_object_unref(call);
    g_object_unref(target);
    g_object_unref(widget);
  }
};

gboolean CheckCover(gpointer data) {
  auto* pending = static_cast<PendingCover*>(data);
  GtkWidget* widget = pending->widget;
  GdkWindow* surface = gtk_widget_get_window(widget);
  if (g_object_get_data(G_OBJECT(widget), kPendingCover) != pending ||
      !surface || (!gtk_widget_get_visible(widget) &&
                   !pending->placement.awaiting_remap())) {
    fl_method_call_respond_error(pending->call, "-1", "placement cancelled",
                                 nullptr, nullptr);
    return G_SOURCE_REMOVE;
  }

  GdkDisplay* display = gtk_widget_get_display(widget);
  const gint monitor_count = gdk_display_get_n_monitors(display);
  // Het doel kan kort uit de lijst vallen terwijl de compositor de uitgangen
  // hertelt — bijvoorbeeld na een geslaagde Sway-verplaatsing of bij een
  // omwisseling. Dat is geen mislukte plaatsing: wachten tot de deadline.
  GdkMonitor* target = nullptr;
  int target_index = -1;
  for (int i = 0; i < monitor_count; ++i) {
    if (gdk_display_get_monitor(display, i) == pending->target) {
      target = pending->target;
      target_index = i;
      break;
    }
  }
  // Houdt de compositor dezelfde uitgang maar staat er een vernieuwd object,
  // dan is de RandR-uitgangsnaam (op X11 de monitormodelnaam) de stabiele
  // sleutel. Zonder dit zou monitor_at_window nooit meer gelijk zijn.
  if (target == nullptr && gdk_monitor_get_model(pending->target) != nullptr) {
    for (int i = 0; i < monitor_count; ++i) {
      GdkMonitor* monitor = gdk_display_get_monitor(display, i);
      if (g_strcmp0(gdk_monitor_get_model(monitor),
                    gdk_monitor_get_model(pending->target)) == 0) {
        target = monitor;
        target_index = i;
        break;
      }
    }
  }
  if (g_get_monotonic_time() < pending->deadline) {
    if (target == nullptr) return G_SOURCE_CONTINUE;
    auto action = pending->placement.Check(
        gtk_widget_get_mapped(widget),
        gdk_window_get_state(surface) & GDK_WINDOW_STATE_FULLSCREEN,
        gdk_display_get_monitor_at_window(display, surface) == target);
    using Action = FullscreenPlacement::Action;
    if (action == Action::kPlaced) {
      fl_method_call_respond_success(pending->call, nullptr, nullptr);
      return G_SOURCE_REMOVE;
    }
    GtkWindow* window = GTK_WINDOW(widget);
    if (action == Action::kHide) {
      // Allow the compositor to process the unmap before the next tick.
      // An explicit Hide() meanwhile clears kPendingCover and cancels remap.
      gtk_window_unfullscreen(window);
      gtk_widget_hide(widget);
      gdk_display_flush(display);
    } else if (action == Action::kRemap) {
      GdkRectangle bounds;
      gdk_monitor_get_geometry(target, &bounds);
      if (bounds.width <= 0 || bounds.height <= 0) {
        return G_SOURCE_CONTINUE;
      }
      gtk_window_move(window, bounds.x, bounds.y);
      gtk_window_resize(window, bounds.width, bounds.height);
      MapAudience(widget);
      // Let the new mapping paint before requesting fullscreen again.
      // Otherwise GTK can still report the old fullscreen state.
      gtk_widget_queue_draw(widget);
#ifdef GDK_WINDOWING_X11
    } else if (action == Action::kMove) {
      pending->sway_socket = RequestSwayMove(surface, target);
#endif
    } else if (action == Action::kFullscreen) {
      gtk_window_fullscreen_on_monitor(window, gtk_widget_get_screen(widget),
                                       target_index);
    }
    return G_SOURCE_CONTINUE;
  }
  if (!pending->placement.presenter()) {
    gtk_window_unfullscreen(GTK_WINDOW(widget));
    gtk_widget_hide(widget);
  }
  fl_method_call_respond_error(
      pending->call, "-1",
      pending->placement.presenter()
          ? "presenter not fullscreen on requested display"
          : "audience not fullscreen on requested display",
      nullptr, nullptr);
  return G_SOURCE_REMOVE;
}

void WatchPlacement(GtkWidget* widget, GdkMonitor* target, FlMethodCall* call,
                    FullscreenPlacement::Role role) {
  auto* pending = new PendingCover{
      GTK_WIDGET(g_object_ref(widget)), GDK_MONITOR(g_object_ref(target)),
      FL_METHOD_CALL(g_object_ref(call)),
      // Dart wacht 5 s (presenter_beamer_payload._placementTimeout). Onder
      // belasting snoert de GTK-mainloop timeout-bronnen; 4 s laat de native
      // uitspraak voor die grens landen én geeft de 50 ms-ticks een eerlijke
      // kans op twee opeenvolgende goede samples.
      g_get_monotonic_time() + 4 * G_TIME_SPAN_SECOND, FullscreenPlacement(role)};
  g_object_set_data(G_OBJECT(widget), kPendingCover, pending);
  g_timeout_add_full(G_PRIORITY_DEFAULT, 50, CheckCover, pending,
                     [](gpointer p) { delete static_cast<PendingCover*>(p); });
}

bool ReadExternalArgument(FlValue* arguments) {
  if (arguments == nullptr ||
      fl_value_get_type(arguments) != FL_VALUE_TYPE_MAP) {
    return true;
  }
  FlValue* external = fl_value_lookup_string(arguments, "external");
  if (external == nullptr ||
      fl_value_get_type(external) != FL_VALUE_TYPE_BOOL) {
    return true;
  }
  return fl_value_get_bool(external);
}

gboolean CloseWindowOnIdle(gpointer data) {
  GtkWidget* window = GTK_WIDGET(data);
  gtk_widget_destroy(window);
  return G_SOURCE_REMOVE;
}

bool ReadFrameCoordinate(FlValue* arguments, const char* key,
                         int minimum, int* result) {
  FlValue* value = fl_value_lookup_string(arguments, key);
  if (value == nullptr) return false;
  const auto type = fl_value_get_type(value);
  double number;
  if (type == FL_VALUE_TYPE_FLOAT) {
    number = fl_value_get_float(value);
  } else if (type == FL_VALUE_TYPE_INT) {
    number = fl_value_get_int(value);
  } else {
    return false;
  }
  if (!std::isfinite(number) || number < minimum ||
      number > std::numeric_limits<int>::max()) {
    return false;
  }
  *result = static_cast<int>(std::round(number));
  return true;
}

}  // namespace

FlutterWindow::FlutterWindow(const std::string& id,
                             const std::string& argument,
                             GtkWidget* window,
                             bool is_audience)
    : id_(id), window_argument_(argument), window_(window),
      is_audience_(is_audience) {}

FlutterWindow::~FlutterWindow() = default;

void FlutterWindow::SetChannel(FlMethodChannel* channel) {
  channel_ = channel;
}

void FlutterWindow::NotifyWindowEvent(const gchar* event, FlValue* data) {
  if (channel_) {
    fl_method_channel_invoke_method(channel_, event, data, nullptr, nullptr, nullptr);
  }
}

void FlutterWindow::Show() {
  if (window_) {
    gtk_widget_show(GTK_WIDGET(window_));
  }
}

void FlutterWindow::Hide() {
  if (window_) {
    if (is_audience_) {
      g_object_set_data(G_OBJECT(window_), kPendingCover, nullptr);
      gtk_window_unfullscreen(GTK_WINDOW(window_));
    }
    gtk_widget_hide(GTK_WIDGET(window_));
  }
}

void FlutterWindow::HandleWindowMethod(const gchar* method,
                                       FlValue* arguments,
                                       FlMethodCall* method_call) {
  g_autoptr(FlMethodResponse) response = nullptr;

  if (strcmp(method, "window_show") == 0) {
    Show();
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (strcmp(method, "window_hide") == 0) {
    Hide();
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (strcmp(method, "window_close") == 0) {
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
    if (is_audience_) {
      Hide();
    } else if (window_) {
      g_idle_add_full(G_PRIORITY_DEFAULT_IDLE, CloseWindowOnIdle,
                      g_object_ref(window_), g_object_unref);
    }
  } else if (strcmp(method, "window_setFrame") == 0) {
    int x, y, width, height;
    if (!window_ || !arguments ||
        fl_value_get_type(arguments) != FL_VALUE_TYPE_MAP ||
        !ReadFrameCoordinate(arguments, "x", std::numeric_limits<int>::min(), &x) ||
        !ReadFrameCoordinate(arguments, "y", std::numeric_limits<int>::min(), &y) ||
        !ReadFrameCoordinate(arguments, "width", 1, &width) ||
        !ReadFrameCoordinate(arguments, "height", 1, &height)) {
      response = FL_METHOD_RESPONSE(
          fl_method_error_response_new("-1", "invalid window frame", nullptr));
    } else {
      gtk_window_resize(GTK_WINDOW(window_), width, height);
      gtk_window_move(GTK_WINDOW(window_), x, y);
      response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
    }
  } else if (strcmp(method, "window_cancelDisplayMove") == 0) {
    // Stop the pending Sway move before leaving presentation mode.
    if (window_ && !is_audience_) {
      g_object_set_data(G_OBJECT(window_), kPendingCover, nullptr);
    }
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (strcmp(method, "window_coverScreen") == 0 ||
             strcmp(method, "window_moveToDisplay") == 0) {
    const bool moving = strcmp(method, "window_moveToDisplay") == 0;
    if (!window_) {
      response = FL_METHOD_RESPONSE(
          fl_method_error_response_new("-1", "window is not available",
                                       nullptr));
    } else {
      GtkWindow* window = GTK_WINDOW(window_);
      GdkScreen* screen = gtk_window_get_screen(window);
      GdkDisplay* display = gdk_screen_get_display(screen);
      GdkWindow* gdk_window = gtk_widget_get_window(window_);
      const gint monitor_count = gdk_display_get_n_monitors(display);
      // gtk_window_fullscreen_on_monitor still takes an index, so map the
      // GdkMonitor back to its position on the display.
      GdkMonitor* current = gdk_window
                                ? gdk_display_get_monitor_at_window(display,
                                                                    gdk_window)
                                : gdk_display_get_primary_monitor(display);
      gint current_monitor = 0;
      if (current != nullptr) {
        for (gint i = 0; i < monitor_count; ++i) {
          if (gdk_display_get_monitor(display, i) == current) {
            current_monitor = i;
            break;
          }
        }
      }

      // Prefer the screen the presenter is NOT on, when told which one that is
      // (index in gdk_display monitor order). The `external` heuristic below
      // picks the non-primary screen, which is only right when the presenter
      // sits on the primary screen; in a reversed setup it would pile both
      // windows on the external display (#1913).
      FlValue* presenter_screen =
          arguments ? fl_value_lookup_string(arguments, "presenterScreen")
                    : nullptr;
      const bool presenter_given =
          presenter_screen != nullptr &&
          fl_value_get_type(presenter_screen) == FL_VALUE_TYPE_INT;

      // Every caller asks for the screen the presenter is NOT on. With one
      // monitor left — the beamer unplugged between the Dart-side display
      // check and this call — covering would take over the presenter's own
      // screen; refuse so Dart can fall back to single-screen (#3162).
      if (monitor_count < 2 &&
          (ReadExternalArgument(arguments) || presenter_given)) {
        response = FL_METHOD_RESPONSE(
            fl_method_error_response_new("-1", "no other display available",
                                         nullptr));
        fl_method_call_respond(method_call, response, nullptr);
        return;
      }

      gint target_monitor = current_monitor;
      FlValue* presenter_id = arguments ? fl_value_lookup_string(arguments, "presenterDisplay") : nullptr;
      FlValue* target_id = arguments ? fl_value_lookup_string(arguments, "targetDisplay") : nullptr;
      const bool identity_given = presenter_id != nullptr || target_id != nullptr;
      if (identity_given) {
        std::vector<std::string> identities;
        for (gint i = 0; i < monitor_count; ++i) {
          auto* monitor = gdk_display_get_monitor(display, i);
          identities.push_back(std::to_string(reinterpret_cast<guintptr>(monitor)));
        }
        target_monitor = presenter_id && target_id &&
            fl_value_get_type(presenter_id) == FL_VALUE_TYPE_STRING &&
            fl_value_get_type(target_id) == FL_VALUE_TYPE_STRING
            ? FindAudienceDisplay(identities, fl_value_get_string(presenter_id), fl_value_get_string(target_id)) : -1;
      }
      if ((moving && !identity_given) || (identity_given && target_monitor < 0) ||
          (presenter_given && (fl_value_get_int(presenter_screen) < 0 ||
                              fl_value_get_int(presenter_screen) >= monitor_count))) {
        response = FL_METHOD_RESPONSE(fl_method_error_response_new(
            "-1", "display snapshot is stale", nullptr));
        fl_method_call_respond(method_call, response, nullptr);
        return;
      }

      if (!identity_given && presenter_given && monitor_count > 1) {
        gint presenter = fl_value_get_int(presenter_screen);
        if (presenter >= 0 && presenter < monitor_count) {
          for (gint i = 0; i < monitor_count; ++i) {
            if (i != presenter) {
              target_monitor = i;
              break;
            }
          }
        }
      } else if (!identity_given && ReadExternalArgument(arguments) && monitor_count > 1) {
        for (gint i = 0; i < monitor_count; ++i) {
          if (i != current_monitor) {
            target_monitor = i;
            break;
          }
        }
      }

      // A monitor can disappear between enumeration and this call (dock or
      // cable pulled mid-presentation). gdk_monitor_get_geometry on a null
      // monitor leaves bounds undefined; refuse instead of feeding that to
      // fullscreen_on_monitor.
      GdkMonitor* target =
          gdk_display_get_monitor(display, target_monitor);
      if (target == nullptr || (identity_given &&
          std::to_string(reinterpret_cast<guintptr>(target)) != fl_value_get_string(target_id))) {
        response = FL_METHOD_RESPONSE(
            fl_method_error_response_new("-1", "display no longer available",
                                         nullptr));
        fl_method_call_respond(method_call, response, nullptr);
        return;
      }
      GdkRectangle bounds;
      gdk_monitor_get_geometry(target, &bounds);
      if (bounds.width <= 0 || bounds.height <= 0) {
        response = FL_METHOD_RESPONSE(fl_method_error_response_new(
            "-1", "invalid display bounds", nullptr));
        fl_method_call_respond(method_call, response, nullptr);
        return;
      }
#ifdef GDK_WINDOWING_X11
      if (moving && !is_audience_ && SwaySocketPath(display)) {
        WatchPlacement(window_, target, method_call,
                       FullscreenPlacement::Role::kPresenter);
        return;
      }
#endif
      gtk_window_unfullscreen(window);
      if (!moving) gtk_window_set_decorated(window, FALSE);
      gtk_window_move(window, bounds.x, bounds.y);
      gtk_window_resize(window, bounds.width, bounds.height);
      // Map a parked X11 audience before asking its window manager to
      // fullscreen it. A request sent while unmapped can be lost on restore.
      if (is_audience_) MapAudience(window_);
      gtk_window_fullscreen_on_monitor(window, screen, target_monitor);
      if (is_audience_ && !moving) {
        WatchPlacement(window_, target, method_call,
                       FullscreenPlacement::Role::kAudience);
        return;
      }
      if (!is_audience_) gtk_widget_show(window_);
      response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
    }
  } else {
    g_autofree gchar* error_msg = g_strdup_printf("unknown method: %s", method);
    response = FL_METHOD_RESPONSE(
        fl_method_error_response_new("-1", error_msg, nullptr));
  }

  fl_method_call_respond(method_call, response, nullptr);
}
