#import "FlutterScreenCaptureKitCapturer.h"

#import <CoreGraphics/CoreGraphics.h>
#import <CoreMedia/CoreMedia.h>

#if __has_include(<ScreenCaptureKit/ScreenCaptureKit.h>)
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#endif

@interface FlutterScreenCaptureKitCapturer ()
#if __has_include(<ScreenCaptureKit/ScreenCaptureKit.h>)
<SCStreamOutput, SCStreamDelegate>
#endif
@property(nonatomic, strong) RTCVideoCapturer *capturer;
@property(nonatomic, weak) id<RTCVideoCapturerDelegate> delegate;
@property(nonatomic, strong) dispatch_queue_t captureQueue;
@property(nonatomic) BOOL stopped;
#if __has_include(<ScreenCaptureKit/ScreenCaptureKit.h>)
@property(atomic, strong) SCStream *stream API_AVAILABLE(macos(12.3));
#endif
@end

@implementation FlutterScreenCaptureKitCapturer

- (instancetype)initWithDelegate:(id<RTCVideoCapturerDelegate>)delegate {
  self = [super init];
  if (self) {
    _delegate = delegate;
    _capturer = [[RTCVideoCapturer alloc] initWithDelegate:delegate];
    _captureQueue = dispatch_queue_create("com.iperius.sck.capture", DISPATCH_QUEUE_SERIAL);
  }
  return self;
}

- (void)startCaptureWithFPS:(NSInteger)fps
                   sourceId:(NSString* _Nullable)sourceId
                  onStarted:(void (^)(NSError * _Nullable error))onStarted {
#if __has_include(<ScreenCaptureKit/ScreenCaptureKit.h>)
  if (@available(macOS 12.3, *)) {
    [SCShareableContent getShareableContentWithCompletionHandler:^(SCShareableContent *content, NSError *error) {
      dispatch_async(dispatch_get_main_queue(), ^{
        if (self.stopped || error != nil) {
          onStarted(error ?: [self cancelledError]);
          return;
        }

        SCDisplay *display = [self selectDisplayFromContent:content sourceId:sourceId];
        if (display == nil) {
          onStarted([NSError errorWithDomain:@"FlutterScreenCaptureKit"
                                        code:-1
                                    userInfo:@{NSLocalizedDescriptionKey: @"No matching display"}]);
          return;
        }

        SCContentFilter *filter = [[SCContentFilter alloc] initWithDisplay:display excludingWindows:@[]];
        SCStreamConfiguration *config = [SCStreamConfiguration new];
        config.width = display.width;
        config.height = display.height;
        config.minimumFrameInterval = CMTimeMake(1, (int32_t)MAX(1, fps));
        config.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarFullRange;
        if (@available(macOS 13.0, *)) {
          config.showsCursor = YES;
        }

        SCStream *stream = [[SCStream alloc] initWithFilter:filter configuration:config delegate:self];
        NSError *addOutputError = nil;
        if (![stream addStreamOutput:self
                               type:SCStreamOutputTypeScreen
                 sampleHandlerQueue:self.captureQueue
                              error:&addOutputError]) {
          onStarted(addOutputError ?: [self cancelledError]);
          return;
        }

        self.stream = stream;
        [stream startCaptureWithCompletionHandler:^(NSError * _Nullable startError) {
          dispatch_async(dispatch_get_main_queue(), ^{
            if (self.stopped || self.stream != stream) {
              if (startError == nil) [stream stopCaptureWithCompletionHandler:nil];
              onStarted(startError ?: [self cancelledError]);
              return;
            }
            if (startError != nil) self.stream = nil;
            onStarted(startError);
          });
        }];
      });
    }];
    return;
  }
#endif

  NSError *unavailable = [NSError errorWithDomain:@"FlutterScreenCaptureKit"
                                             code:-2
                                         userInfo:@{NSLocalizedDescriptionKey: @"ScreenCaptureKit not available"}];
  onStarted(unavailable);
}

- (NSError *)cancelledError {
  return [NSError errorWithDomain:@"FlutterScreenCaptureKit"
                             code:NSUserCancelledError
                         userInfo:@{NSLocalizedDescriptionKey: @"Screen capture stopped"}];
}

- (void)stopCaptureWithCompletion:(void (^)(void))completion {
  self.stopped = YES;
#if __has_include(<ScreenCaptureKit/ScreenCaptureKit.h>)
  if (@available(macOS 12.3, *)) {
    if (self.stream == nil) {
      completion();
      return;
    }
    SCStream *stream = self.stream;
    self.stream = nil;
    [stream stopCaptureWithCompletionHandler:^(__unused NSError * _Nullable error) {
      dispatch_async(dispatch_get_main_queue(), completion);
    }];
    return;
  }
#endif
  completion();
}

#if __has_include(<ScreenCaptureKit/ScreenCaptureKit.h>)
- (void)stream:(SCStream *)stream didStopWithError:(NSError *)error API_AVAILABLE(macos(12.3)) {
  dispatch_async(dispatch_get_main_queue(), ^{
    if (self.stream != stream || self.stopped) return;
    self.stream = nil;
    if (self.onStoppedWithError) self.onStoppedWithError(error);
  });
}

- (SCDisplay *)selectDisplayFromContent:(SCShareableContent *)content
                               sourceId:(NSString *)sourceId API_AVAILABLE(macos(12.3)) {
  if (content.displays.count == 0) {
    return nil;
  }

  if (sourceId != nil) {
    NSString *displayId = sourceId;
    NSArray<NSString *> *parts = [sourceId componentsSeparatedByString:@":"];
    if (parts.count == 3 && [parts[0] isEqualToString:@"screen"]) {
      displayId = parts[1];
    }
    for (SCDisplay *display in content.displays) {
      if ([[NSString stringWithFormat:@"%u", display.displayID] isEqualToString:displayId]) {
        return display;
      }
    }
    return nil;
  }

  CGDirectDisplayID mainDisplay = CGMainDisplayID();
  for (SCDisplay *display in content.displays) {
    if (display.displayID == mainDisplay) {
      return display;
    }
  }

  return content.displays.firstObject;
}

- (void)stream:(SCStream *)stream
didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer
        ofType:(SCStreamOutputType)type API_AVAILABLE(macos(12.3)) {
  if (type != SCStreamOutputTypeScreen || self.stream != stream) {
    return;
  }

  CVPixelBufferRef pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer);
  if (pixelBuffer == nil) {
    return;
  }

  CMTime timestamp = CMSampleBufferGetPresentationTimeStamp(sampleBuffer);
  int64_t timeStampNs = (int64_t)(CMTimeGetSeconds(timestamp) * 1000000000.0);

  id<RTCVideoFrameBuffer> rtcBuffer = [[RTCCVPixelBuffer alloc] initWithPixelBuffer:pixelBuffer];
  RTCVideoFrame *frame = [[RTCVideoFrame alloc] initWithBuffer:rtcBuffer
                                                      rotation:RTCVideoRotation_0
                                                   timeStampNs:timeStampNs];
  [self.delegate capturer:self.capturer didCaptureVideoFrame:frame];
}
#endif

@end
