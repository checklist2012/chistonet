#import "YZTab.h"

// previews are small pictures in the caches directory, the system may empty it and the tray then shows a
// placeholder
static NSString *YZNewIdentifier(void) {
    CFUUIDRef uuid = CFUUIDCreate(kCFAllocatorDefault);
    NSString *text = (NSString *)CFUUIDCreateString(kCFAllocatorDefault, uuid);
    CFRelease(uuid);
    return [text autorelease];
}

@implementation YZTab
@synthesize url = _url;
@synthesize title = _title;
@synthesize isPrivate = _isPrivate;
@synthesize scrollY = _scrollY;

- (id)init {
    self = [super init];
    if (!self)
        return nil;
    _identifier = [YZNewIdentifier() copy];
    return self;
}

- (NSString *)identifier { return _identifier; }

- (void)setIdentifier:(NSString *)identifier {
    if (![identifier length] || [identifier isEqualToString:_identifier])
        return;
    [_identifier release];
    _identifier = [identifier copy];
}

- (BOOL)isBlank {
    return ![_url length];
}

- (UIImage *)thumbnail {
    return nil;
}

- (void)setThumbnail:(UIImage *)thumbnail {
    (void)thumbnail;
}

- (void)dropThumbnailFromMemory {}
- (void)noteStoredThumbnail {}
- (void)removeStoredThumbnail {}

+ (void)removeStoredThumbnailsExcept:(NSArray *)identifiers {
    (void)identifiers;
}

- (void)keepSuspendedCore:(yozora_core *)core {
    [self discardSuspendedCore];
    _suspendedCore = core;
}

- (yozora_core *)takeSuspendedCore {
    yozora_core *core = _suspendedCore;
    _suspendedCore = NULL;
    return core;
}

- (void)discardSuspendedCore {
    yozora_core *core = [self takeSuspendedCore];
    yozora_core_destroy_async(core);
}

- (void)dealloc {
    [self discardSuspendedCore];
    [_identifier release];
    [_url release];
    [_title release];
    [super dealloc];
}
@end
