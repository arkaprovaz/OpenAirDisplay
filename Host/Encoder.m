#import "Display.h"
#import "Encoder.h"
#import "Transport.h"
#import <VideoToolbox/VideoToolbox.h>
#import <QuartzCore/QuartzCore.h>
#import <stdatomic.h>

static BOOL appendUnit(NSMutableData *out,const void *bytes,size_t length) {
    if (!bytes || !length) return NO;
    static const uint8_t prefix[]={0,0,0,1};
    [out appendBytes:prefix length:sizeof(prefix)];
    [out appendBytes:bytes length:length];
    return YES;
}

// Convert length-prefixed AVC to Annex B. Include decoder configuration
// on every IDR so a browser can recover immediately after a lost packet.
static NSData *annexB(CMSampleBufferRef sample) {
    CMBlockBufferRef data=CMSampleBufferGetDataBuffer(sample);
    if (!data) return nil;
    size_t length=CMBlockBufferGetDataLength(data);
    NSMutableData *out=[NSMutableData dataWithCapacity:length+128];
    NSArray *attachments=(__bridge NSArray *)CMSampleBufferGetSampleAttachmentsArray(sample,false);
    BOOL key=![attachments.firstObject[(__bridge NSString *)kCMSampleAttachmentKey_NotSync] boolValue];
    if (key) {
        CMFormatDescriptionRef format=CMSampleBufferGetFormatDescription(sample);
        size_t count=0;
        int nalWidth=0;
        if (CMVideoFormatDescriptionGetH264ParameterSetAtIndex(format,0,NULL,NULL,&count,&nalWidth) || nalWidth!=4) return nil;
        for (size_t i=0;i<count;i++) {
            const uint8_t *unit=NULL;
            size_t n=0;
            if (CMVideoFormatDescriptionGetH264ParameterSetAtIndex(format,i,&unit,&n,NULL,NULL) ||
                !appendUnit(out,unit,n)) return nil;
        }
    }
    NSMutableData *storage=[NSMutableData dataWithLength:length];
    char *buf=storage.mutableBytes;
    if (CMBlockBufferCopyDataBytes(data,0,length,buf)) return nil;
    for (size_t offset=0;offset<length;) {
        if (length-offset<4) return nil;
        uint32_t n;
        memcpy(&n,buf+offset,4);
        n=CFSwapInt32BigToHost(n);
        offset+=4;
        if (n>length-offset || !appendUnit(out,buf+offset,n)) return nil;
        offset+=n;
    }
    return out;
}

@implementation OAEncoder {
    VTCompressionSessionRef _vt;
    uint64_t _sid;
    double _last;
    atomic_bool _failed;
    atomic_uint _encodedFrames;
}

- (instancetype)initWithSessionID:(uint64_t)sessionID mode:(OAMode)mode {
    if (!(self=[super init]) || !OAValidMode(mode)) return nil;
    _sid=sessionID;
    NSDictionary *spec=@{
        (__bridge NSString *)kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder:@YES,
        (__bridge NSString *)kVTVideoEncoderSpecification_EnableLowLatencyRateControl:@YES
    };
    OSStatus err=VTCompressionSessionCreate(NULL,mode.width,mode.height,kCMVideoCodecType_H264,
                        (__bridge CFDictionaryRef)spec,NULL,NULL,NULL,NULL,&_vt);
    if (err) return nil;
    // Increase the budget for finer text at high resolutions while keeping
    // multiple streams practical on local Wi-Fi.
    int bitrate=(int)fmin(29000000,fmax(5000000,12000000*pow((double)mode.width*mode.height/2073600,.63)));
    NSDictionary *props=@{
        (__bridge NSString *)kVTCompressionPropertyKey_RealTime:@YES,
        (__bridge NSString *)kVTCompressionPropertyKey_AllowFrameReordering:@NO,
        (__bridge NSString *)kVTCompressionPropertyKey_ProfileLevel:(__bridge NSString *)kVTProfileLevel_H264_ConstrainedBaseline_AutoLevel,
        (__bridge NSString *)kVTCompressionPropertyKey_AverageBitRate:@(bitrate),
        (__bridge NSString *)kVTCompressionPropertyKey_ExpectedFrameRate:@(OARate),
        (__bridge NSString *)kVTCompressionPropertyKey_MaxKeyFrameInterval:@(OARate*2),
        (__bridge NSString *)kVTCompressionPropertyKey_MaxKeyFrameIntervalDuration:@2
    };
    if (VTSessionSetProperties(_vt,(__bridge CFDictionaryRef)props) ||
        VTCompressionSessionPrepareToEncodeFrames(_vt)) return nil;
    return self;
}

- (unsigned int)encodedFrames {return atomic_load(&_encodedFrames);}

- (BOOL)submit:(CVPixelBufferRef)image {
    if (!_vt || _failed) return NO;
    double now=CACurrentMediaTime();
    double duration=_last ? fmax(.001,fmin(.5,now-_last)) : 1./OARate;
    _last=now;
    NSDictionary *frame=OANeedsKey(_sid)?@{(__bridge NSString *)kVTEncodeFrameOptionKey_ForceKeyFrame:@YES}:nil;
    OSStatus result=VTCompressionSessionEncodeFrameWithOutputHandler(_vt,image,CMTimeMakeWithSeconds(now,90000),
        kCMTimeInvalid,(__bridge CFDictionaryRef)frame,NULL,
        ^(OSStatus status, VTEncodeInfoFlags flags, CMSampleBufferRef sample) {
            @autoreleasepool {
                if (flags & kVTEncodeInfo_FrameDropped) return;
                NSData *bytes=(status==noErr && sample)?annexB(sample):nil;
                if (!bytes.length) {self->_failed=true;return;}
                atomic_fetch_add(&self->_encodedFrames,1);
                OAFrame(self->_sid,(void *)bytes.bytes,(int)bytes.length,duration);
            }
        });
    return result==noErr;
}

- (void)stop {
    if (_vt) {
        VTCompressionSessionCompleteFrames(_vt,kCMTimeInvalid);
        VTCompressionSessionInvalidate(_vt);
        CFRelease(_vt);
        _vt=NULL;
    }
}
- (void)dealloc {[self stop];}
@end
