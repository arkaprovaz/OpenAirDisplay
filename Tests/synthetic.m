#import "Transport.h"
#import "Encoder.h"
#import "Display.h"
#import <QuartzCore/QuartzCore.h>
#include <unistd.h>
#include <fcntl.h>

extern int32_t OATestDisconnect(int32_t command, uint64_t id);

// A moving stripe on distinct solid colours, never screen content.
static BOOL sendFrame(OAEncoder *encoder, int slot, unsigned frame, OAMode mode) {
    CVPixelBufferRef pixel=NULL;
    NSDictionary *config=@{(__bridge NSString *)kCVPixelBufferIOSurfacePropertiesKey:@{}};
    if (CVPixelBufferCreate(NULL,mode.width,mode.height,kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
                            (__bridge CFDictionaryRef)config,&pixel)) return NO;
    CVPixelBufferLockBaseAddress(pixel,0);
    size_t stride=CVPixelBufferGetBytesPerRowOfPlane(pixel,0);
    uint8_t *base=CVPixelBufferGetBaseAddressOfPlane(pixel,0);
    memset(base,slot?155:90,stride*mode.height);
    memset(base+stride*((frame*8)%(mode.height-40)),210,stride*40);
    uint8_t *uv=CVPixelBufferGetBaseAddressOfPlane(pixel,1);
    size_t bytes=CVPixelBufferGetBytesPerRowOfPlane(pixel,1)*mode.height/2;
    uint16_t tint=slot==0?0xd050:slot==1?0x50c8:0x4040;
    memset_pattern4(uv,(uint16_t[]){tint,tint},bytes);
    CVPixelBufferUnlockBaseAddress(pixel,0);
    BOOL ok=[encoder submit:pixel];
    CVPixelBufferRelease(pixel);
    return ok;
}

int main(void) {
    @autoreleasepool {
        if (fcntl(3,F_GETFD)<0 || !OATestStart()) return 1;
        OAEncoder *enc[OAMaxReceivers]={nil};
        uint64_t ids[OAMaxReceivers]={0};
        OAMode last[OAMaxReceivers]={0};
        unsigned frame=0;
        double start=CACurrentMediaTime();
        double next=start;
        signal(SIGPIPE,SIG_IGN);
        fcntl(0,F_SETFL,O_NONBLOCK);
        while (CACurrentMediaTime()-start < 150) @autoreleasepool {
            char cmd;
            ssize_t n=read(0,&cmd,1);
            if (n==0 || (n==1 && cmd=='q')) break;
            if(n==1 && (cmd=='m' || cmd=='u')) OARequireApproval(cmd=='m');
            char *data=OAStatus();
            // Only pass ephemeral test credentials over an inherited pipe.
            if (n==1 && cmd=='s' && dprintf(3,"%s\n",data)<0) break;
            NSDictionary *status=[NSJSONSerialization JSONObjectWithData:
                [NSData dataWithBytes:data length:strlen(data)] options:0 error:nil];
            free(data);
            if(n==1 && (cmd=='a'||cmd=='d') && [status[@"Pending"] isKindOfClass:NSDictionary.class]) {
                OADecide([status[@"Pending"][@"ID"] unsignedLongLongValue], cmd=='a');
            }
            if(n==1 && (cmd=='p' || cmd=='n' || cmd=='y' || cmd=='r' || cmd=='e')) {
                int32_t command=cmd=='p'?1:cmd=='n'?2:cmd=='y'?3:cmd=='r'?4:5;
                if(OATestDisconnect(command,[status[@"Slots"][0][@"ID"] unsignedLongLongValue])) return 5;
            }
            for (int i=0;i<OAMaxReceivers;i++) {
                NSDictionary *slot=status[@"Slots"][i];
                uint64_t sid=[slot[@"ID"] unsignedLongLongValue];
                OAMode mode={[slot[@"Width"] intValue],[slot[@"Height"] intValue],[slot[@"Scale"] intValue]};
                if (ids[i]!=sid || last[i].width!=mode.width || last[i].height!=mode.height || last[i].scale!=mode.scale) {
                    last[i]=mode;
                    [enc[i] stop];
                    enc[i]=nil;
                    ids[i]=sid;
                }
                if (![slot[@"Connected"] boolValue]) continue;
                if (!enc[i]) enc[i]=[[OAEncoder alloc] initWithSessionID:sid mode:mode];
                if (!enc[i] || !sendFrame(enc[i],i,frame,mode)) {
                    fprintf(stderr,"Encoder failed on slot %d\n",i+1);
                    return 2;
                }
            }
            frame++;
            next+=1./OARate;
            double delay=next-CACurrentMediaTime();
            if (delay>0) usleep(delay*1e6);
            else if (delay<-.1) next=CACurrentMediaTime();
        }
        OAStop();
        for (int i=0;i<OAMaxReceivers;i++) [enc[i] stop];
    }
}
