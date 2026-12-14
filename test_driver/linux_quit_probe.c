// Test-only shim. Deliver GTK's normal close request on its main loop.
#include <gtk/gtk.h>

static gboolean request_close(gpointer unused) {
  (void)unused;
  GApplication* application = g_application_get_default();
  if (!GTK_IS_APPLICATION(application)) return G_SOURCE_REMOVE;

  GtkApplication* gtk_application = GTK_APPLICATION(application);
  GtkWindow* window = gtk_application_get_active_window(gtk_application);
  if (window == NULL) {
    GList* windows = gtk_application_get_windows(gtk_application);
    if (windows != NULL) window = GTK_WINDOW(windows->data);
  }
  if (window != NULL) gtk_window_close(window);
  return G_SOURCE_REMOVE;
}

int ocideck_smoke_gtk_close(void) {
  return g_idle_add(request_close, NULL) != 0;
}
