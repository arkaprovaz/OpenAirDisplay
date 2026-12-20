#import "Receiver.h"
int main(void) {
    @autoreleasepool {
        OADiscovery *a=[OADiscovery new],*b=[OADiscovery new];
        __block BOOL found=NO,gone=NO;
        a.changed=^(NSArray *list,NSString *issue){
            if (list.count && [list[0][@"ip"] isEqual:@"192.168.72.40"])found=YES;
            if(!list.count && found)gone=YES;
        };
        [a browse];
        [b publish:@"192.168.72.40" interface:1];
        for(int i=0;i<100 && !found;i++)[[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
        [b stop];
        for(int i=0;i<100 && !gone;i++)[[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
        [a stop];printf("Local-only Bonjour found %d removed %d\n",found,gone);
        return found && gone ? 0:1;
    }
}
