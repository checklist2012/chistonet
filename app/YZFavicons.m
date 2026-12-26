#import "YZFavicons.h"

NSString *const YZFaviconDidLoadNotification =
    @"YZFaviconDidLoad";

@implementation YZFavicons

+ (UIImage *)iconForURL:(NSString *)url {
    (void)url;
    return nil;
}

+ (NSString *)hostOfURL:(NSString *)url {
    return [[[NSURL URLWithString:url] host] lowercaseString];
}

+ (UIColor *)tileColorForIcon:(UIImage *)icon {
    (void)icon;
    return [UIColor colorWithWhite:0.12f alpha:1];
}

+ (YZIconShape)shapeOfIcon:(UIImage *)icon {
    (void)icon;
    return YZIconShapeGlyph;
}

@end
