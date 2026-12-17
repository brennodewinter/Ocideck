#pragma once

#include <gdk/gdk.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

// Called on the GTK thread for the main window, regardless of keyboard focus.
inline bool PresentationWindowCenter(GdkWindow* surface, double center[2]) {
  if (!surface || gdk_window_is_destroyed(surface)) return false;
  gint x, y, width, height;
  gdk_window_get_geometry(surface, &x, &y, &width, &height);
  if (width <= 0 || height <= 0) return false;
#ifdef GDK_WINDOWING_X11
  // Under Openbox the client is at (0, 0) inside its fullscreen frame on
  // either monitor. Resolve the frame's position on the desktop each time.
  // Native Wayland keeps the existing geometry for the single-screen dialog.
  if (GDK_IS_X11_WINDOW(surface) && !gdk_window_get_origin(surface, &x, &y)) {
    return false;
  }
#endif
  center[0] = x + width / 2.0;
  center[1] = y + height / 2.0;
  return true;
}
