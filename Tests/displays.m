#import <AppKit/AppKit.h>
#import "Display.h"

static void waitForSystem(double seconds) {
    NSDate *until=[NSDate dateWithTimeIntervalSinceNow:seconds];
    while (until.timeIntervalSinceNow>0) @autoreleasepool {
        NSEvent *event=[NSApp nextEventMatchingMask:NSEventMaskAny untilDate:[NSDate dateWithTimeIntervalSinceNow:0.05] inMode:NSDefaultRunLoopMode dequeue:YES];
        if (event) [NSApp sendEvent:event];
    }
}

static BOOL inspect(OADisplay *screen,OAMode m){
    if (!screen) return NO;
    CGDirectDisplayID d=screen.displayID;
    CGRect r=CGDisplayBounds(d);
    CGFloat scale=0;
    for (NSScreen *s in NSScreen.screens) {
        if ([s.deviceDescription[@"NSScreenNumber"] unsignedIntValue]==d) scale=s.backingScaleFactor;
    }
    if (scale!=m.scale) {
        NSDictionary *options=@{(__bridge NSString *)kCGDisplayShowDuplicateLowResolutionModes:@YES};
        NSArray *modes=CFBridgingRelease(CGDisplayCopyAllDisplayModes(d,(__bridge CFDictionaryRef)options));
        for (id item in modes) {
            CGDisplayModeRef mode=(__bridge CGDisplayModeRef)item;
            printf("option=%zu/%zu ",CGDisplayModeGetWidth(mode),CGDisplayModeGetPixelWidth(mode));
        }
    }
    printf("backing=%.0fx%.0f scale=%.1f ",r.size.width*scale,r.size.height*scale,scale);
    printf("id=%u vendor=%x serial=%x independent=%d builtin=%d mirrored=%d x=%.0f y=%.0f size=%.0fx%.0f\n",
            d,CGDisplayVendorNumber(d),CGDisplaySerialNumber(d),screen.independent,CGDisplayIsBuiltin(d),
            CGDisplayIsInMirrorSet(d),r.origin.x,r.origin.y,r.size.width,r.size.height);
    return scale==m.scale && screen.independent && screen.modeReady && r.size.width==m.width/m.scale && r.size.height==m.height/m.scale;
}

static BOOL online(CGDirectDisplayID id) {
    CGDirectDisplayID screens[32];
    uint32_t count=0;
    if (CGGetOnlineDisplayList(32,screens,&count)!=kCGErrorSuccess) return YES;
    for (int i=0;i<count;i++) if (screens[i]==id) return YES;
    return NO;
}

int main(void){
    @autoreleasepool {
        if ([NSRunningApplication runningApplicationsWithBundleIdentifier:@"local.openairdisplay.mac"].count ||
            [NSRunningApplication runningApplicationsWithBundleIdentifier:@"local.openairdisplay.host"].count ||
            [NSRunningApplication runningApplicationsWithBundleIdentifier:@"local.openairdisplay.preview.thunderbolt"].count) {
            puts("Quit the host before running the display test.");
            return 77;
        }
        [NSApplication sharedApplication];
        [NSApp finishLaunching];
        CGDirectDisplayID ids[32];
        uint32_t count=0;
        if (CGGetOnlineDisplayList(32,ids,&count)!=kCGErrorSuccess || count==32) return 77;
        for (int i=0;i<count;i++) if (CGDisplayVendorNumber(ids[i])==0x4f41) {
            puts("Active Open Air display. Skipping the virtual display test.");
            return 77;
        }
        CGDirectDisplayID d1,d2,d3;
        BOOL ok;
        @autoreleasepool {
            OAMode mac={2560,1664,2}, windows={1920,1080,1};
            OADisplay *a=[[OADisplay alloc] initWithSlot:1 mode:mac];
            waitForSystem(.75);
            OADisplay *b=[[OADisplay alloc] initWithSlot:2 mode:windows];
            waitForSystem(.75);
            OAMode additional={1920,1200,1};
            OADisplay *c=[[OADisplay alloc] initWithSlot:3 mode:additional];
            waitForSystem(1.5);
            d3=c.displayID;
            [c selectRequestedMode];
            [a selectRequestedMode]; [b selectRequestedMode]; waitForSystem(.4);
            d1=a.displayID;
            d2=b.displayID;
            BOOL first=inspect(a,mac),second=inspect(b,windows);
            ok=first && second && inspect(c,additional) && d1!=d2 && d3!=d1 && d3!=d2 &&
                !CGRectIntersectsRect(CGDisplayBounds(d1),CGDisplayBounds(d3)) &&
                !CGRectIntersectsRect(CGDisplayBounds(d2),CGDisplayBounds(d3)) &&
                !CGRectIntersectsRect(CGDisplayBounds(d1),CGDisplayBounds(d2));
            OAMode modes[]={{2560,1600,2},{3024,1964,2},{2880,1800,2},{3840,2160,2},{1920,1200,1},{3024,1964,2},{3840,2160,2}};
            for (int i=0; i<sizeof(modes)/sizeof(*modes); i++) {
                BOOL applied=[a applyMode:modes[i]];
                waitForSystem(.6);
                [a selectRequestedMode];
                waitForSystem(.4);
                printf("Mode %dx%d @%d applied=%d ready=%d\n",modes[i].width,modes[i].height,modes[i].scale,applied,a.modeReady);
                BOOL ready=inspect(a,modes[i]);
                ok=ok && applied && ready && a.displayID==d1 && b.displayID==d2 && b.independent && b.modeReady && c.independent && c.modeReady && c.displayID==d3;
            }
            a=nil;
            b=nil; c=nil;
        }
        for (int i=0;i<60 && (online(d1)||online(d2)||online(d3));i++) waitForSystem(.1);
        BOOL clean=!online(d1) && !online(d2) && !online(d3);
        printf("online after release %d %d %d\n",online(d1),online(d2),online(d3));
        printf("separation=%s removed=%s\n",ok?"PASS":"FAIL",clean?"PASS":"FAIL");
        return !(ok && clean);
    }
}
