#import <CoreGraphics/CoreGraphics.h>
#import "../Transport/OADisplayLimits.h"
#include <stdio.h>

// Inspect only display configuration. No screen content or passcodes.
int main(void) {
    CGDirectDisplayID displays[32];
    uint32_t count=0, found=0;
    if (CGGetOnlineDisplayList(32,displays,&count)!=kCGErrorSuccess) return 1;
    for (unsigned i=0;i<count;i++) {
        CGDirectDisplayID d=displays[i];
        if (CGDisplayVendorNumber(d)!=0x4f41) continue;
        uint32_t slot=CGDisplaySerialNumber(d)-0x4f414400;
        if (slot<1 || slot>OAMaxReceivers) continue;
        CGRect bounds=CGDisplayBounds(d);
        CGDisplayModeRef mode=CGDisplayCopyDisplayMode(d);
        if (mode) {
            printf("%zux%zu pixels, ",CGDisplayModeGetPixelWidth(mode),CGDisplayModeGetPixelHeight(mode));
            CGDisplayModeRelease(mode);
        }
        printf("Open Air %u, display ID %u, %.0f by %.0f points, active=%d, mirrored=%d, built-in=%d\n",
            slot,d,bounds.size.width,bounds.size.height,CGDisplayIsActive(d),
            CGDisplayIsInMirrorSet(d),CGDisplayIsBuiltin(d));
        found++;
    }
    printf("%u Open Air displays online\n",found);
    return 0;
}
