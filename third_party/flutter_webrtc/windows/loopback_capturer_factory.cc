#ifdef _WIN32

#include "application_loopback_capturer.h"

#include <charconv>

namespace flutter_webrtc_plugin {

std::unique_ptr<LoopbackCapturer> CreateLoopbackCapturer(
    const std::string& source_id) {
  auto capture = std::make_unique<ApplicationLoopbackCapturer>();
  if (source_id == "0") return capture;

  uintptr_t id = 0;
  const auto* end = source_id.data() + source_id.size();
  const auto parsed = std::from_chars(source_id.data(), end, id);
  if (parsed.ec != std::errc{} || parsed.ptr != end || id == 0) return nullptr;

  if (!capture->SetTargetWindow(reinterpret_cast<HWND>(id))) return nullptr;
  return capture;
}

}  // namespace flutter_webrtc_plugin

#endif  // _WIN32
