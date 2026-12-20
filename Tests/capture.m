#import <AppKit/AppKit.h>
#import <stdatomic.h>
#import "Capture.h"
#import "Display.h"
#import "Transport.h"

// Count successful encoder outputs and immediately discard the data.
// Neither pixels nor encoded samples are copied, stored, displayed or sent.
static atomic_uint frames[OAMaxReceivers];
int OANeedsKey(uint64_t id) {
    return id>=1 && id<=OAMaxReceivers && atomic_load(&frames[id-1])==0;
}

void OAFrame(uint64_t id,void *buf,int size,double seconds) {
    if (id>=1 && id<=OAMaxReceivers && buf && size>0) atomic_fetch_add(&frames[id-1],1);
}

static void pump(void) {
    @autoreleasepool {
        [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
    }
}

// Refuse to compete for a display identity with an existing host or test.
static int monitors(void) {
    uint32_t count=0;
    CGDirectDisplayID ids[32];
    if (CGGetOnlineDisplayList(32,ids,&count)!=kCGErrorSuccess || count>=32) return -1;
    int total=0;
    for (uint32_t i=0;i<count;i++) {
        if (CGDisplayVendorNumber(ids[i])!=0x4f41) continue;
        if (CGDisplayIsBuiltin(ids[i]) || CGDisplayIsInMirrorSet(ids[i])) return -1;
        total++;
    }
    return total;
}

int main(void) {
    @autoreleasepool {
        // Never ask for privileges, alter TCC, or interact with the running host.
        if (!CGPreflightScreenCaptureAccess()) {
            puts("SKIP: this diagnostic has no Screen Recording access. No displays created.");
            return 77;
        }
        if ([NSRunningApplication runningApplicationsWithBundleIdentifier:@"local.openairdisplay.mac"].count ||
            [NSRunningApplication runningApplicationsWithBundleIdentifier:@"local.openairdisplay.host"].count ||
            [NSRunningApplication runningApplicationsWithBundleIdentifier:@"local.openairdisplay.preview.thunderbolt"].count ||
            monitors()!=0) {
            puts("SKIP: the host or another virtual display is active.");
            return 77;
        }
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        [NSApp finishLaunching];
        // Keep a real app window so the production self-exclusion check
        // can find this process in SCShareableContent.
        NSWindow *window=[[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,360,84)
            styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
        window.title=@"OpenAirDisplay • Capture Test";
        NSTextField *label=[NSTextField labelWithString:@"Counting frames on three temporary displays…"];
        [label sizeToFit];
        label.frameOrigin=NSMakePoint(20,32);
        [window.contentView addSubview:label];
        [window center];
        [window orderFront:nil];
        BOOL passed=NO;
        @autoreleasepool {
            OACapture *a=[[OACapture alloc] initWithSlot:1 sessionID:1 mode:(OAMode){2560,1664,2} replacing:nil];
            OACapture *b=[[OACapture alloc] initWithSlot:2 sessionID:2 mode:(OAMode){1920,1080,1} replacing:nil];
            OACapture *c=[[OACapture alloc] initWithSlot:3 sessionID:3 mode:(OAMode){1920,1200,1} replacing:nil];
            NSDate *deadline=[NSDate dateWithTimeIntervalSinceNow:14];
            while (deadline.timeIntervalSinceNow>0 && !a.failure && !b.failure && !c.failure) {
                pump();
                if (atomic_load(&frames[0])>=3 && atomic_load(&frames[1])>=3 && atomic_load(&frames[2])>=3 && monitors()==OAMaxReceivers) {
                    passed=YES; break;
                }
            }
            [a stop]; [b stop]; [c stop];
            if (a.failure || b.failure || c.failure) {
                passed=NO;
                fprintf(stderr,"Capture failed: %s\n",(a.failure ?: b.failure ?: c.failure).UTF8String);
            }
            a=nil; b=nil; c=nil;
        }
        [window orderOut:nil];
        NSDate *deadline=[NSDate dateWithTimeIntervalSinceNow:8];
        while (deadline.timeIntervalSinceNow>0 && monitors()!=0) pump();
        BOOL removed=monitors()==0;
        printf("Encoded frames %u, %u and %u. Cleanup %s.\n",atomic_load(&frames[0]),atomic_load(&frames[1]),atomic_load(&frames[2]),
            removed?"passed":"failed");
        return passed && removed ? 0 : 1;
    }
}
