#import "FlutterRTCAudioTrackCapture.h"
#import "LocalAudioTrack.h"
#import <AVFoundation/AVFoundation.h>

@implementation FlutterRTCAudioTrackCapture {
  RTCAudioTrack* _track;
  LocalAudioTrack* _localTrack;
  FlutterEventSink _eventSink;
  BOOL _attached;
}

- (instancetype)initWithAudioTrack:(RTCAudioTrack*)track {
  self = [super init];
  _track = track;
  return self;
}

- (instancetype)initWithLocalAudioTrack:(LocalAudioTrack*)track {
  self = [super init];
  _localTrack = track;
  return self;
}

- (void)detach {
  _eventSink = nil;
  if (!_attached) return;
  _attached = NO;
  [_track removeRenderer:self];
  [_localTrack removeRenderer:self];
}

- (void)close {
  FlutterEventSink reply = _eventSink;
  [self detach];
  _track = nil;
  _localTrack = nil;
  if (reply != nil) reply(FlutterEndOfEventStream);
}

- (FlutterError*)onListenWithArguments:(id)arguments
                           eventSink:(FlutterEventSink)events {
  if (!_track && !_localTrack) {
    events(FlutterEndOfEventStream);
    return nil;
  }
  _eventSink = events;
  if (!_attached) {
    _attached = YES;
    [_track addRenderer:self];
    [_localTrack addRenderer:self];
  }
  return nil;
}

- (FlutterError*)onCancelWithArguments:(id)arguments {
  [self detach];
  return nil;
}

// RTCAudioRenderer: PCM for one track — decoded samples for remote tracks,
// capture post-processing samples for local tracks. Arrives on a webrtc
// worker thread; the AVAudioPCMBuffer is only valid during the call, so
// samples are copied into s16le mono before the main-queue hop.
- (void)renderPCMBuffer:(AVAudioPCMBuffer*)pcmBuffer {
  const AVAudioFrameCount frames = pcmBuffer.frameLength;
  if (frames == 0) return;
  const AVAudioFormat* fmt = pcmBuffer.format;
  const int channels = (int)fmt.channelCount;
  if (channels <= 0 || (!pcmBuffer.floatChannelData && !pcmBuffer.int16ChannelData)) return;

  // The remote renderer path delivers non-interleaved float32; the local
  // APM adapter delivers non-interleaved int16. Downmix either to mono
  // s16le.
  NSMutableData* data =
      [NSMutableData dataWithLength:(NSUInteger)frames * 2];
  int16_t* out = (int16_t*)data.mutableBytes;
  const BOOL isFloat = fmt.commonFormat == AVAudioPCMFormatFloat32;
  for (AVAudioFrameCount i = 0; i < frames; i++) {
    float acc = 0;
    for (int c = 0; c < channels; c++) {
      const AVAudioFrameCount idx =
          fmt.isInterleaved ? i * channels + c : i;
      const int plane = fmt.isInterleaved ? 0 : c;
      if (isFloat) {
        acc += pcmBuffer.floatChannelData[plane][idx];
      } else {
        acc += pcmBuffer.int16ChannelData[plane][idx] / 32768.0f;
      }
    }
    acc /= channels;
    int v = (int)(acc * 32767.0f);
    out[i] = (int16_t)(v > 32767 ? 32767 : (v < -32768 ? -32768 : v));
  }

  FlutterStandardTypedData* pcm =
      [FlutterStandardTypedData typedDataWithBytes:data];
  NSDictionary* frame = @{
    @"pcm" : pcm,
    @"sampleRate" : @((int)fmt.sampleRate),
    @"channels" : @1,
  };
  __weak FlutterRTCAudioTrackCapture* owner = self;
  dispatch_async(dispatch_get_main_queue(), ^{
    FlutterRTCAudioTrackCapture* capture = owner;
    if (!capture) return;
    FlutterEventSink s = capture->_eventSink;
    if (s != nil) s(frame);
  });
}

@end
