#import <AVFoundation/AVFoundation.h>
#import "FlutterRTCAudioSink.h"
#import "RTCAudioSource+Private.h"
#include "media_stream_interface.h"
#include <memory>
#include <utility>
#include "audio_sink_bridge.cpp"

namespace {
struct SinkContext {
    __weak FlutterRTCAudioSink* sink;
};
}

@implementation FlutterRTCAudioSink {
    AudioSinkBridge *_bridge;
    rtc::scoped_refptr<webrtc::AudioSourceInterface> _audioSource;
    std::unique_ptr<SinkContext> _context;
    std::mutex _closeMutex;
}

- (instancetype) initWithAudioTrack:(RTCAudioTrack* )audio {
    self = [super init];
    if (self) {
        _audioSource = audio.source.nativeAudioSource;
        if (_audioSource) {
            _context = std::make_unique<SinkContext>();
            _context->sink = self;
            _bridge = new AudioSinkBridge(_context.get());
            _audioSource->AddSink(_bridge);
        }
    }
    return self;
}

- (void) close {
    std::lock_guard<std::mutex> lock(_closeMutex);
    if (!_bridge) return;
    _bridge->Stop();
    _audioSource->RemoveSink(_bridge);
    delete _bridge;
    _bridge = nullptr;
    _context.reset();
    _audioSource = nullptr;
}

- (void)dealloc {
    if (_bridge) {
        // The last strong reference can be released inside a WebRTC audio
        // callback. Move the native detach to the platform thread.
        auto* bridge = _bridge;
        auto* context = _context.release();
        auto source = std::move(_audioSource);
        dispatch_async(dispatch_get_main_queue(), ^{
            bridge->Stop();
            source->RemoveSink(bridge);
            delete bridge;
            delete context;
        });
    }
    if (_format) CFRelease(_format);
}

void RTCAudioSinkCallback(void *object, const void *audio_data, int bits_per_sample,
                          int sample_rate, size_t number_of_channels, size_t number_of_frames,
                          int64_t sample_offset) {
    FlutterRTCAudioSink* sink = static_cast<SinkContext*>(object)->sink;
    if (!sink || !audio_data || sample_rate <= 0 || !number_of_frames ||
        !number_of_channels || bits_per_sample != 16) return;
    AudioBufferList audioBufferList;
    AudioBuffer audioBuffer;
    audioBuffer.mData = (void*) audio_data;
    audioBuffer.mDataByteSize = bits_per_sample / 8 * number_of_channels * number_of_frames;
    audioBuffer.mNumberChannels = number_of_channels;
    audioBufferList.mNumberBuffers = 1;
    audioBufferList.mBuffers[0] = audioBuffer;
    AudioStreamBasicDescription audioDescription;
    audioDescription.mBytesPerFrame = bits_per_sample / 8 * number_of_channels;
    audioDescription.mBitsPerChannel = bits_per_sample;
    audioDescription.mBytesPerPacket = bits_per_sample / 8 * number_of_channels;
    audioDescription.mChannelsPerFrame = number_of_channels;
    audioDescription.mFormatID = kAudioFormatLinearPCM;
    audioDescription.mFormatFlags = kAudioFormatFlagIsSignedInteger | kAudioFormatFlagsNativeEndian | kAudioFormatFlagIsPacked;
    audioDescription.mFramesPerPacket = 1;
    audioDescription.mReserved = 0;
    audioDescription.mSampleRate = sample_rate;
    CMAudioFormatDescriptionRef formatDesc = nullptr;
    if (CMAudioFormatDescriptionCreate(kCFAllocatorDefault, &audioDescription,
                                      0, nil, 0, nil, nil, &formatDesc) != noErr) return;
    CMSampleBufferRef buffer = nullptr;
    CMSampleTimingInfo timing;
    timing.decodeTimeStamp = kCMTimeInvalid;
    timing.presentationTimeStamp = CMTimeMake(sample_offset, sample_rate);
    timing.duration = CMTimeMake(1, sample_rate);
    @autoreleasepool {
        if (sink.format == nullptr) {
            sink.format = (CMAudioFormatDescriptionRef)CFRetain(formatDesc);
        }
        auto callback = sink.bufferCallback;
        if (callback && CMSampleBufferCreate(kCFAllocatorDefault, nil, false, nil, nil,
                    formatDesc, number_of_frames, 1, &timing, 0, nil, &buffer) == noErr &&
            CMSampleBufferSetDataBufferFromAudioBufferList(buffer, kCFAllocatorDefault,
                    kCFAllocatorDefault, 0, &audioBufferList) == noErr &&
            CMSampleBufferSetDataReady(buffer) == noErr) {
            callback(buffer);
        }
    }
    if (buffer) CFRelease(buffer);
    CFRelease(formatDesc);
}

@end
