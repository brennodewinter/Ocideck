// Test-only shim. Deliver GTK's normal close request on its main loop.
#include <gtk/gtk.h>
#include <dlfcn.h>
#include <unistd.h>

static void trace_event(gpointer widget, gpointer stage) {
  (void)widget;
  g_printerr("Linux close: pid=%d %s\n", (int)getpid(), (const char*)stage);
}

// The app has one primary window per smoke process. Weak notifications
// record disposal without extending the lifetime of the engine or its view.
typedef struct {
  const char* name;
  gint observed;
} Lifetime;

static Lifetime window_life = {"window", 0};
static Lifetime view_life = {"view", 0};
static Lifetime engine_life = {"engine", 0};

static void trace_dispose(gpointer data, GObject* object) {
  (void)object;
  Lifetime* life = data;
  g_atomic_int_set(&life->observed, 2);
  g_printerr("Linux close: pid=%d %s disposed\n", (int)getpid(), life->name);
}

static void observe(GObject* object, Lifetime* life) {
  g_atomic_int_set(&life->observed, 1);
  g_object_weak_ref(object, trace_dispose, life);
}

static const char* state(Lifetime* life) {
  switch (g_atomic_int_get(&life->observed)) {
    case 1: return "live";
    case 2: return "disposed";
    default: return "unknown";
  }
}

static void trace_shutdown(GApplication* app, gpointer unused) {
  (void)app;
  (void)unused;
  g_printerr("Linux close: pid=%d application shutdown window=%s view=%s engine=%s\n",
             (int)getpid(), state(&window_life), state(&view_life), state(&engine_life));
}

static void trace_detach(GtkWindow* window, GParamSpec* spec, gpointer unused) {
  (void)spec;
  (void)unused;
  if (gtk_window_get_application(window) == NULL)
    trace_event(window, (gpointer)"window detached");
}

static void trace_lifetime(GtkWindow* window) {
  if (g_object_get_data(G_OBJECT(window), "smoke-traced") != NULL) return;
  g_object_set_data(G_OBJECT(window), "smoke-traced", GINT_TO_POINTER(1));
  g_signal_connect(g_application_get_default(), "shutdown", G_CALLBACK(trace_shutdown), NULL);
  observe(G_OBJECT(window), &window_life);
  g_signal_connect(window, "notify::application", G_CALLBACK(trace_detach), NULL);
  g_signal_connect(window, "destroy", G_CALLBACK(trace_event),
                   (gpointer)"window destroy");
  GObject* view = g_object_get_data(G_OBJECT(window), "ocideck-flutter-view");
  if (view == NULL) return;
  g_signal_connect(view, "unrealize", G_CALLBACK(trace_event),
                   (gpointer)"view unrealize");
  observe(view, &view_life);
  // Observe the engine without taking a strong reference or linking the shim.
  typedef GObject* (*EngineGetter)(gpointer);
  EngineGetter get_engine = (EngineGetter)dlsym(RTLD_DEFAULT, "fl_view_get_engine");
  GObject* engine = get_engine == NULL ? NULL : get_engine(view);
  if (engine != NULL) observe(engine, &engine_life);
}

static void after_paint(GdkFrameClock* clock, GtkWindow* window) {
  g_signal_handlers_disconnect_by_func(clock, after_paint, window);
  GtkWidget* widget = g_object_get_data(G_OBJECT(window), "ocideck-flutter-view");
  if (widget == NULL) widget = GTK_WIDGET(window);
  const int scale = gtk_widget_get_scale_factor(widget);
  g_printerr("Linux close: pid=%d after-paint=%" G_GINT64_FORMAT " size=%dx%d\n",
             (int)getpid(), gdk_frame_clock_get_frame_counter(clock),
             gtk_widget_get_allocated_width(widget) * scale,
             gtk_widget_get_allocated_height(widget) * scale);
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
