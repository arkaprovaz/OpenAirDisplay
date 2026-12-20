#import "Receiver.h"
#ifndef DISCOVERY_TEST
#import "Transport.h"
#endif
#import <dns_sd.h>
#import <arpa/inet.h>

// The service contains only a version and IPv4 address. Browsing never
// contacts a host or sends a code. Resolution is scoped to the incoming link.
static const char *service="_oairdisplay._tcp";
#ifdef DISCOVERY_TEST
static const uint32_t browseIndex=kDNSServiceInterfaceIndexLocalOnly;
#else
static const uint32_t browseIndex=kDNSServiceInterfaceIndexAny;
#endif

@interface OAResult : NSObject
@property(nonatomic) DNSServiceRef ref;
@property(nonatomic,copy) NSString *name;
@property(nonatomic,copy) NSDictionary *host;
@end
@implementation OAResult
- (void)dealloc { if (_ref) DNSServiceRefDeallocate(_ref); }
@end

@implementation OADiscovery {
    DNSServiceRef _browser, _publisher;
    NSMutableDictionary<NSString *,OAResult *> *_results;
}
- (void)notify:(DNSServiceErrorType)error {
    if (!_changed) return;
    NSMutableArray *hosts=[NSMutableArray array];
    NSMutableSet *addresses=[NSMutableSet set];
    for (OAResult *row in _results.allValues) {
        NSString *ip=row.host[@"ip"];
        if(!ip || [addresses containsObject:ip])continue;
        [hosts addObject:row.host];
        [addresses addObject:ip];
    }
    [hosts sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){
        return [a[@"name"] localizedStandardCompare:b[@"name"]];
    }];
    NSString *issue=error ? @"Discovery unavailable. Check Local Network access." : nil;
    _changed(hosts,issue);
}
static void resolvedService(DNSServiceRef ref,DNSServiceFlags flags,uint32_t index,DNSServiceErrorType error,
    const char *full,const char *target,uint16_t port,uint16_t length,const unsigned char *txt,void *context) {
    OADiscovery *owner=(__bridge OADiscovery *)context;
    if(error || ntohs(port)!=8787 || !txt || length>1024)return;
    uint8_t len=0;
    const char *version=TXTRecordGetValuePtr(length,txt,"v",&len);
    if(!version || len!=1 || version[0]!='1')return;
    const void *data=TXTRecordGetValuePtr(length,txt,"ip",&len);
    if(!data || len<7 || len>15)return;
    NSString *ip=[[NSString alloc] initWithBytes:data length:len encoding:NSASCIIStringEncoding];
    if(!ip || [ip rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"0123456789."] invertedSet]].location!=NSNotFound)return;
#ifdef DISCOVERY_TEST
    if (![ip isEqualToString:@"192.168.72.40"] || index!=browseIndex)return;
    int route=1;
#else
    int route=OAClientRoute((char *)ip.UTF8String);
    if(!route || abs(route)!=index)return;
#endif
    for(OAResult *row in owner->_results.allValues){
        if(row.ref!=ref)continue;
        row.host=@{@"name":row.name,@"ip":ip,@"connection":route<0 ? @"Thunderbolt":@"Wi-Fi"};
        [owner notify:0];break;
    }
}
static void foundService(DNSServiceRef source,DNSServiceFlags flags,uint32_t index,DNSServiceErrorType error,
    const char *name,const char *type,const char *domain,void *context) {
    OADiscovery *owner=(__bridge OADiscovery *)context;
    if(error){[owner notify:error];return;}
    if(!name || !type || !domain || strcasecmp(domain,"local."))return;
    NSString *label=[NSString stringWithUTF8String:name];
    if(!label.length)return;
    NSString *key=[NSString stringWithFormat:@"%u/%@",index,label];
    if(flags & kDNSServiceFlagsAdd) {
        if(owner->_results.count>=24 || owner->_results[key])return;
        OAResult *row=[OAResult new];
        NSCharacterSet *allowed=[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 ()-"];
        row.name=([label rangeOfCharacterFromSet:allowed.invertedSet].location==NSNotFound && label.length<=45)?label:@"OpenAirDisplay";
        DNSServiceRef ref=NULL;
        if(DNSServiceResolve(&ref,0,index,name,type,domain,resolvedService,context))return;
        row.ref=ref;
        if(DNSServiceSetDispatchQueue(ref,dispatch_get_main_queue()))return;
        owner->_results[key]=row;
    } else {
        [owner->_results removeObjectForKey:key];
        [owner notify:0];
    }
}
static void registered(DNSServiceRef ref,DNSServiceFlags flags,DNSServiceErrorType error,
                       const char *name,const char *type,const char *domain,void *context) {
    [(__bridge OADiscovery *)context notify:error];
}
- (void)browse {
    [self stop];
    _results=[NSMutableDictionary dictionary];
    DNSServiceErrorType err=DNSServiceBrowse(&_browser,0,browseIndex,service,"local.",foundService,(__bridge void *)self);
    if(!err)err=DNSServiceSetDispatchQueue(_browser,dispatch_get_main_queue());
    if(err)[self notify:err];
}
- (void)publish:(NSString *)address interface:(int)index {
    [self stop];
    TXTRecordRef txt;
    TXTRecordCreate(&txt,0,NULL);
    TXTRecordSetValue(&txt,"ip",(uint8_t)address.length,address.UTF8String);
    TXTRecordSetValue(&txt,"v",1,"1");
    NSString *name=@"OpenAirDisplay";
#ifdef DISCOVERY_TEST
    index=(int)browseIndex;
    name=@"OpenAirDisplay Fixture";
#else
    if(index<=0){TXTRecordDeallocate(&txt);[self notify:kDNSServiceErr_BadInterfaceIndex];return;}
#endif
    DNSServiceErrorType err=DNSServiceRegister(&_publisher,0,(uint32_t)index,name.UTF8String,service,"local.",NULL,htons(8787),
        TXTRecordGetLength(&txt),TXTRecordGetBytesPtr(&txt),registered,(__bridge void *)self);
    TXTRecordDeallocate(&txt);
    if(!err)err=DNSServiceSetDispatchQueue(_publisher,dispatch_get_main_queue());
    if(err)[self notify:err];
}
- (void)stop {
    if(_browser)DNSServiceRefDeallocate(_browser);
    if(_publisher)DNSServiceRefDeallocate(_publisher);
    _browser=_publisher=NULL;
    [_results removeAllObjects];
}
- (void)dealloc { [self stop]; }
@end
