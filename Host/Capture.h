#import <Foundation/Foundation.h>
#import "Display.h"
NS_ASSUME_NONNULL_BEGIN
@interface OACapture : NSObject
@property(readonly) unsigned int encodedFrames;
@property(readonly) uint64_t sessionID;
@property(atomic,readonly,nullable) NSString *failure;
- (instancetype)initWithSlot:(NSInteger)slot sessionID:(uint64_t)sessionID
                        mode:(OAMode)mode replacing:(nullable OACapture *)previous;
@property(readonly) OAMode mode;
@property(readonly) BOOL canReduce;
- (void)stop;
@end
NS_ASSUME_NONNULL_END
