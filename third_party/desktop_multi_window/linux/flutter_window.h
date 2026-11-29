// NOTICE: This file was modified by the OciDeck project.
// Original: desktop_multi_window (c) 2021 Mixin, Apache License 2.0 (see
// ../LICENSE), commit 0c9aa50455106503cacfdb54ef1acfd217af2614.
// Change: distinguish reusable Wayland audience windows at native close.
// Modification notice per Apache-2.0 section 4(b); see ../MODIFICATIONS.md.

#ifndef DESKTOP_MULTI_WINDOW_WINDOWS_FLUTTER_WINDOW_H_
#define DESKTOP_MULTI_WINDOW_WINDOWS_FLUTTER_WINDOW_H_

#include <cmath>
#include <cstdint>
#include <memory>
#include <string>

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>

class FlutterWindow {
 public:
  FlutterWindow(const std::string& id,
                const std::string& argument,
                GtkWidget* window,
                bool reusable_wayland = false);
  ~FlutterWindow();

  std::string GetWindowId() const { return id_; }

  std::string GetWindowArgument() const { return window_argument_; }

  GtkWindow* GetWindow() { return GTK_WINDOW(window_); }

  void SetChannel(FlMethodChannel* channel);

  void NotifyWindowEvent(const gchar* event, FlValue* data);

  void Show();

  void Hide();

  void HandleWindowMethod(const gchar* method,
                          FlValue* arguments,
                          FlMethodCall* method_call);

 private:
  std::string id_;
  std::string window_argument_;
  GtkWidget* window_ = nullptr;
  FlMethodChannel* channel_ = nullptr;
  bool reusable_wayland_;
};

#endif  // DESKTOP_MULTI_WINDOW_WINDOWS_FLUTTER_WINDOW_H_
