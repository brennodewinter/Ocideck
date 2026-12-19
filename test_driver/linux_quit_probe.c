// Test-only shim. Deliver GTK's normal close request on its main loop.
#include <gtk/gtk.h>
#include <dlfcn.h>
#include <unistd.h>

static void trace_event(gpointer widget, gpointer stage) {
  (void)widget;
  g_printerr("Linux close: pid=%d %s\n", (int)getpid(), (const char*)stage);
}

static void trace_finalize(gpointer stage, GObject* object) {
  (void)object;
  g_printerr("Linux close: pid=%d %s\n", (int)getpid(), (const char*)stage);
}

static void trace_lifetime(GtkWindow* window) {
  if (g_object_get_data(G_OBJECT(window), "smoke-traced") != NULL) return;
  g_object_set_data(G_OBJECT(window), "smoke-traced", GINT_TO_POINTER(1));
  g_signal_connect(g_application_get_default(), "shutdown", G_CALLBACK(trace_event),
                   (gpointer)"application shutdown");
  g_signal_connect(window, "destroy", G_CALLBACK(trace_event),
                   (gpointer)"window destroy");
  GObject* view = g_object_get_data(G_OBJECT(window), "ocideck-flutter-view");
  if (view == NULL) return;
  g_signal_connect(view, "unrealize", G_CALLBACK(trace_event),
                   (gpointer)"view unrealize");
  g_object_weak_ref(view, trace_finalize, (gpointer)"view finalized");
  // Observe the engine without taking a strong reference or linking the shim.
  typedef GObject* (*EngineGetter)(gpointer);
  EngineGetter get_engine = (EngineGetter)dlsym(RTLD_DEFAULT, "fl_view_get_engine");
  GObject* engine = get_engine == NULL ? NULL : get_engine(view);
  if (engine != NULL)
    g_object_weak_ref(engine, trace_finalize, (gpointer)"engine finalized");
}

static void after_paint(GdkFrameClock* clock, GtkWindow* window) {
  g_signal_handlers_disconnect_by_func(clock, after_paint, window);
  GtkWidget* widget = GTK_WIDGET(window);
  g_printerr("Linux close: pid=%d after-paint=%" G_GINT64_FORMAT " size=%dx%d\n",
             (int)getpid(), gdk_frame_clock_get_frame_counter(clock),
             gtk_widget_get_allocated_width(widget),
             gtk_widget_get_allocated_height(widget));
  gtk_window_close(window);
}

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
  if (window == NULL) return G_SOURCE_REMOVE;
  trace_lifetime(window);
  GdkFrameClock* clock = gtk_widget_get_frame_clock(GTK_WIDGET(window));
  if (clock == NULL) {
    g_printerr("Linux close: no frame clock\n");
    return G_SOURCE_REMOVE;
  }
  g_signal_connect_object(clock, "after-paint", G_CALLBACK(after_paint), window, 0);
  gtk_widget_queue_draw(GTK_WIDGET(window));
  return G_SOURCE_REMOVE;
}

int ocideck_smoke_gtk_close(void) {
  return g_idle_add(request_close, NULL) != 0;
}
