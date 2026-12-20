#import "Capture.h"
#import "Display.h"
#import "Encoder.h"
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import <QuartzCore/QuartzCore.h>
#import <stdatomic.h>

@interface OACapture () <SCStreamDelegate, SCStreamOutput>
@property(atomic,readwrite,copy) NSString *failure;
@end

@implementation OACapture {
    OADisplay *_display;
    SCStream *_stream;
    dispatch_queue_t _frames;
    dispatch_source_t _timer;
    OAEncoder *_encoder;
    CVPixelBufferRef _lastImage;
    double _lastFrame, _pausedSince;
    atomic_bool _stopped;
}

- (instancetype)initWithSlot:(NSInteger)slot sessionID:(uint64_t)sessionID mode:(OAMode)mode replacing:(OACapture *)previous {
    if (!(self=[super init])) return nil;
    _sessionID=sessionID;
    _frames=dispatch_queue_create("local.openair.frames",DISPATCH_QUEUE_SERIAL);
    _mode=mode;
    if (previous && previous.sessionID==sessionID) {
        // Keep the same monitor alive. Stop and drain the old capture
        // before enabling a different encoder on this RTP track.
        _display=previous->_display;
        [previous stop];
    }
    if (_display) {
        if (![_display applyMode:mode]) {
            _canReduce=YES;
            self.failure=@"macOS couldn’t resize this display. Reconnect the display.";
            return self;
        }
    } else {
        _display=[[OADisplay alloc] initWithSlot:slot mode:mode];
    }
    if (!_display) {_canReduce=YES; self.failure=@"macOS couldn’t create a virtual display. Check the macOS version."; }
    else [self discover:20];
    return self;
}

// WindowServer and ScreenCaptureKit publish new displays asynchronously.
- (void)discover:(int)remaining {
    if (!remaining) {
        _canReduce=_display.independent;
        self.failure=@"No independent screen appeared. Turn off display mirroring, then reconnect.";
        return;
    }
    __weak OACapture *weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,200*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        OACapture *owner=weakSelf;
        if (!owner || owner->_stopped) return;
        if (remaining==18 || remaining==12) [owner->_display selectRequestedMode];
        if (!owner->_display.independent || !owner->_display.modeReady) {[owner discover:remaining-1];return;}
        [SCShareableContent getShareableContentExcludingDesktopWindows:NO onScreenWindowsOnly:NO
            completionHandler:^(SCShareableContent *content,NSError *error){
                dispatch_async(dispatch_get_main_queue(),^{
                    OACapture *s=weakSelf;
                    if (!s || s->_stopped) return;
                    if (error) {
                        s.failure=@"Allow Screen & System Audio Recording for OpenAirDisplay, then quit and reopen it.";
                        return;
                    }
                    for (SCDisplay *screen in content.displays) {
                        if (screen.displayID==s->_display.displayID && s->_display.independent && s->_display.modeReady) {
                            NSMutableArray *excluded=[NSMutableArray array];
                            for (SCRunningApplication *app in content.applications)
                                if (app.processID==getpid()) [excluded addObject:app];
                            if (!excluded.count) {
                                s.failure=@"Couldn’t exclude the host window. Reopen OpenAirDisplay and try again.";
                                return;
                            }
                            [s begin:screen excluding:excluded];return;
                        }
                    }
                    [s discover:remaining-1];
                });
            }];
    });
}

- (void)begin:(SCDisplay *)screen excluding:(NSArray *)excluded {
    _encoder=[[OAEncoder alloc] initWithSessionID:_sessionID mode:_mode];
    if (!_encoder) {_canReduce=YES; self.failure=@"The H.264 encoder is unavailable. Close other video apps and reconnect.";return;}
    SCStreamConfiguration *config=[SCStreamConfiguration new];
    config.width=_mode.width;
    config.height=_mode.height;
    config.minimumFrameInterval=CMTimeMake(1,OARate);
    config.queueDepth=3;
    config.pixelFormat=kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange;
    config.colorSpaceName=kCGColorSpaceSRGB;
    config.showsCursor=YES;
    config.capturesAudio=NO;
    // Exclude this host app, including the next pairing code, even if moved.
    SCContentFilter *filter=[[SCContentFilter alloc] initWithDisplay:screen
        excludingApplications:excluded exceptingWindows:@[]];
    _stream=[[SCStream alloc] initWithFilter:filter configuration:config delegate:self];
    NSError *err=nil;
    if (![_stream addStreamOutput:self type:SCStreamOutputTypeScreen sampleHandlerQueue:_frames error:&err]) {
        self.failure=@"Couldn’t prepare screen capture. Restart the host and reconnect.";return;
    }
    __weak OACapture *weakSelf=self;
    [_stream startCaptureWithCompletionHandler:^(NSError *error) {
        if (error) dispatch_async(dispatch_get_main_queue(),^{
            OACapture *s=weakSelf;
            if (!s || s->_stopped) return;
            s->_canReduce=YES;
            s.failure=@"Capture couldn’t start. Check Screen Recording permission, then reopen the host.";
        });
    }];
    _timer=dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER,0,0,_frames);
    dispatch_source_set_timer(_timer,dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC/2),NSEC_PER_SEC/4,20000000);
    dispatch_source_set_event_handler(_timer,^{
        OACapture *s=weakSelf;
        if (!s || s->_stopped || s.failure) return;
        if (!s->_display.independent) {s.failure=@"Display removed or mirrored. Check Displays and reconnect.";return;}
        if (s->_pausedSince) {
            if (CACurrentMediaTime()-s->_pausedSince>3)
                s.failure=@"Capture paused. Check the display and reconnect.";
            return;
        }
        // On a static desktop the capture engine may emit nothing. Keep
        // responding to keyframe requests without retaining a frame history.
        if (s->_lastImage && CACurrentMediaTime()-s->_lastFrame>.45) [s encode];
    });
    dispatch_resume(_timer);
}

- (unsigned int)encodedFrames {return _encoder.encodedFrames;}

- (void)encode {
    _lastFrame=CACurrentMediaTime();
    if (![_encoder submit:_lastImage]) {
        dispatch_async(dispatch_get_main_queue(),^{
            self->_canReduce=YES;
            self.failure=@"Video encoding stopped. Reconnect the display.";
        });
    }
}

- (void)stream:(SCStream *)stream didOutputSampleBuffer:(CMSampleBufferRef)sample ofType:(SCStreamOutputType)type {
    if (_stopped || self.failure || type!=SCStreamOutputTypeScreen) return;
    if (!_display.independent) {self.failure=@"Display removed or mirrored. Check Displays and reconnect.";return;}
    NSArray *items=(__bridge NSArray *)CMSampleBufferGetSampleAttachmentsArray(sample,false);
    NSNumber *status=items.firstObject[SCStreamFrameInfoStatus];
    if (!status || status.integerValue==SCFrameStatusIdle) return;
    if (status.integerValue==SCFrameStatusBlank || status.integerValue==SCFrameStatusSuspended) {
        if (!_pausedSince) _pausedSince=CACurrentMediaTime();
        CVPixelBufferRelease(_lastImage);
        _lastImage=NULL;
        return;
    }
    if (status.integerValue==SCFrameStatusStopped) {
        self.failure=@"Screen capture was interrupted. Reconnect when the display is active.";
        return;
    }
    if (status.integerValue!=SCFrameStatusComplete && status.integerValue!=SCFrameStatusStarted) return;
    CVPixelBufferRef image=CMSampleBufferGetImageBuffer(sample);
    if (!image) return;
    if (CVPixelBufferGetWidth(image)!=_mode.width || CVPixelBufferGetHeight(image)!=_mode.height) {
        self.failure=@"macOS returned an unexpected capture size. Reconnect this display.";
        return;
    }
    _pausedSince=0;
    CVPixelBufferRelease(_lastImage);
    _lastImage=CVPixelBufferRetain(image);
    [self encode];
}

- (void)stream:(SCStream *)stream didStopWithError:(NSError *)error {
    if (!_stopped) self.failure=@"Screen capture ended. Check permission and reconnect.";
}

// Called on the main thread. Drain the serial encoder queue before
// releasing the monitor. The transport revokes the session ID first.
- (void)stop {
    if (atomic_exchange(&_stopped,true)) return;
    if (_timer) dispatch_source_cancel(_timer);
    if (_stream) {
        [_stream removeStreamOutput:self type:SCStreamOutputTypeScreen error:NULL];
        [_stream stopCaptureWithCompletionHandler:nil];
        _stream=nil;
    }
    dispatch_sync(_frames,^{
        [self->_encoder stop];
        CVPixelBufferRelease(self->_lastImage);
        self->_lastImage=NULL;
    });
    _display=nil;
}
@end
