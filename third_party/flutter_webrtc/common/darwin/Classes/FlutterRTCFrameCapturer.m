#if TARGET_OS_IPHONE
#import <Flutter/Flutter.h>
#elif TARGET_OS_OSX
#import <FlutterMacOS/FlutterMacOS.h>
#endif

#import "FlutterRTCFrameCapturer.h"

@import CoreImage;
@import CoreVideo;

@implementation FlutterRTCFrameCapturer {
  RTCVideoTrack* _track;
  NSString* _path;
  FlutterResult _result;
  bool _gotFrame;
}

- (instancetype)initWithTrack:(RTCVideoTrack*)track
                       toPath:(NSString*)path
                       result:(FlutterResult)result {
  self = [super init];
  if (self) {
    _gotFrame = false;
    _track = track;
    _path = path;
    _result = result;
    [track addRenderer:self];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
      @synchronized(self) {
        if (self->_gotFrame) return;
        self->_gotFrame = true;
      }
      [self finish:[FlutterError errorWithCode:@"CaptureFrameTimeout"
                                       message:@"No video frame received"
                                       details:nil]];
    });
  }
  return self;
}

- (void)setSize:(CGSize)size {
}

- (void)renderFrame:(nullable RTCVideoFrame*)frame {
  if (frame == nil) return;
  @synchronized(self) {
    if (_gotFrame) return;
    _gotFrame = true;
  }
  id<RTCVideoFrameBuffer> buffer = frame.buffer;
  CVPixelBufferRef pixelBufferRef;
  bool shouldRelease;
  if (![buffer isKindOfClass:[RTCCVPixelBuffer class]]) {
    pixelBufferRef = [FlutterRTCFrameCapturer convertToCVPixelBuffer:frame];
    shouldRelease = true;
  } else {
    pixelBufferRef = ((RTCCVPixelBuffer*)buffer).pixelBuffer;
    shouldRelease = false;
  }
  if (pixelBufferRef == NULL) {
    [self finish:[FlutterError errorWithCode:@"CaptureFrameFailed"
                                     message:@"Could not allocate a frame buffer"
                                     details:nil]];
    return;
  }
  CIImage* ciImage = [CIImage imageWithCVPixelBuffer:pixelBufferRef];
  CGRect outputSize;
  if (@available(iOS 11, macOS 10.13, *)) {
    switch (frame.rotation) {
      case RTCVideoRotation_90:
        ciImage = [ciImage imageByApplyingCGOrientation:kCGImagePropertyOrientationRight];
        outputSize = CGRectMake(0, 0, frame.height, frame.width);
        break;
      case RTCVideoRotation_180:
        ciImage = [ciImage imageByApplyingCGOrientation:kCGImagePropertyOrientationDown];
        outputSize = CGRectMake(0, 0, frame.width, frame.height);
        break;
      case RTCVideoRotation_270:
        ciImage = [ciImage imageByApplyingCGOrientation:kCGImagePropertyOrientationLeft];
        outputSize = CGRectMake(0, 0, frame.height, frame.width);
        break;
      default:
        outputSize = CGRectMake(0, 0, frame.width, frame.height);
        break;
    }
  } else {
    outputSize = CGRectMake(0, 0, frame.width, frame.height);
  }
  CIContext* tempContext = [CIContext contextWithOptions:nil];
  CGImageRef cgImage = [tempContext createCGImage:ciImage fromRect:outputSize];
  if (cgImage == NULL) {
    if (shouldRelease) CVPixelBufferRelease(pixelBufferRef);
    [self finish:[FlutterError errorWithCode:@"CaptureFrameFailed"
                                     message:@"Could not convert the video frame"
                                     details:nil]];
    return;
  }
  NSData* imageData;
#if TARGET_OS_IPHONE
  UIImage* uiImage = [UIImage imageWithCGImage:cgImage];
  if ([[_path pathExtension] isEqualToString:@"jpg"]) {
    imageData = UIImageJPEGRepresentation(uiImage, 1.0f);
  } else {
    imageData = UIImagePNGRepresentation(uiImage);
  }
#else
  NSBitmapImageRep* newRep = [[NSBitmapImageRep alloc] initWithCGImage:cgImage];
  [newRep setSize:NSSizeToCGSize(outputSize.size)];
  NSDictionary<NSBitmapImageRepPropertyKey, id>* quality = @{NSImageCompressionFactor : @1.0f};
  if ([[_path pathExtension] isEqualToString:@"jpg"]) {
    imageData = [newRep representationUsingType:NSBitmapImageFileTypeJPEG properties:quality];
  } else {
    imageData = [newRep representationUsingType:NSBitmapImageFileTypePNG properties:quality];
  }
#endif
  CGImageRelease(cgImage);
  if (shouldRelease)
    CVPixelBufferRelease(pixelBufferRef);

  // Ensure the parent directory exists before writing the file
  NSString* parentDir = [_path stringByDeletingLastPathComponent];
  NSFileManager* fileManager = [NSFileManager defaultManager];
  if (![fileManager fileExistsAtPath:parentDir]) {
    NSError* dirError = nil;
    [fileManager createDirectoryAtPath:parentDir
           withIntermediateDirectories:YES
                            attributes:nil
                                 error:&dirError];
    if (dirError) {
      NSLog(@"[CaptureFrame] Failed to create directory: %@, error: %@", parentDir, dirError);
    }
  }

  if (imageData && [imageData writeToFile:_path atomically:NO]) {
    [self finish:nil];
  } else {
    [self finish:[FlutterError errorWithCode:@"CaptureFrameFailed"
                                     message:@"Failed to write image data to file"
                                     details:nil]];
  }
}

- (void)finish:(id)value {
  dispatch_async(dispatch_get_main_queue(), ^{
    [self->_track removeRenderer:self];
    self->_track = nil;
    FlutterResult reply = self->_result;
    self->_result = nil;
    if (reply) reply(value);
  });
}

+ (CVPixelBufferRef)convertToCVPixelBuffer:(RTCVideoFrame*)frame {
  id<RTCI420Buffer> i420Buffer = [frame.buffer toI420];
  CVPixelBufferRef outputPixelBuffer = NULL;
  size_t w = (size_t)roundf(i420Buffer.width);
  size_t h = (size_t)roundf(i420Buffer.height);
  NSDictionary* pixelAttributes = @{(id)kCVPixelBufferIOSurfacePropertiesKey : @{}};
  if (CVPixelBufferCreate(kCFAllocatorDefault, w, h, kCVPixelFormatType_32BGRA,
                         (__bridge CFDictionaryRef)(pixelAttributes),
                         &outputPixelBuffer) != kCVReturnSuccess) {
    return NULL;
  }
  if (CVPixelBufferLockBaseAddress(outputPixelBuffer, 0) != kCVReturnSuccess) {
    CVPixelBufferRelease(outputPixelBuffer);
    return NULL;
  }
  [RTCYUVHelper I420ToARGB:i420Buffer.dataY
                srcStrideY:i420Buffer.strideY
                      srcU:i420Buffer.dataU
                srcStrideU:i420Buffer.strideU
                      srcV:i420Buffer.dataV
                srcStrideV:i420Buffer.strideV
                   dstARGB:CVPixelBufferGetBaseAddress(outputPixelBuffer)
             dstStrideARGB:(int)CVPixelBufferGetBytesPerRow(outputPixelBuffer)
                     width:i420Buffer.width
                    height:i420Buffer.height];
  CVPixelBufferUnlockBaseAddress(outputPixelBuffer, 0);
  return outputPixelBuffer;
}

@end
