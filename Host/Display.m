#import "Display.h"

// CGVirtualDisplay is private. Resolve it at runtime and fail closed if
// WindowServer changes the interface or declines a virtual monitor.
@interface OADescriptorABI : NSObject
@property(copy) NSString *name;
@property(strong) dispatch_queue_t queue;
@property unsigned int maxPixelsHigh, maxPixelsWide, serialNum, serialNumber, vendorID, productID;
@property CGSize sizeInMillimeters;
@property CGPoint redPrimary, greenPrimary, bluePrimary, whitePoint;
@end
@interface OAModeABI : NSObject
- (instancetype)initWithWidth:(NSUInteger)width height:(NSUInteger)height refreshRate:(double)rate;
@end
@interface OASettingsABI : NSObject
@property unsigned int hiDPI, rotation;
@property(copy) NSArray *modes;
@end
@interface OADisplayABI : NSObject
- (instancetype)initWithDescriptor:(OADescriptorABI *)desc;
- (BOOL)applySettings:(OASettingsABI *)settings;
@property(readonly) CGDirectDisplayID displayID;
@end

@implementation OADisplay {
    OADisplayABI *_screen;
    uint32_t _serial;
    OAMode _requested;
}

- (instancetype)initWithSlot:(NSInteger)slot mode:(OAMode)mode {
    if (!(self=[super init]) || !OAValidMode(mode) || (slot<1 || slot>OAMaxReceivers)) return nil;
    @try {
        OADescriptorABI *d=[NSClassFromString(@"CGVirtualDisplayDescriptor") new];
        d.name=[NSString stringWithFormat:@"Open Air %ld",(long)slot];
        d.queue=dispatch_get_main_queue();
        d.maxPixelsWide=OAMaxEdge;
        d.maxPixelsHigh=OAMaxEdge;
        d.sizeInMillimeters=CGSizeMake(344,344.0*mode.height/mode.width);
        d.redPrimary=CGPointMake(.64,.33);
        d.greenPrimary=CGPointMake(.30,.60);
        d.bluePrimary=CGPointMake(.15,.06);
        d.whitePoint=CGPointMake(.3127,.329);
        d.vendorID=0x4f41;
        d.productID=0x4400+(unsigned)slot;
        _serial=0x4f414400+(unsigned)slot;
        d.serialNum=_serial;
        if ([d respondsToSelector:@selector(setSerialNumber:)]) d.serialNumber=_serial;
        if (!d) return nil;
        _screen=[[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:d];
        if (!_screen || ![self applyMode:mode]) return nil;
        _displayID=_screen.displayID;
        if (!_displayID) return nil;
    } @catch (NSException *e) {
        NSLog(@"Virtual monitor unavailable (%@)",e.name);
        return nil;
    }
    return self;
}

- (BOOL)applyMode:(OAMode)m {
    if (!OAValidMode(m)) return NO;
    @try {
        OAModeABI *mode=[[NSClassFromString(@"CGVirtualDisplayMode") alloc]
            initWithWidth:m.width/m.scale height:m.height/m.scale refreshRate:OARate];
        OASettingsABI *settings=[NSClassFromString(@"CGVirtualDisplaySettings") new];
        if (!mode || !settings) return NO;
        settings.hiDPI=m.scale==2;
        if ([settings respondsToSelector:@selector(setRotation:)]) settings.rotation=0;
        settings.modes=@[mode];
        if (![_screen applySettings:settings]) return NO;
        _requested=m;
        return YES;
    } @catch (NSException *e) {
        return NO;
    }
}

// macOS may select a 1x mode with identical point dimensions (for
// instance 1920x1080 on a 4K receiver). Check the actual backing pixels.
- (BOOL)matches:(CGDisplayModeRef)m {
    return m && CGDisplayModeGetWidth(m)==_requested.width/_requested.scale &&
        CGDisplayModeGetHeight(m)==_requested.height/_requested.scale &&
        CGDisplayModeGetPixelWidth(m)==_requested.width &&
        CGDisplayModeGetPixelHeight(m)==_requested.height;
}

- (BOOL)modeReady {
    CGDisplayModeRef mode=CGDisplayCopyDisplayMode(_displayID);
    BOOL matched=[self matches:mode];
    if (mode) CGDisplayModeRelease(mode);
    return matched;
}

- (void)selectRequestedMode {
    if (!self.independent || self.modeReady) return;
    NSDictionary *options=@{(__bridge NSString *)kCGDisplayShowDuplicateLowResolutionModes:@YES};
    NSArray *modes=CFBridgingRelease(CGDisplayCopyAllDisplayModes(_displayID,(__bridge CFDictionaryRef)options));
    for (id item in modes) {
        CGDisplayModeRef mode=(__bridge CGDisplayModeRef)item;
        if ([self matches:mode] && self.independent) {
            CGDisplaySetDisplayMode(_displayID,mode,NULL);
            return;
        }
    }
}

- (BOOL)independent {
    CGDirectDisplayID d=_displayID;
    return d && CGDisplayIsOnline(d) && CGDisplayIsActive(d) &&
        !CGDisplayIsBuiltin(d) && !CGDisplayIsInMirrorSet(d) &&
        CGDisplayMirrorsDisplay(d)==kCGNullDirectDisplay &&
        CGDisplayVendorNumber(d)==0x4f41 && CGDisplaySerialNumber(d)==_serial;
}
@end
