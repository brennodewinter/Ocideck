// Linux system-audio loopback through PulseAudio or pipewire-pulse.
#if defined(__linux__) && defined(HAVE_LIBPULSE)

#include "pulse_loopback_capturer.h"

#include <pulse/pulseaudio.h>

#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <cstring>
#include <thread>
#include <utility>

namespace flutter_webrtc_plugin {
namespace {

using Clock = std::chrono::steady_clock;
constexpr int kBitsPerSample = 16;
constexpr int kSampleRate = 48000;
constexpr int kChannels = 2;
constexpr int kSamplesPerFrame = kSampleRate / 100;
constexpr size_t kFrameBytes =
    kSamplesPerFrame * kChannels * sizeof(int16_t);

struct PulseSession {
  pa_mainloop* loop = pa_mainloop_new();
  pa_context* context = nullptr;
  pa_stream* stream = nullptr;
  std::string sink;
  std::string monitor;
  bool failed = false;

  ~PulseSession() {
    if (stream) {
      pa_stream_disconnect(stream);
      pa_stream_unref(stream);
    }
    if (context) {
      pa_context_disconnect(context);
      pa_context_unref(context);
    }
    if (loop) pa_mainloop_free(loop);
  }
};

void ReadSink(pa_context*, const pa_sink_info* info, int eol, void* data) {
  auto& session = *static_cast<PulseSession*>(data);
  if (eol < 0 || (eol > 0 && session.monitor.empty())) {
    session.failed = true;
  } else if (info && info->monitor_source_name) {
    session.monitor = info->monitor_source_name;
  }
}

void ReadServer(pa_context* context, const pa_server_info* info, void* data) {
  auto& session = *static_cast<PulseSession*>(data);
  if (!info || !info->default_sink_name) {
    session.failed = true;
    return;
  }
  if (!session.sink.empty()) {
    // Don't silently keep recording the old output or switch to a new one.
    if (session.sink != info->default_sink_name) session.failed = true;
    return;
  }
  session.sink = info->default_sink_name;
  auto* operation =
      pa_context_get_sink_info_by_name(context, session.sink.c_str(), ReadSink, data);
  if (operation) {
    pa_operation_unref(operation);
  } else {
    session.failed = true;
  }
}

void QueryServer(pa_context* context, void* data) {
  auto* operation = pa_context_get_server_info(context, ReadServer, data);
  if (operation) {
    pa_operation_unref(operation);
  } else {
    static_cast<PulseSession*>(data)->failed = true;
  }
}

class PulseCapture {
 public:
  PulseCapture(const std::atomic<bool>& stop,
               scoped_refptr<RTCAudioSource> source)
      : stop_(stop), source_(std::move(source)) {}

  void Run() {
    if (!Open()) return;
    while (Pump()) {
      size_t available = pa_stream_readable_size(session_.stream);
      if (available == static_cast<size_t>(-1)) return;
      if (available > 0 && !Read()) return;
      if (available == 0) std::this_thread::sleep_for(std::chrono::milliseconds(5));
    }
  }

 private:
  // All PulseAudio handles belong to this worker. No call waits inside
  // libpulse for another packet, including while the sink is suspended.
  bool Pump() {
    return !stop_ && pa_mainloop_iterate(session_.loop, 0, nullptr) >= 0 &&
           !stop_ && !session_.failed &&
           PA_CONTEXT_IS_GOOD(pa_context_get_state(session_.context)) &&
           (!session_.stream ||
            PA_STREAM_IS_GOOD(pa_stream_get_state(session_.stream)));
  }

  template <typename Ready>
  bool WaitUntil(Ready ready, Clock::time_point deadline) {
    while (Clock::now() < deadline && Pump()) {
      if (ready()) return true;
      std::this_thread::sleep_for(std::chrono::milliseconds(5));
    }
    return false;
  }

  bool Open() {
    if (!session_.loop) return false;
    session_.context =
        pa_context_new(pa_mainloop_get_api(session_.loop), "OciDeck loopback");
    if (!session_.context ||
        pa_context_connect(session_.context, nullptr, PA_CONTEXT_NOAUTOSPAWN,
                           nullptr) < 0) {
      return false;
    }
    const auto deadline = Clock::now() + std::chrono::seconds(3);
    if (!WaitUntil([this] {
          return pa_context_get_state(session_.context) == PA_CONTEXT_READY;
        }, deadline)) {
      return false;
    }
    QueryServer(session_.context, &session_);
    if (!WaitUntil([this] { return !session_.monitor.empty(); }, deadline)) {
      return false;
    }
    pa_context_set_subscribe_callback(
        session_.context,
        +[](pa_context* context, pa_subscription_event_type_t, uint32_t,
            void* data) { QueryServer(context, data); },
        &session_);
    auto* subscribe = pa_context_subscribe(
        session_.context, PA_SUBSCRIPTION_MASK_SERVER,
        +[](pa_context*, int success, void* data) {
          if (!success) static_cast<PulseSession*>(data)->failed = true;
        }, &session_);
    if (!subscribe) return false;
    pa_operation_unref(subscribe);
    QueryServer(session_.context, &session_);

    const pa_sample_spec format{PA_SAMPLE_S16NE, kSampleRate, kChannels};
    const pa_buffer_attr buffer{8 * kFrameBytes, UINT32_MAX, UINT32_MAX,
                                UINT32_MAX, kFrameBytes};
    session_.stream = pa_stream_new(session_.context, "System audio", &format,
                                    nullptr);
    if (!session_.stream ||
        pa_stream_connect_record(session_.stream, session_.monitor.c_str(),
                                 &buffer, PA_STREAM_DONT_MOVE) < 0) {
      return false;
    }
    return WaitUntil([this] {
      return pa_stream_get_state(session_.stream) == PA_STREAM_READY;
    }, deadline);
  }

  bool Read() {
    const void* data;
    size_t bytes;
    if (pa_stream_peek(session_.stream, &data, &bytes) < 0) return false;
    if (bytes == 0) return true;
    const auto* samples = static_cast<const uint8_t*>(data);
    auto* output = reinterpret_cast<uint8_t*>(frame_.data());
    for (size_t read = 0; read < bytes && !stop_;) {
      const auto length = std::min(bytes - read, kFrameBytes - buffered_);
      if (samples) {
        std::memcpy(output + buffered_, samples + read, length);
      } else {
        std::memset(output + buffered_, 0, length);
      }
      buffered_ += length;
      read += length;
      if (buffered_ == kFrameBytes) {
        if (!stop_) {
          source_->CaptureFrame(frame_.data(), kBitsPerSample, kSampleRate,
                                kChannels, kSamplesPerFrame);
        }
        buffered_ = 0;
      }
    }
    return pa_stream_drop(session_.stream) == 0;
  }

  const std::atomic<bool>& stop_;
  scoped_refptr<RTCAudioSource> source_;
  PulseSession session_;
  std::array<int16_t, kSamplesPerFrame * kChannels> frame_{};
  size_t buffered_ = 0;
};

}  // namespace

PulseLoopbackCapturer::~PulseLoopbackCapturer() {
  Stop();
}

bool PulseLoopbackCapturer::Start(scoped_refptr<RTCAudioSource> source,
                                  std::function<void()> on_source_lost) {
  if (capture_thread_.joinable()) return false;
  stop_ = false;
  capture_thread_ = std::thread(
      [this, source = std::move(source),
       on_source_lost = std::move(on_source_lost)] {
        PulseCapture(stop_, source).Run();
        if (!stop_ && on_source_lost) on_source_lost();
      });
  return true;
}

void PulseLoopbackCapturer::Stop() {
  stop_ = true;
  if (capture_thread_.joinable()) capture_thread_.join();
}

}  // namespace flutter_webrtc_plugin

#endif  // __linux__ && HAVE_LIBPULSE
