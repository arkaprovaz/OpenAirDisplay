#import "Receiver.h"
#import "Transport.h"
#import "Display.h"
#import <AVFoundation/AVFoundation.h>
#import <VideoToolbox/VideoToolbox.h>
#import <QuartzCore/QuartzCore.h>
#import <stdatomic.h>

// The decoder has a single consumer. UI work never blocks a packet callback.
@interface OAPlayer ()
@property(atomic,readwrite) uint64_t frames;
@property(atomic,readwrite) double decodeSeconds;
@property(atomic,readwrite) int videoWidth;
@property(atomic,readwrite) int videoHeight;
@end
@implementation OAPlayer {
    AVSampleBufferDisplayLayer *_video;
    AVSampleBufferVideoRenderer *_renderer;
    uint64_t _session;
    atomic_bool _stopped;
    CMVideoFormatDescriptionRef _format;
    VTDecompressionSessionRef _decoder;
}
- (instancetype)initWithSession:(uint64_t)session {
    if (!(self=[super initWithFrame:NSMakeRect(0,0,720,450)])) return nil;
    _session=session;
    _video=[AVSampleBufferDisplayLayer layer];
    _video.backgroundColor=NSColor.blackColor.CGColor;
    _video.videoGravity=AVLayerVideoGravityResizeAspect;
    _renderer=_video.sampleBufferRenderer;
    self.layer=_video;
    self.wantsLayer=YES;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE,0),^{ [self receive]; });
    return self;
}
- (BOOL)ready { return _video.readyForDisplay; }
- (void)stop {
    atomic_store(&_stopped,true);
    [_renderer flushWithRemovalOfDisplayedImage:YES completionHandler:nil];
}
- (void)reset {
    if (_decoder) {
        VTDecompressionSessionWaitForAsynchronousFrames(_decoder);
        VTDecompressionSessionInvalidate(_decoder);
        CFRelease(_decoder);
        _decoder=NULL;
    }
    if (_format) { CFRelease(_format); _format=NULL; }
}
- (void)receive {
    const int capacity=8*1024*1024;
    NSMutableData *memory=[NSMutableData dataWithLength:capacity];
    while (!_stopped) @autoreleasepool {
        int count=OAClientRead(_session,memory.mutableBytes,capacity);
        if(count<0) break;
        if(count>0 && ![self decode:memory.bytes length:count]) OAClientKey(_session);
    }
    [self reset];
    [_renderer flushWithRemovalOfDisplayedImage:YES completionHandler:nil];
}
- (BOOL)decode:(const uint8_t *)bytes length:(size_t)n {
    const uint8_t *sets[2]={NULL,NULL};
    size_t lengths[2]={0};
    for(size_t off=0;off<n;){
        if (n-off<5) return NO;
        size_t size=OSReadBigInt32(bytes,off);
        off+=4;
        if(size==0 || size>n-off) return NO;
        unsigned type=bytes[off]&31;
        if(type==7 || type==8){
            if(size>65535) return NO;
            sets[type-7]=bytes+off;
            lengths[type-7]=size;
        }
        off+=size;
    }
    if(sets[0] || sets[1]){
        CMVideoFormatDescriptionRef fmt=NULL;
        if(!sets[0] || !sets[1] || CMVideoFormatDescriptionCreateFromH264ParameterSets(NULL,2,sets,lengths,4,&fmt)) return NO;
        CMVideoDimensions dim=CMVideoFormatDescriptionGetDimensions(fmt);
        if(dim.width<1 || dim.height<1 || dim.width>OAMaxEdge || dim.height>OAMaxEdge || dim.width*dim.height>OAMaxPixels){
            CFRelease(fmt);return NO;
        }
        if(_format && CFEqual(fmt,_format)) CFRelease(fmt);
        else {
            [self reset]; _format=fmt;
            NSDictionary *spec=@{(__bridge NSString *)kVTVideoDecoderSpecification_EnableHardwareAcceleratedVideoDecoder:@YES};
            NSDictionary *attrs=@{(__bridge NSString *)kCVPixelBufferIOSurfacePropertiesKey:@{}};
            if(VTDecompressionSessionCreate(NULL,fmt,(__bridge CFDictionaryRef)spec,(__bridge CFDictionaryRef)attrs,NULL,&_decoder)){
                [self reset];return NO;
            }
            VTSessionSetProperty(_decoder,kVTDecompressionPropertyKey_RealTime,kCFBooleanTrue);
        }
    }
    if(!_decoder)return NO;
    CMBlockBufferRef block=NULL;
    if(CMBlockBufferCreateWithMemoryBlock(NULL,NULL,n,NULL,NULL,0,n,0,&block))return NO;
    CMSampleBufferRef compressed=NULL;
    BOOL ok=CMBlockBufferReplaceDataBytes(bytes,block,0,n)==noErr &&
        CMSampleBufferCreateReady(NULL,block,_format,1,0,NULL,1,&n,&compressed)==noErr;
    CFRelease(block);
    if(!ok)return NO;
    double begin=CACurrentMediaTime();
    __block BOOL produced=NO;
    OSStatus status=VTDecompressionSessionDecodeFrameWithOutputHandler(_decoder,compressed,0,NULL,
        ^(OSStatus err,VTDecodeInfoFlags flags,CVImageBufferRef image,CMTime pts,CMTime duration){
            if(err || !image || self->_stopped) return;
            produced=YES;
            self.decodeSeconds+=CACurrentMediaTime()-begin;
            self.videoWidth=(int)CVPixelBufferGetWidth(image);
            self.videoHeight=(int)CVPixelBufferGetHeight(image);
            self.frames++;
            if(self->_renderer.requiresFlushToResumeDecoding) [self->_renderer flush];
            if(!self->_renderer.readyForMoreMediaData)return;
            CMVideoFormatDescriptionRef f=NULL;
            if(CMVideoFormatDescriptionCreateForImageBuffer(NULL,image,&f))return;
            CMSampleTimingInfo timing={kCMTimeInvalid,CMClockGetTime(CMClockGetHostTimeClock()),kCMTimeInvalid};
            CMSampleBufferRef out=NULL;
            if(!CMSampleBufferCreateReadyWithImageBuffer(NULL,image,f,&timing,&out)){
                CFMutableDictionaryRef dict=(CFMutableDictionaryRef)CFArrayGetValueAtIndex(CMSampleBufferGetSampleAttachmentsArray(out,true),0);
                CFDictionarySetValue(dict,kCMSampleAttachmentKey_DisplayImmediately,kCFBooleanTrue);
                if(!self->_stopped)[self->_renderer enqueueSampleBuffer:out];
                CFRelease(out);
            }
            CFRelease(f);
        });
    CFRelease(compressed);
    return !status && produced;
}
@end
