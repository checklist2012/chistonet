#import "YZMediaPlayer.h"
#import "YZStreamProxy.h"
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#include <dlfcn.h>
#include <math.h>
#include <arpa/inet.h>

static const int32_t YZTimescale = 600;
static const NSTimeInterval YZTimeStep = 0.25;
static char YZStatusContext;
static char YZRateContext;
static char YZBufferContext;
static char YZSizeContext;
static char YZDisplayContext;
// notification names and keys of ios 6 are plain strings here, the symbols are absent from the ios 5 runtime
static NSString *const YZInterruptionName = @"AVAudioSessionInterruptionNotification";
static NSString *const YZInterruptionTypeKey = @"AVAudioSessionInterruptionTypeKey";
// the number of players that hold the playback audio session, which is released with the last of them
static NSUInteger YZSessionHolders;

@interface YZMediaPlayer () {
    yozora_core *_core;
    unsigned _mediaID;
    NSString *_title;
    AVPlayer *_player;
    AVPlayerItem *_item;
    AVPlayerLayer *_layer;
    id _timeToken;
    double _rate;
    double _volume;
    BOOL _muted;
    BOOL _wantPlaying;
    BOOL _ended;
    BOOL _shut;
    BOOL _observing;
    BOOL _layerObserving;
    BOOL _holdsSession;
    BOOL _keepSession;
    BOOL _sentSize;
    BOOL _sentFrame;
    BOOL _displayEvents;
    BOOL _failed;
    BOOL _audioTracksLoading;
    BOOL _resumePending;
    BOOL _hasReportedBuffer;
    NSInteger _lastReadyState;
    double _lastReportedTime;
    double _lastBufferedStart;
    double _lastBufferedEnd;
    NSTimeInterval _lastResumeAttempt;
    CGSize _lastPresentationSize;
    NSUInteger _seekToken;
    unsigned _streamID;
    unsigned _streamGeneration;
}
- (void)send:(yozora_media_event_kind)kind value:(double)value extra:(double)extra;
- (void)reportItem;
- (void)reportBuffer;
- (void)reportSize;
- (void)failWithError:(NSError *)error;
- (void)updateSession;
- (BOOL)activateSession:(AVAudioSession *)session category:(NSString *)category;
- (void)applyVolume;
- (void)resumeIfNeeded;
@end


// Direct AVPlayer access for anonymous media on the local network.
// External streams and MediaSource retain the existing stream proxy.
static BOOL YZDirectLocalMedia(NSURL *url,
                               const yozora_media_request *request) {
    if (!url || !request)
        return NO;

    if (![[[url scheme] lowercaseString] isEqualToString:@"http"])
        return NO;

    if ([url user] || [url password] || request->cookie[0])
        return NO;

    struct in_addr address;

    const char *host = [[url host] UTF8String];

    if (!host || inet_pton(AF_INET, host, &address) != 1)
        return NO;

    uint32_t ip = ntohl(address.s_addr);

    return
        (ip & 0xFF000000U) == 0x0A000000U ||
        (ip & 0xFFF00000U) == 0xAC100000U ||
        (ip & 0xFFFF0000U) == 0xC0A80000U;
}

@implementation YZMediaPlayer

@synthesize mediaID = _mediaID;
@synthesize title = _title;

- (id)initWithRequest:(const yozora_media_request *)request core:(yozora_core *)core {
    self = [super init];
    if (!self)
        return nil;
    _core = core;
    _mediaID = request->id;
    _title = [[NSString stringWithUTF8String:request->title] copy];
    _rate = 1;
    _volume = 1;
    _lastReadyState = -1;
    _lastReportedTime = -1;
    // a MediaSource of a page has no address: its stream is made by the core and served by the proxy from memory
    BOOL local = strncmp(request->url, "yozora-hls:", 11) == 0;
    NSURL *url = [NSURL URLWithString:[NSString stringWithUTF8String:request->url]];
    NSString *scheme = [[url scheme] lowercaseString];
    if (local) {
        NSURL *playURL = [[YZStreamProxy shared] localURLForMediaID:_mediaID core:_core stream:&_streamID generation:&_streamGeneration];
        if (!playURL) {
            NSLog(@"yozora: media %u has no stream of a media source", _mediaID);
            [self send:YOZORA_MEDIA_ERROR value:4 extra:0];
            _shut = YES;
            _failed = YES;
            return self;
        }
        NSLog(@"yozora: media %u plays the stream of a media source at %@", _mediaID, [playURL path]);
        url = playURL;
    } else if (!url || !([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"])) {
        [self send:YOZORA_MEDIA_ERROR value:4 extra:0];
        _shut = YES;
        _failed = YES;
        return self;
    }
    // the stream goes through the app proxy: it verifies certificates against the app roots and sends the
    // cookie and referer of the page, which the system player does not. when the proxy cannot run (no socket,
    // no roots) the address is played directly
    BOOL directLocal = !local && YZDirectLocalMedia(url, request);

    NSURL *playURL = (local || directLocal)
        ? url
        : [[YZStreamProxy shared]
            proxiedURLForRequest:request
            stream:&_streamID
            generation:&_streamGeneration];

    NSLog(@"chistonet-media: player %u transport=%@",
          _mediaID,
          local ? @"mse" : directLocal ? @"direct-local" : @"proxy");
    if (!playURL) {
        NSLog(@"yozora: media %u plays %@ without the proxy", _mediaID, [url host]);
        _streamID = 0;
        playURL = url;
    }
    _player = [[AVPlayer alloc] initWithURL:playURL];
    _item = [_player.currentItem retain];
    if (!_item) {
        [self send:YOZORA_MEDIA_ERROR value:4 extra:0];
        _shut = YES;
        _failed = YES;
        return self;
    }
    if (request->video) {
        _layer = [[AVPlayerLayer playerLayerWithPlayer:_player] retain];
        // the page already sized the layer to the picture, with the proportions of the video
        _layer.videoGravity = AVLayerVideoGravityResize;
        _layer.backgroundColor = [[UIColor blackColor] CGColor];
        // readyForDisplay exists from ios 6, earlier systems send the first picture with the first data
        if ([_layer respondsToSelector:@selector(isReadyForDisplay)]) {
            [_layer addObserver:self forKeyPath:@"readyForDisplay" options:0 context:&YZDisplayContext];
            _layerObserving = YES;
            _displayEvents = YES;
        }
    }
    [_item addObserver:self forKeyPath:@"status" options:0 context:&YZStatusContext];
    [_item addObserver:self forKeyPath:@"loadedTimeRanges" options:0 context:&YZBufferContext];
    [_item addObserver:self forKeyPath:@"playbackLikelyToKeepUp" options:0 context:&YZBufferContext];
    [_item addObserver:self forKeyPath:@"playbackBufferEmpty" options:0 context:&YZBufferContext];
    [_item addObserver:self forKeyPath:@"presentationSize" options:0 context:&YZSizeContext];
    [_player addObserver:self forKeyPath:@"rate" options:0 context:&YZRateContext];
    _observing = YES;
    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserver:self selector:@selector(itemEnded:) name:AVPlayerItemDidPlayToEndTimeNotification object:_item];
    [center addObserver:self selector:@selector(itemFailed:) name:AVPlayerItemFailedToPlayToEndTimeNotification object:_item];
    [center addObserver:self selector:@selector(sessionInterrupted:) name:YZInterruptionName object:nil];
    [center addObserver:self selector:@selector(appBecameActive:) name:UIApplicationDidBecomeActiveNotification object:nil];
    // the block does not retain the player, shutDown removes the observer before the player goes
    __block YZMediaPlayer *player = self;
    _timeToken = [[_player addPeriodicTimeObserverForInterval:CMTimeMakeWithSeconds(YZTimeStep, YZTimescale) queue:NULL
                                                   usingBlock:^(CMTime time) { [player tick:CMTimeGetSeconds(time)]; }] retain];
    // The item may have changed status before KVO registration.
    // Read its initial state after every observer is installed.
    if (_item.status == AVPlayerItemStatusReadyToPlay) {
        [self reportItem];
    } else if (_item.status == AVPlayerItemStatusFailed) {
        [self failWithError:_item.error];
    }

    if (_layer && _displayEvents && !_sentFrame &&
        [[_layer valueForKey:@"readyForDisplay"] boolValue] && !_shut) {
        _sentFrame = YES;
        [self send:YOZORA_MEDIA_FRAME value:0 extra:0];
    }

    return self;
}

- (void)dealloc {
    [self shutDown];
    [_layer release];
    [_title release];
    [super dealloc];
}

- (BOOL)playing { return !_shut && _player.rate > 0; }
- (BOOL)failed { return _failed; }
- (double)position {
    double seconds = _player ? CMTimeGetSeconds([_player currentTime]) : 0;
    return isfinite(seconds) && seconds > 0 ? seconds : 0;
}
- (double)duration {
    double seconds = _item && CMTIME_IS_NUMERIC(_item.duration) ? CMTimeGetSeconds(_item.duration) : 0;
    return isfinite(seconds) && seconds > 0 ? seconds : 0;
}

- (double)bufferedEnd {
    if (!_item)
        return 0;
    double position = CMTimeGetSeconds([_player currentTime]);
    for (NSValue *value in _item.loadedTimeRanges) {
        CMTimeRange range = [value CMTimeRangeValue];
        double start = CMTimeGetSeconds(range.start);
        double end = start + CMTimeGetSeconds(range.duration);
        if (isfinite(start) && isfinite(end) && position + 0.5 >= start && position <= end + 0.5)
            return end;
    }
    return 0;
}

// asked to play, not ended, and the picture does not move: the stream opens or ran dry
- (BOOL)buffering {
    return !_shut && !_failed && _wantPlaying && !_ended && _player.rate == 0;
}

- (BOOL)muted { return _muted; }
- (void)setMuted:(BOOL)muted {
    if (_shut || muted == _muted)
        return;
    _muted = muted;
    [self applyVolume];
    [self updateSession];
}

- (double)playbackRate { return _rate; }
- (void)setPlaybackRate:(double)rate {
    if (_shut || !isfinite(rate) || rate <= 0)
        return;
    _rate = rate;
    if (_wantPlaying)
        _player.rate = (float)_rate;
}

- (void)skipBy:(double)seconds {
    if (_shut || !isfinite(seconds))
        return;
    double target = self.position + seconds;
    double length = self.duration;
    if (length > 0)
        target = MIN(target, length);
    [self seekTo:MAX(target, 0)];
}

- (CALayer *)videoLayer {
    return _shut ? nil : _layer;
}

- (void)send:(yozora_media_event_kind)kind value:(double)value extra:(double)extra {
    if (!_core || _shut)
        return;

    if (kind == YOZORA_MEDIA_READY) {
        NSInteger ready = value != 0;

        if (_lastReadyState == ready)
            return;

        _lastReadyState = ready;
    }

    if (kind == YOZORA_MEDIA_TIME) {
        if (fabs(value - _lastReportedTime) < 0.015)
            return;

        _lastReportedTime = value;
    }

    if (kind == YOZORA_MEDIA_BUFFERED) {
        if (_hasReportedBuffer &&
            fabs(value - _lastBufferedStart) < 0.05 &&
            fabs(extra - _lastBufferedEnd) < 0.05)
            return;

        _hasReportedBuffer = YES;
        _lastBufferedStart = value;
        _lastBufferedEnd = extra;
    }

    yozora_core_media_event(
        _core, _mediaID, kind, value, extra);
}

#pragma mark requests

- (void)handleRequest:(const yozora_media_request *)request {
    if (_shut)
        return;
    switch (request->command) {
    case YOZORA_MEDIA_PLAY:
        if (request->value > 0)
            _rate = request->value;
        [self play];
        break;
    case YOZORA_MEDIA_PAUSE:
        [self pause];
        break;
    case YOZORA_MEDIA_SEEK:
        [self seekTo:request->value];
        break;
    case YOZORA_MEDIA_VOLUME:
        _volume = request->value;
        _muted = request->muted != 0;
        [self applyVolume];
        [self updateSession];
        break;
    case YOZORA_MEDIA_RATE:
        if (request->value > 0)
            _rate = request->value;
        if (_wantPlaying)
            _player.rate = (float)_rate;
        break;
    case YOZORA_MEDIA_CLOSE:
        [self shutDown];
        break;
    default:
        break;
    }
}

- (void)play {
    _wantPlaying = YES;
    _keepSession = YES;
    _ended = NO;
    BOOL held = _holdsSession;
    [self updateSession];
    // a session kept through a pause may have been deactivated by the system while the app was away
    if (held)
        [self appBecameActive:nil];

    if (_item.status == AVPlayerItemStatusFailed) {
        [self failWithError:_item.error];
        return;
    }

    if (_rate == 1.0)
        [_player play];
    else
        _player.rate = (float)_rate;
}

- (void)pause {
    _wantPlaying = NO;
    [_player pause];
}

- (void)seekTo:(double)seconds {
    if (!isfinite(seconds))
        return;
    _ended = NO;
    _lastReadyState = -1;
    _lastReportedTime = -1;
    _hasReportedBuffer = NO;
    NSUInteger token = ++_seekToken;
    YZMediaPlayer *player = self;
    [_player seekToTime:CMTimeMakeWithSeconds(MAX(seconds, 0), YZTimescale) completionHandler:^(BOOL finished) {
        dispatch_async(dispatch_get_main_queue(), ^{
            // a newer seek replaced this one, its own completion reports
            if (!finished || player->_shut || token != player->_seekToken)
                return;
            [player send:YOZORA_MEDIA_SEEKED value:CMTimeGetSeconds([player->_player currentTime]) extra:0];
        });
    }];
}

// ios 7 has volume and muted on the player, earlier systems get the same through an audio mix on the tracks.
// set by key because the ios 5 headers do not declare them
- (void)applyVolume {
    if ([_player respondsToSelector:@selector(setMuted:)]) {
        [_player setValue:[NSNumber numberWithFloat:(float)_volume] forKey:@"volume"];
        [_player setValue:[NSNumber numberWithBool:_muted] forKey:@"muted"];
        return;
    }
    float volume = _muted ? 0 : (float)_volume;
    AVAsset *asset = _item.asset;

    AVKeyValueStatus status =
        [asset statusOfValueForKey:@"tracks" error:NULL];

    if (status != AVKeyValueStatusLoaded) {
        if (!_audioTracksLoading &&
            (status == AVKeyValueStatusUnknown ||
             status == AVKeyValueStatusLoading)) {

            _audioTracksLoading = YES;

            [asset loadValuesAsynchronouslyForKeys:
                [NSArray arrayWithObject:@"tracks"]
                completionHandler:^{

                dispatch_async(dispatch_get_main_queue(), ^{
                    _audioTracksLoading = NO;

                    if (!_shut && _item.asset == asset &&
                        [asset statusOfValueForKey:@"tracks"
                                             error:NULL] ==
                            AVKeyValueStatusLoaded) {
                        [self applyVolume];
                    }
                });
            }];
        }

        return;
    }

    NSArray *tracks =
        [asset tracksWithMediaType:AVMediaTypeAudio];
    if (![tracks count])
        return;
    NSMutableArray *parameters = [NSMutableArray array];
    for (AVAssetTrack *track in tracks) {
        AVMutableAudioMixInputParameters *input = [AVMutableAudioMixInputParameters audioMixInputParametersWithTrack:track];
        [input setVolume:volume atTime:kCMTimeZero];
        [parameters addObject:input];
    }
    AVMutableAudioMix *mix = [AVMutableAudioMix audioMix];
    mix.inputParameters = parameters;
    _item.audioMix = mix;
}

// without the playback category the silent switch mutes the sound of a video; a muted video leaves the audio of other apps alone.
// the session stays active through a pause: deactivating it on every pause and activating it on every play tore the
// audio pipeline of the player down and up again under the resumed sound (crackle, a dropped start, silence until the
// next pause). it is let go when the video ends, is interrupted, is muted or closed
- (void)updateSession {
    BOOL needed = _keepSession && !_muted && _volume > 0 && !_shut;
    if (needed == _holdsSession)
        return;
    // the ios 16 sdk binds these exports to AVFAudio instead of the AVFoundation present on ios 5 and 7
    Class sessionClass = NSClassFromString(@"AVAudioSession");
    AVAudioSession *session = [sessionClass sharedInstance];
    NSString *const *category = (NSString *const *)dlsym(RTLD_DEFAULT, "AVAudioSessionCategoryPlayback");
    if (!session || (needed && (!category || !*category))) {
        NSLog(@"yozora: playback audio session is unavailable");
        return;
    }
    NSError *error = nil;
    if (needed) {
        // a player that failed to take the session does not hold it, so the next play asks again
        if (![self activateSession:session category:*category])
            return;
        _holdsSession = YES;
        ++YZSessionHolders;
    } else {
        _holdsSession = NO;
        if (--YZSessionHolders == 0 && ![session setActive:NO error:&error] && error)
            NSLog(@"yozora: audio session release: %@", error);
    }
}

// another app or a call can leave the session on a category that is silent for a video. the category is set only
// when it differs: setting it again on a running session is a category change for the route, which the player hears
- (BOOL)activateSession:(AVAudioSession *)session category:(NSString *)category {
    NSError *error = nil;
    if ((![[session category] isEqualToString:category] && ![session setCategory:category error:&error]) || ![session setActive:YES error:&error]) {
        NSLog(@"yozora: audio session: %@", error);
        return NO;
    }
    return YES;
}

// the system deactivates the session while the app is away or after a call, a player that holds it asks for it again
- (void)appBecameActive:(NSNotification *)notification {
    (void)notification;
    if (_shut || !_holdsSession)
        return;
    Class sessionClass = NSClassFromString(@"AVAudioSession");
    NSString *const *category = (NSString *const *)dlsym(RTLD_DEFAULT, "AVAudioSessionCategoryPlayback");
    if ([sessionClass sharedInstance] && category && *category)
        [self activateSession:[sessionClass sharedInstance] category:*category];
}

- (void)sessionInterrupted:(NSNotification *)notification {
    if (_shut || ![[[notification userInfo] objectForKey:YZInterruptionTypeKey] intValue])
        return;
    // a call or an alarm took the audio: the page is told that the player paused, it plays again only when asked
    if (_wantPlaying) {
        _wantPlaying = NO;
        [_player pause];
        [self send:YOZORA_MEDIA_PAUSED value:0 extra:0];
    }
    _keepSession = NO;
    [self updateSession];
}

#pragma mark state

- (void)observeValueForKeyPath:(NSString *)path ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if (context != &YZStatusContext && context != &YZRateContext && context != &YZBufferContext && context != &YZSizeContext && context != &YZDisplayContext) {
        [super observeValueForKeyPath:path ofObject:object change:change context:context];
        return;
    }
    // key value observers may run on the thread that changed the value
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self observeValueForKeyPath:path ofObject:object change:change context:context]; });
        return;
    }
    if (_shut)
        return;
    if (context == &YZStatusContext) {
        if (_item.status == AVPlayerItemStatusFailed) {
            [self failWithError:_item.error];
            return;
        }
        if (_item.status == AVPlayerItemStatusReadyToPlay)
            [self reportItem];
    } else if (context == &YZBufferContext) {
        [self reportBuffer];
    } else if (context == &YZSizeContext) {
        [self reportSize];
    } else if (context == &YZDisplayContext) {
        if ([[_layer valueForKey:@"readyForDisplay"] boolValue] && !_sentFrame) {
            _sentFrame = YES;
            [self send:YOZORA_MEDIA_FRAME value:0 extra:0];
        }
    } else {
        [self reportRate];
    }
}

// the length, the size and the first words on buffering, once the item knows what it is

- (void)resumeIfNeeded {
    if (_resumePending || _shut || _failed ||
        !_wantPlaying || _ended || _player.rate != 0 ||
        _item.status != AVPlayerItemStatusReadyToPlay)
        return;

    _resumePending = YES;

    NSTimeInterval now =
        [NSDate timeIntervalSinceReferenceDate];

    double delay =
        MAX(0.0, 0.5 - (now - _lastResumeAttempt));

    dispatch_after(
        dispatch_time(
            DISPATCH_TIME_NOW,
            (int64_t)(delay * NSEC_PER_SEC)),
        dispatch_get_main_queue(), ^{

        _resumePending = NO;

        if (_shut || _failed || !_wantPlaying ||
            _ended || _player.rate != 0 ||
            _item.status != AVPlayerItemStatusReadyToPlay)
            return;

        _lastResumeAttempt =
            [NSDate timeIntervalSinceReferenceDate];

        if (_rate == 1.0)
            [_player play];
        else
            _player.rate = (float)_rate;
    });
}

- (void)reportItem {
    CMTime length = _item.duration;
    double seconds = CMTIME_IS_NUMERIC(length) ? CMTimeGetSeconds(length) : 0;
    [self send:YOZORA_MEDIA_DURATION value:(isfinite(seconds) && seconds > 0) ? seconds : 0 extra:0];
    [self reportSize];
    [self applyVolume];
    [self reportBuffer];

    NSLog(@"chistonet-media: player %u ready duration=%.3f",
          _mediaID, seconds);

    [self resumeIfNeeded];
}

- (void)reportSize {
    if (_item.status != AVPlayerItemStatusReadyToPlay)
        return;
    CGSize size = _item.presentationSize;
    BOOL known = size.width >= 1 && size.height >= 1;
    // a video that is still at 0 by 0 is told again when the size arrives, sound has no size at all
    if (_layer && !known)
        return;
    if (_sentSize && CGSizeEqualToSize(_lastPresentationSize, size))
        return;

    _lastPresentationSize = size;
    _sentSize = YES;
    [self send:YOZORA_MEDIA_SIZE value:known ? size.width : 0 extra:known ? size.height : 0];
    if (known && !_displayEvents && !_sentFrame) {
        _sentFrame = YES;
        [self send:YOZORA_MEDIA_FRAME value:0 extra:0];
    }
}

- (void)reportBuffer {
    if (_item.status != AVPlayerItemStatusReadyToPlay)
        return;
    double position = CMTimeGetSeconds([_player currentTime]);
    for (NSValue *value in _item.loadedTimeRanges) {
        CMTimeRange range = [value CMTimeRangeValue];
        double start = CMTimeGetSeconds(range.start);
        double end = start + CMTimeGetSeconds(range.duration);
        if (isfinite(start) && isfinite(end) && position + 0.5 >= start && position <= end + 0.5) {
            [self send:YOZORA_MEDIA_BUFFERED value:start extra:end];
            break;
        }
    }
    BOOL buffered = NO;

    if (isfinite(position)) {
        for (NSValue *value in _item.loadedTimeRanges) {
            CMTimeRange range = [value CMTimeRangeValue];
            double start = CMTimeGetSeconds(range.start);
            double end = CMTimeGetSeconds(
                CMTimeRangeGetEnd(range));

            if (isfinite(start) && isfinite(end) &&
                position >= start - 0.1 &&
                end > position + 0.15) {
                buffered = YES;
                break;
            }
        }
    }

    BOOL ready =
        _item.playbackLikelyToKeepUp ||
        _item.playbackBufferFull ||
        (buffered && !_item.playbackBufferEmpty);

    if (ready) {
        [self send:YOZORA_MEDIA_READY value:1 extra:0];

        [self resumeIfNeeded];
    } else if (_item.playbackBufferEmpty && _wantPlaying) {
        [self send:YOZORA_MEDIA_READY value:0 extra:0];
    }
}

- (void)reportRate {
    if (_player.rate > 0) {
        _ended = NO;
        [self send:YOZORA_MEDIA_PLAYING value:0 extra:0];
        return;
    }
    // a stop that nobody asked for is the player running dry; the user's pause and the end of the stream are reported on their own
    if (_wantPlaying && !_ended)
        [self send:YOZORA_MEDIA_READY value:0 extra:0];
    else if (!_ended)
        [self send:YOZORA_MEDIA_PAUSED value:0 extra:0];
}

- (void)tick:(double)seconds {
    if (_shut || !isfinite(seconds) || seconds < 0)
        return;
    [self send:YOZORA_MEDIA_TIME value:seconds extra:0];
}

- (void)itemEnded:(NSNotification *)notification {
    (void)notification;
    if (_shut)
        return;
    _ended = YES;
    _wantPlaying = NO;
    _keepSession = NO;
    [self send:YOZORA_MEDIA_ENDED value:0 extra:0];
    [self updateSession];
}

- (void)itemFailed:(NSNotification *)notification {
    [self failWithError:[[notification userInfo] objectForKey:AVPlayerItemFailedToPlayToEndTimeErrorKey]];
}

// 2 for the network, 4 for a stream the system does not open, 3 for the rest
- (void)failWithError:(NSError *)error {
    if (_shut)
        return;
    _failed = YES;
    NSLog(@"chistonet-media: player %u failed domain=%@ code=%ld",
          _mediaID,
          [error domain],
          (long)[error code]);

    NSError *underlying =
        [[error userInfo] objectForKey:NSUnderlyingErrorKey];

    if (underlying) {
        NSLog(@"chistonet-media: underlying domain=%@ code=%ld",
              [underlying domain],
              (long)[underlying code]);
    }
    int code = 3;
    if ([[error domain] isEqualToString:NSURLErrorDomain])
        code = 2;
    else if ([error code] == -11828 || [error code] == -11829 || [error code] == -11800)
        code = 4;
    [self send:YOZORA_MEDIA_ERROR value:code extra:0];
    [self shutDown];
}

- (void)shutDown {
    if (_shut)
        return;
    _shut = YES;
    _wantPlaying = NO;
    [self updateSession];
    unsigned releasedStream = _streamID;
    unsigned releasedGeneration = _streamGeneration;

    _streamID = 0;
    if (_observing) {
        [_item removeObserver:self forKeyPath:@"status" context:&YZStatusContext];
        [_item removeObserver:self forKeyPath:@"loadedTimeRanges" context:&YZBufferContext];
        [_item removeObserver:self forKeyPath:@"playbackLikelyToKeepUp" context:&YZBufferContext];
        [_item removeObserver:self forKeyPath:@"playbackBufferEmpty" context:&YZBufferContext];
        [_item removeObserver:self forKeyPath:@"presentationSize" context:&YZSizeContext];
        [_player removeObserver:self forKeyPath:@"rate" context:&YZRateContext];
        _observing = NO;
    }
    if (_layerObserving) {
        [_layer removeObserver:self forKeyPath:@"readyForDisplay" context:&YZDisplayContext];
        _layerObserving = NO;
    }
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    if (_timeToken) {
        [_player removeTimeObserver:_timeToken];
        [_timeToken release];
        _timeToken = nil;
    }
    [_player pause];
    [_layer removeFromSuperlayer];
    _layer.player = nil;
    [_item release];
    _item = nil;
    [_player release];
    _player = nil;

    if (releasedStream) {
        dispatch_async(
            dispatch_get_global_queue(
                DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            [[YZStreamProxy shared]
                releaseStream:releasedStream
                generation:releasedGeneration];
        });
    }
}

@end
