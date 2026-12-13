#ifndef PULSE_LOOPBACK_CAPTURER_H_
#define PULSE_LOOPBACK_CAPTURER_H_

#ifdef __linux__

#include <atomic>
#include <thread>

#include "loopback_capturer.h"

namespace flutter_webrtc_plugin {

// Records the default output's monitor on a cancellable libpulse worker.
class PulseLoopbackCapturer : public LoopbackCapturer {
 public:
  ~PulseLoopbackCapturer() override;

  bool Start(scoped_refptr<RTCAudioSource> source,
             std::function<void()> on_source_lost) override;
  void Stop() override;

 private:
  std::atomic<bool> stop_{false};
  std::thread capture_thread_;
};

}  // namespace flutter_webrtc_plugin

#endif  // __linux__
#endif  // PULSE_LOOPBACK_CAPTURER_H_
