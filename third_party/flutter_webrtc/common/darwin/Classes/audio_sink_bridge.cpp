#include "media_stream_interface.h"
#include "FlutterRTCAudioSink-Interface.h"

#include <mutex>

class AudioSinkBridge : public webrtc::AudioTrackSinkInterface {
private:
    void* sink;
    std::mutex callback_mutex;
    int64_t sample_offset = 0;

public:
    AudioSinkBridge(void* sink1) {
        sink = sink1;
    }
    void Stop() {
        std::lock_guard<std::mutex> lock(callback_mutex);
        sink = nullptr;
    }

    void OnData(const void* audio_data,
                        int bits_per_sample,
                        int sample_rate,
                        size_t number_of_channels,
                        size_t number_of_frames) override
    {
        std::lock_guard<std::mutex> lock(callback_mutex);
        if (!sink) return;
        RTCAudioSinkCallback(sink,
                             audio_data,
                             bits_per_sample,
                             sample_rate,
                             number_of_channels,
                             number_of_frames,
                             sample_offset);
        sample_offset += number_of_frames;
    };
    int NumPreferredChannels() const override { return 1; }
};
