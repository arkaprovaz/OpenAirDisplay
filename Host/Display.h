#import "../Transport/OADisplayLimits.h"
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
NS_ASSUME_NONNULL_BEGIN
enum { OARate=60, OAMaxEdge=3840, OAMaxPixels=3840*2160 };
typedef struct { int width, height, scale; } OAMode;
static inline BOOL OAValidMode(OAMode m) {
    return m.width>=320 && m.height>=320 && m.width<=OAMaxEdge && m.height<=OAMaxEdge &&
        m.width*m.height<=OAMaxPixels && !(m.width%2 || m.height%2) &&
        (m.scale==1 || m.scale==2);
}
@interface OADisplay : NSObject
@property(readonly) CGDirectDisplayID displayID;
@property(readonly) BOOL independent;
@property(readonly) BOOL modeReady;
- (nullable instancetype)initWithSlot:(NSInteger)slot mode:(OAMode)mode;
- (void)selectRequestedMode;
- (BOOL)applyMode:(OAMode)mode;
@end
NS_ASSUME_NONNULL_END
