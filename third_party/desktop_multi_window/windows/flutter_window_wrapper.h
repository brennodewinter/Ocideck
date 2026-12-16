// NOTICE: This file was modified by the OciDeck project.
// Original: desktop_multi_window (c) 2021 Mixin, Apache License 2.0 (see
// ../LICENSE), commit 0c9aa50455106503cacfdb54ef1acfd217af2614.
// Change: implemented window_close, window_setFrame and window_coverScreen on Win32.
// Change: verify visibility and monitor placement of the audience window.
// Modification notice per Apache-2.0 section 4(b); see ../MODIFICATIONS.md.

#ifndef DESKTOP_MULTI_WINDOW_WINDOWS_FLUTTER_WINDOW_WRAPPER_H_
#define DESKTOP_MULTI_WINDOW_WINDOWS_FLUTTER_WINDOW_WRAPPER_H_

#include <Windows.h>
#include "../display_selection.h"
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <flutter/method_result.h>
#include <cmath>
#include <limits>
#include <memory>
#include <string>
#include <vector>

namespace {

struct MonitorSearch {
  HMONITOR current = nullptr;
  HMONITOR external = nullptr;
  HMONITOR fallback = nullptr;
  // All monitors in EnumDisplayMonitors order, so a caller-supplied screen
  // index maps to the same monitor the platform enumerates (#1913).
  std::vector<HMONITOR> monitors;
};

inline BOOL CALLBACK FindPresentationMonitor(HMONITOR monitor,
                                             HDC,
                                             LPRECT,
                                             LPARAM data) {
  auto* search = reinterpret_cast<MonitorSearch*>(data);
  search->monitors.push_back(monitor);
  if (!search->fallback) {
    search->fallback = monitor;
  }
  if (monitor != search->current && !search->external) {
    search->external = monitor;
  }
  return TRUE;
}

inline bool ReadExternalArgument(const flutter::EncodableMap* arguments) {
  if (!arguments) {
    return true;
  }
  const auto it = arguments->find(flutter::EncodableValue("external"));
  if (it == arguments->end()) {
    return true;
  }
  const auto* external = std::get_if<bool>(&it->second);
  return external ? *external : true;
}

}  // namespace

class FlutterWindowWrapper {
 public:
  FlutterWindowWrapper(const std::string& window_id,
                       HWND hwnd,
                       const std::string& window_argument = "")
      : window_id_(window_id), hwnd_(hwnd), window_argument_(window_argument) {}

  ~FlutterWindowWrapper() = default;

  std::string GetWindowId() const { return window_id_; }

  std::string GetWindowArgument() const { return window_argument_; }

  HWND GetWindowHandle() { return hwnd_; }

  void SetChannel(
      std::shared_ptr<flutter::MethodChannel<flutter::EncodableValue>>
          channel) {
    channel_ = channel;
  }

  void NotifyWindowEvent(const std::string& event,
                         const flutter::EncodableMap& data) {
    if (channel_) {
      channel_->InvokeMethod(event,
                             std::make_unique<flutter::EncodableValue>(data));
    }
  }

  void HandleWindowMethod(
      const std::string& method,
      const flutter::EncodableMap* arguments,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
    if (method == "window_show") {
      if (hwnd_) {
        const bool passive =
            (::GetWindowLongPtr(hwnd_, GWL_EXSTYLE) & WS_EX_NOACTIVATE) != 0;
        ::ShowWindow(hwnd_, passive ? SW_SHOWNOACTIVATE : SW_SHOW);
      }
      result->Success();
    } else if (method == "window_hide") {
      if (hwnd_) {
        ::ShowWindow(hwnd_, SW_HIDE);
      }
      result->Success();
    } else if (method == "window_close") {
      result->Success();
      if (hwnd_) {
        ::PostMessage(hwnd_, WM_CLOSE, 0, 0);
      }
    } else if (method == "window_setFrame") {
      if (!hwnd_) {
        result->Error("-1", "window is not available");
        return;
      }
      if (arguments) {
        auto xIt = arguments->find(flutter::EncodableValue("x"));
        auto yIt = arguments->find(flutter::EncodableValue("y"));
        auto wIt = arguments->find(flutter::EncodableValue("width"));
        auto hIt = arguments->find(flutter::EncodableValue("height"));
        if (xIt != arguments->end() && yIt != arguments->end() &&
            wIt != arguments->end() && hIt != arguments->end()) {
          const auto* xValue = std::get_if<double>(&xIt->second);
          const auto* yValue = std::get_if<double>(&yIt->second);
          const auto* widthValue = std::get_if<double>(&wIt->second);
          const auto* heightValue = std::get_if<double>(&hIt->second);
          const auto fitsInt = [](const double* value) {
            return value && std::isfinite(*value) &&
                   *value >= (std::numeric_limits<int>::min)() &&
                   *value <= (std::numeric_limits<int>::max)();
          };
          if (!fitsInt(xValue) || !fitsInt(yValue) || !fitsInt(widthValue) ||
              !fitsInt(heightValue) || *widthValue <= 0 || *heightValue <= 0) {
            return result->Error("invalid_arguments", "Invalid window geometry");
          }
          const double x = *xValue;
          const double y = *yValue;
          const double width = *widthValue;
          const double height = *heightValue;
          ::SetWindowPos(hwnd_, nullptr, static_cast<int>(x),
                         static_cast<int>(y), static_cast<int>(width),
                         static_cast<int>(height),
                         SWP_NOZORDER | SWP_NOACTIVATE | SWP_SHOWWINDOW);
        }
      }
      result->Success();
    } else if (method == "window_cancelDisplayMove") {
      // Win32 moves finish synchronously on this UI thread.
      result->Success();
    } else if (method == "window_coverScreen" || method == "window_moveToDisplay") {
      const bool moving = method == "window_moveToDisplay";
      if (!hwnd_ || ::GetAncestor(hwnd_, GA_ROOT) != hwnd_) {
        result->Error("-1", "window is not available");
        return;
      }

      MonitorSearch search;
      search.current = ::MonitorFromWindow(hwnd_, MONITOR_DEFAULTTONEAREST);
      ::EnumDisplayMonitors(
          nullptr, nullptr, FindPresentationMonitor,
          reinterpret_cast<LPARAM>(&search));

      int presenter_index = -1;
      if (arguments) {
        const auto it =
            arguments->find(flutter::EncodableValue("presenterScreen"));
        if (it != arguments->end()) {
          // The standard codec may deliver the index as int32 or int64.
          if (const auto* i32 = std::get_if<int>(&it->second)) {
            presenter_index = *i32;
          } else if (const auto* i64 = std::get_if<int64_t>(&it->second)) {
            presenter_index = static_cast<int>(*i64);
          }
        }
      }

      // Every caller asks for the screen the presenter is NOT on. With one
      // monitor left — the beamer unplugged between the Dart-side display
      // check and this call — covering would take over the presenter's own
      // screen; refuse so Dart can fall back to single-screen (#3162).
      if (search.monitors.size() < 2 &&
          (ReadExternalArgument(arguments) || presenter_index >= 0)) {
        result->Error("-1", "no other display available");
        return;
      }

      HMONITOR target = nullptr;
      bool identity_given = false;
      if (arguments) {
        const auto p = arguments->find(flutter::EncodableValue("presenterDisplay"));
        const auto t = arguments->find(flutter::EncodableValue("targetDisplay"));
        if (p != arguments->end() || t != arguments->end()) {
          identity_given = true;
          const auto* presenter = p != arguments->end() ? std::get_if<std::string>(&p->second) : nullptr;
          const auto* requested = t != arguments->end() ? std::get_if<std::string>(&t->second) : nullptr;
          std::vector<std::string> identities;
          for (auto monitor : search.monitors) {
            identities.push_back(std::to_string(reinterpret_cast<UINT_PTR>(monitor)));
          }
          const int index = presenter && requested ? FindAudienceDisplay(identities, *presenter, *requested) : -1;
          if (index < 0) {
            result->Error("-1", "display snapshot is stale");
            return;
          }
          target = search.monitors[index];
        }
      }
      if (moving && !identity_given) {
        result->Error("-1", "display identities are required");
        return;
      }
      if (presenter_index >= static_cast<int>(search.monitors.size())) {
        result->Error("-1", "invalid display index");
        return;
      }

      // Prefer the screen the presenter is NOT on, when told which one that is
      // (index in the same EnumDisplayMonitors order). The `external` heuristic
      // below picks the non-primary screen, which is only right when the
      // presenter sits on the primary screen; in a reversed setup it would pile
      // both windows on the external display (#1913).
      if (!target && presenter_index >= 0 &&
          presenter_index < static_cast<int>(search.monitors.size()) &&
          search.monitors.size() > 1) {
        HMONITOR presenter = search.monitors[presenter_index];
        for (HMONITOR m : search.monitors) {
          if (m != presenter) {
            target = m;
            break;
          }
        }
      }
      if (!target) {
        target = search.current;
        if (ReadExternalArgument(arguments) && search.external) {
          target = search.external;
        } else if (!target) {
          target = search.fallback;
        }
      }

      MONITORINFO monitor_info{sizeof(MONITORINFO)};
      if (!target || !::GetMonitorInfo(target, &monitor_info)) {
        result->Error("-1", "unable to find a display");
        return;
      }

      // Presenter moves are fullscreen too. Excluding the taskbar would make
      // nativeapi's fullscreen check close the presenter after a swap (#3667).
      const RECT bounds = monitor_info.rcMonitor;
      if (bounds.right <= bounds.left || bounds.bottom <= bounds.top) {
        result->Error("-1", "invalid display bounds");
        return;
      }
      // WM_DPICHANGED is sent synchronously during SetWindowPos. Both the
      // runner and the managed window must keep the requested monitor bounds.
      constexpr wchar_t placement[] = L"OciDeckExplicitMonitorPlacement";
      if (!::SetPropW(hwnd_, placement, reinterpret_cast<HANDLE>(1))) {
        result->Error("-1", "unable to set monitor placement state");
        return;
      }
      if (!moving) {
        // Let SetWindowPos reveal the hidden window at the target bounds.
        // Preserve visibility when moving an already visible audience.
        const LONG_PTR visible =
            ::GetWindowLongPtr(hwnd_, GWL_STYLE) & WS_VISIBLE;
        ::SetWindowLongPtr(hwnd_, GWL_STYLE, WS_POPUP | visible);
        ::SetWindowLongPtr(hwnd_, GWL_EXSTYLE,
                           (::GetWindowLongPtr(hwnd_, GWL_EXSTYLE) &
                            ~WS_EX_WINDOWEDGE) |
                               WS_EX_TOPMOST | WS_EX_NOACTIVATE);
      }
      const BOOL placed = ::SetWindowPos(
          hwnd_, moving ? nullptr : HWND_TOPMOST, bounds.left, bounds.top,
          bounds.right - bounds.left, bounds.bottom - bounds.top,
          SWP_NOACTIVATE | SWP_SHOWWINDOW |
              (moving ? SWP_NOZORDER : SWP_FRAMECHANGED));
      ::RemovePropW(hwnd_, placement);
      if (!placed || !::IsWindowVisible(hwnd_) || ::IsIconic(hwnd_) ||
          ::MonitorFromWindow(hwnd_, MONITOR_DEFAULTTONULL) != target) {
        if (!moving) ::ShowWindow(hwnd_, SW_HIDE);
        result->Error("-1", "window is not visible on the requested display");
        return;
      }
      result->Success();
    } else {
      result->Error("-1", "unknown method: " + method);
    }
  }

 protected:
  void SetWindowHandle(HWND hwnd) { hwnd_ = hwnd; }

 private:
  std::string window_id_;
  HWND hwnd_;
  std::string window_argument_;
  std::shared_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // DESKTOP_MULTI_WINDOW_WINDOWS_FLUTTER_WINDOW_WRAPPER_H_
