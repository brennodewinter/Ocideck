// Exercise the GTK lookup with a real X11 frame, independent of WM timing.
#include <gtk/gtk.h>
#include <initializer_list>

#include "../../linux/runner/presentation_window.h"

int main(int argc, char** argv) {
  gtk_init(&argc, &argv);
  GtkWidget* window = gtk_window_new(GTK_WINDOW_TOPLEVEL);
  gtk_window_set_default_size(GTK_WINDOW(window), 640, 480);
  double center[2];
  g_assert_false(PresentationWindowCenter(gtk_widget_get_window(window), center));
  gtk_widget_show(window);

  GdkWindow* surface = gtk_widget_get_window(window);
  Display* display = GDK_WINDOW_XDISPLAY(surface);
  Window frame = XCreateSimpleWindow(display, DefaultRootWindow(display),
                                     0, 0, 640, 480, 0, 0, 0);
  XMapWindow(display, frame);
  XReparentWindow(display, GDK_WINDOW_XID(surface), frame, 0, 0);

  // Like Openbox, move only the frame. The client stays at (0, 0) in it.
  for (int x : {0, 640, 0}) {
    XMoveWindow(display, frame, x, x / 8);
    XSync(display, False);
    g_assert_true(PresentationWindowCenter(surface, center));
    g_assert_cmpfloat(center[0], ==, x + 320);
    g_assert_cmpfloat(center[1], ==, 240 + x / 8);
  }
  gtk_widget_destroy(window);
  XDestroyWindow(display, frame);
  return 0;
}
