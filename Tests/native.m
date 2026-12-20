#import "Receiver.h"
#import "Transport.h"
#import <QuartzCore/QuartzCore.h>
static NSDictionary *status(uint64_t sid) {
    char *str=OAClientStatus(sid);
    if(!str)return nil;
    NSDictionary *s=[NSJSONSerialization JSONObjectWithData:[NSData dataWithBytes:str length:strlen(str)] options:0 error:nil];
    free(str);
    return s;
}
int main(void){
    @autoreleasepool {
        [NSApplication sharedApplication];
        // Credentials for the isolated synthetic host arrive only over a pipe.
        char request[512]={};
        if(!fgets(request,sizeof(request),stdin))return 2;
        NSDictionary *params=[NSJSONSerialization JSONObjectWithData:[NSData dataWithBytes:request length:strlen(request)] options:0 error:nil];
        char *url=(char *)[params[@"url"] UTF8String];
        char *code=(char *)[params[@"code"] UTF8String];
        if(!url || !code || !OAClientRoute(url))return 3;
        uint64_t sid=OAClientConnect(url,code,1920,1080,1);
        if(!sid) return 4;
        OAPlayer *player=[[OAPlayer alloc] initWithSession:sid];
        NSWindow *window=[[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,800,500) styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
        window.contentView=player;
        [window displayIfNeeded];
        double begin=CACurrentMediaTime(),start=0,elapsed=0;
        uint64_t first=0;
        BOOL resized=NO;
        int result=6;
        while(CACurrentMediaTime()-begin<22) @autoreleasepool {
            [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.04]];
            NSDictionary *s=status(sid);
            if([s[@"State"] isEqual:@"error"]){
                if([params[@"deny"] boolValue] && [s[@"Message"] containsString:@"didn’t match"] && !player.frames)result=0;
                else if([params[@"declined"] boolValue] && [s[@"Message"] containsString:@"declined"] && !player.frames)result=0;
                else fprintf(stderr,"Native connection failed.\n");
                break;
            }
            if([params[@"deny"] boolValue])continue;
            if(!start && player.frames>6 && player.videoWidth==1920 && player.videoHeight==1080){
                start=CACurrentMediaTime();first=player.frames;
                printf("native ready slot %d\n",[s[@"Slot"] intValue]);fflush(stdout);
            }
            if(start && !resized && CACurrentMediaTime()-start>=15){
                elapsed=CACurrentMediaTime()-start;
                printf("native 1920x1080 fps %.1f decode %.2f ms readyForDisplay %d\n",(player.frames-first)/elapsed,player.decodeSeconds*1000/player.frames,player.ready);fflush(stdout);
                if(player.frames-first<60 || !player.ready)break;
                OAClientResize(sid,1920,1200,1);
                resized=YES;
            }
            if(resized && player.videoWidth==1920 && player.videoHeight==1200 && player.ready){result=0;break;}
        }
        if(result)fprintf(stderr,"Native stopped at %dx%d, %llu frames, ready %d\n",player.videoWidth,player.videoHeight,player.frames,player.ready);
        [player stop]; OAClientLeave(sid);
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.5]];
        return result;
    }
}
