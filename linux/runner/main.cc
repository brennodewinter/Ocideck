#include "my_application.h"

#include <cstring>
#include <execinfo.h>
#include <initializer_list>
#include <signal.h>
#include <string.h>
#include <unistd.h>
#include <webkit2/webkit2.h>

namespace {

// Schrijft een native stack naar stderr bij een fataal signaal. De Linux-
// appreis sloot een proces al eens af met SIGSEGV in de rasterthread na een
// schone GTK-sluitopdracht (#3733); zonder stack is het renderpad niet te
// identificeren. stderr landt in de bewaarde run.log van de proef. Het
// signaal wordt daarna opnieuw uitgeleverd aan de standaardafhandeling,
// zodat de afsluitstatus en een eventuele core-dump ongewijzigd blijven.
void crash_backtrace(int sig) {
  // Eerst terug naar de standaardafhandeling: crasht de backtrace zelf, dan
  // sterft het proces alsnog schoon in plaats van eindeloos te recurreren.
  signal(sig, SIG_DFL);
  void* frames[64];
  const int count = backtrace(frames, 64);
  backtrace_symbols_fd(frames, count, STDERR_FILENO);
  raise(sig);
}

}  // namespace

namespace {
struct WebKitProbe {
  GMainLoop* loop;
  guint deadline;
  bool rendered = false;
  bool finished = false;

  void CompleteIfReady(WebKitWebView* view) {
    if (finished && g_strcmp0(webkit_web_view_get_title(view),
                             "OciDeck WebKit probe") == 0) {
      rendered = true;
      g_main_loop_quit(loop);
    }
  }
};

int RunWebKitProbe() {
  if (!gtk_init_check(nullptr, nullptr)) return 1;
  g_autoptr(GMainLoop) loop = g_main_loop_new(nullptr, FALSE);
  WebKitProbe probe{loop, 0};
  GtkWidget* window = gtk_window_new(GTK_WINDOW_TOPLEVEL);
  GtkWidget* view = webkit_web_view_new();
  gtk_container_add(GTK_CONTAINER(window), view);
  g_signal_connect(view, "load-changed",
      G_CALLBACK(+[](WebKitWebView* web_view, WebKitLoadEvent event, gpointer data) {
        auto* probe = static_cast<WebKitProbe*>(data);
        if (event != WEBKIT_LOAD_FINISHED) return;
        probe->finished = true;
        probe->CompleteIfReady(web_view);
      }), &probe);
  // The Web process can deliver the title after the load-finished signal.
  g_signal_connect(view, "notify::title",
      G_CALLBACK(+[](WebKitWebView* web_view, GParamSpec*, gpointer data) {
        static_cast<WebKitProbe*>(data)->CompleteIfReady(web_view);
      }), &probe);
  g_signal_connect(view, "web-process-terminated",
      G_CALLBACK(+[](WebKitWebView*, WebKitWebProcessTerminationReason, gpointer data) {
        g_main_loop_quit(static_cast<WebKitProbe*>(data)->loop);
      }), &probe);
  probe.deadline = g_timeout_add_seconds(15, +[](gpointer data) -> gboolean {
    auto* probe = static_cast<WebKitProbe*>(data);
    probe->deadline = 0;
    g_main_loop_quit(probe->loop);
    return G_SOURCE_REMOVE;
  }, &probe);
  gtk_widget_show_all(window);
  webkit_web_view_load_html(WEBKIT_WEB_VIEW(view),
      "<!doctype html><title>OciDeck WebKit probe</title><p>OciDeck</p>", nullptr);
  g_main_loop_run(loop);
  if (probe.deadline) g_source_remove(probe.deadline);
  gtk_widget_destroy(window);
  if (probe.rendered) g_print("OciDeck WebKit process loaded the probe page.\n");
  return probe.rendered ? 0 : 1;
}
}  // namespace

int main(int argc, char** argv) {
  // Prime de unwinder: de eerste backtrace()-aanroep mag geheugen aanmaken
  // en dat mag niet in een signaalhandler gebeuren.
  void* prime[4];
  (void)backtrace(prime, 4);
  for (int sig : {SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGABRT}) {
    signal(sig, crash_backtrace);
  }
  if (argc == 2 && std::strcmp(argv[1], "--webkit-smoke-test") == 0) {
    return RunWebKitProbe();
  }
  g_autoptr(MyApplication) app = my_application_new();
  return g_application_run(G_APPLICATION(app), argc, argv);
}
