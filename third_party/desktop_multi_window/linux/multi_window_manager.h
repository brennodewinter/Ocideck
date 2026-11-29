// NOTICE: This file was modified by the OciDeck project.
// Original: desktop_multi_window (c) 2021 Mixin, Apache License 2.0 (see
// ../LICENSE), commit 0c9aa50455106503cacfdb54ef1acfd217af2614.
// Change: manage one reusable Wayland audience window per process.
// Modification notice per Apache-2.0 section 4(b); see ../MODIFICATIONS.md.

#ifndef DESKTOP_MULTI_WINDOW_WINDOWS_MULTI_WINDOW_MANAGER_H_
#define DESKTOP_MULTI_WINDOW_WINDOWS_MULTI_WINDOW_MANAGER_H_

#include <cmath>
#include <cstdint>
#include <map>
#include <set>
#include <string>
#include <vector>

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>

#include "flutter_window.h"

class MultiWindowManager
    : public std::enable_shared_from_this<MultiWindowManager> {
 public:
  static MultiWindowManager* Instance();

  MultiWindowManager();

  virtual ~MultiWindowManager();

  std::string Create(FlValue* args, bool reusable_wayland = false);

  void AttachMainWindow(GtkWidget* main_flutter_window,
                        FlPluginRegistrar* registrar);

  FlutterWindow* GetWindow(const std::string& window_id);

  FlValue* GetAllWindows();

  std::vector<std::string> GetAllWindowIds();

  void RemoveWindow(const std::string& window_id);

 private:

  void ObserveWindowClose(const std::string& window_id,
                            GtkWindow* window);

  void NotifyWindowsChanged();

  void DestroyReusableWaylandWindow();

  std::map<std::string, std::unique_ptr<FlutterWindow>> windows_;
  std::set<std::string> main_window_ids_;
  std::string reusable_wayland_window_id_;
  bool observes_shutdown_ = false;
};

#endif  // DESKTOP_MULTI_WINDOW_WINDOWS_MULTI_WINDOW_MANAGER_H_
