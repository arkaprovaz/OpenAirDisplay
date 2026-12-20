#import <AppKit/AppKit.h>
NS_ASSUME_NONNULL_BEGIN
@interface OAPlayer : NSView
@property(atomic,readonly) uint64_t frames;
@property(atomic,readonly) double decodeSeconds;
@property(atomic,readonly) int videoWidth;
@property(atomic,readonly) int videoHeight;
@property(readonly) BOOL ready;
- (instancetype)initWithSession:(uint64_t)session;
- (void)stop;
@end

@interface OADiscovery : NSObject
@property(nonatomic,copy,nullable) void (^changed)(NSArray<NSDictionary<NSString *,NSString *> *> *,NSString * _Nullable);
- (void)browse;
- (void)publish:(NSString *)address interface:(int)index;
- (void)stop;
@end
NS_ASSUME_NONNULL_END
