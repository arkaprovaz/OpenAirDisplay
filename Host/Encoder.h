#import <Foundation/Foundation.h>
#import <CoreVideo/CoreVideo.h>
#import "Display.h"
NS_ASSUME_NONNULL_BEGIN
// Encode on one serial queue per monitor. VideoToolbox delivers output in order.
@interface OAEncoder : NSObject
@property(readonly) unsigned int encodedFrames;
- (nullable instancetype)initWithSessionID:(uint64_t)sessionID mode:(OAMode)mode;
- (BOOL)submit:(CVPixelBufferRef)image;
- (void)stop;
@end
NS_ASSUME_NONNULL_END
