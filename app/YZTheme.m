#import "YZTheme.h"
#import "YZCompat.h"
#import <CoreGraphics/CoreGraphics.h>
#import <QuartzCore/QuartzCore.h>
#import "YZSettings.h"
#import "YZMotion.h"
#import "YZChromeViews.h"
#include <dlfcn.h>

static UIColor *YZRGB(int r, int g, int b) {
    return [UIColor colorWithRed:r / 255.0f green:g / 255.0f blue:b / 255.0f alpha:1];
}

@interface YZSelectionView : UIView {
    UIView *_pill;
}
- (void)applyTheme;
@end

@implementation YZSelectionView
- (id)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self)
        return nil;
    self.backgroundColor = [UIColor clearColor];
    _pill = [[UIView alloc] initWithFrame:CGRectZero];
    [self addSubview:_pill];
    return self;
}
- (void)applyTheme { _pill.backgroundColor = [YZTheme stateColor]; }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect frame = CGRectInset(self.bounds, 8, 2);
    _pill.frame = frame;
    _pill.layer.cornerRadius = [YZTheme isFlat] ? 8 : MIN(frame.size.height / 2, (CGFloat)18);
}
- (void)dealloc {
    [_pill release];
    [super dealloc];
}
@end

@implementation YZTheme

// each color follows the chosen theme, the private session has a purple palette of its own over all of them.
// the private accent screen shows it in a normal session too, so the person sees what they pick
static BOOL YZPreviewsPrivate = NO;

static BOOL YZPaletteIsPrivate(void) {
    return [YZSettings incognito] || YZPreviewsPrivate;
}

static UIColor *YZPick(UIColor *light, UIColor *dark, UIColor *black, UIColor *incognito) {
    if (YZPaletteIsPrivate())
        return incognito;
    switch ([YZSettings theme]) {
    case YZThemeDark: return dark;
    case YZThemeBlack: return black;
    default: return light;
    }
}

// the tonal Material You palette of exteria: a surface for pages and lists, a container for bars, a higher
// one for fields, one purple accent. black keeps pure black grounds, the private session is the deep purple
// of Firefox private mode. an accent turns hue, saturation and (for grounds only) brightness, greys of black
// stay grey
static UIColor *YZTint(UIColor *color, BOOL dim) {
    yozora_accent accent;
    BOOL isPrivate = YZPaletteIsPrivate();
    if (isPrivate ? ![YZSettings customPrivateAccent:&accent] : ![YZSettings customAccent:&accent])
        return color;
    CGFloat c[4] = { 0, 0, 0, 1 };
    if (![color getRed:&c[0] green:&c[1] blue:&c[2] alpha:&c[3]])
        return color;
    float r = (float)c[0], g = (float)c[1], b = (float)c[2];
    // the private palette is measured from its own purple, 269 degrees, and not from the 286 of the normal one
    yozora_accent_turn_about(&accent, isPrivate ? YOZORA_PRIVATE_PALETTE_HUE : YOZORA_ACCENT_PALETTE_HUE, dim ? 1 : 0, &r, &g, &b);
    return [UIColor colorWithRed:r green:g blue:b alpha:c[3]];
}

+ (BOOL)isClassic {
    return NO;
}
+ (BOOL)isFlat {
    return YES;
}
+ (BOOL)isFloatingBar {
    return NO;
}
+ (BOOL)barAtBottom { return NO; }
+ (BOOL)barAtTop { return NO; }
+ (BOOL)barKeepsStarInMenu { return YES; }

+ (UIColor *)fieldInkColor {
    return [self textColor];
}

+ (UIColor *)fieldAccentColor {
    // the classic field is pale on the light theme, where the accent of the bars reads, and charcoal on the dark ones, where the lighter accent does
    return [self accentColor];
}

+ (UIColor *)fieldHintColor {
    return [[self textColor] colorWithAlphaComponent:0.7f];
}

+ (UIImage *)glowImageWithColor:(UIColor *)accent {
    static UIImage *cached;
    static NSString *cachedKey;
    CGFloat c[4] = { 0, 0, 0, 1 };
    [accent getRed:&c[0] green:&c[1] blue:&c[2] alpha:&c[3]];
    NSString *key = [NSString stringWithFormat:@"%.3f:%.3f:%.3f", c[0], c[1], c[2]];
    if (cached && [cachedKey isEqualToString:key])
        return cached;
    const CGFloat side = 128;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(side, side), NO, 0);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGFloat colors[12] = { c[0], c[1], c[2], 0.55f, c[0], c[1], c[2], 0.22f, c[0], c[1], c[2], 0 };
    CGFloat at[3] = { 0, 0.55f, 1 };
    CGGradientRef gradient = CGGradientCreateWithColorComponents(space, colors, at, 3);
    CGContextDrawRadialGradient(context, gradient, CGPointMake(side / 2, side / 2), 0, CGPointMake(side / 2, side / 2), side / 2, 0);
    CGGradientRelease(gradient);
    CGColorSpaceRelease(space);
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    [cached release];
    [cachedKey release];
    cached = [image retain];
    cachedKey = [key retain];
    return cached;
}

static UIColor *YZGrey(UIColor *light, UIColor *dark, UIColor *black, UIColor *incognito, BOOL dim);

+ (UIColor *)screenColor {
    return [UIColor blackColor];
}

+ (UIColor *)linenColor {
    return [UIColor blackColor];
}

+ (CGFloat)barOverlap:(UINavigationBar *)bar {
    return !bar ? 0 : CGRectGetMaxY(bar.frame);
}

// the classic design keeps the greys of the old system for its grounds, lists and fields, and the accent only on bars and
// keys. the private session keeps its purple
static UIColor *YZGrey(UIColor *light, UIColor *dark, UIColor *black, UIColor *incognito, BOOL dim) {
    if (YZPaletteIsPrivate())
        return YZTint(incognito, dim);
    switch ([YZSettings theme]) {
    case YZThemeDark: return dark;
    case YZThemeBlack: return black;
    default: return light;
    }
}

// the bar is the gradient of the accent, the flat colors that meet it (the window behind the bars, the strip under the status
// bar) are its middle
+ (UIColor *)toolbarColor {
    return [UIColor blackColor];
}
+ (UIColor *)fieldColor {
    return YZGrey(YZRGB(0xe7, 0xe7, 0xed), YZRGB(0x2f, 0x2e, 0x36), YZRGB(0x1c, 0x1c, 0x20), YZRGB(0x3d, 0x1d, 0x66), YES);
}
// the address pill: the floating bar draws it white (lighter than the cards) over the page ground, the other bars use the color of the fields.
// the switches and the fields of dialogs keep the field color, white would vanish on the light ground
+ (UIColor *)addressFieldColor {
    return [self fieldColor];
}
+ (UIColor *)textColor {
    return [UIColor whiteColor];
}
+ (UIColor *)subtleTextColor {
    return YZGrey(YZRGB(0x80, 0x80, 0x8a), YZRGB(0x9d, 0x9d, 0xa8), YZRGB(152, 152, 157), YZRGB(0xc9, 0xb4, 0xea), NO);
}
+ (UIColor *)barInkColor { return [self textColor]; }
+ (UIColor *)barSubtleInkColor { return [self subtleTextColor]; }
// the light theme shows the chosen color as it is, the dark ones turn their lighter accent to its hue and
// saturation to keep contrast
+ (UIColor *)accentColor {
    return [UIColor whiteColor];
}
+ (UIColor *)separatorColor {
    return YZGrey(YZRGB(0xc9, 0xc9, 0xd0), YZRGB(0x3a, 0x39, 0x42), YZRGB(0x2c, 0x2c, 0x30), YZRGB(0x4a, 0x28, 0x73), YES);
}
+ (UIColor *)backdropColor {
    return [UIColor blackColor];
}
+ (UIColor *)surfaceColor {
    return [UIColor blackColor];
}
+ (UIColor *)cardColor {
    return [UIColor blackColor];
}
+ (UIColor *)errorColor { return YZRGB(0xc5, 0x2d, 0x4f); }
// the pill behind a pressed or selected control: the accent over the surface at a fifth
+ (UIColor *)stateColor { return [[self accentColor] colorWithAlphaComponent:0.2f]; }
+ (UIColor *)errorContainerColor { return YZPick(YZRGB(0xf9, 0xde, 0xdc), YZRGB(0x8c, 0x1d, 0x18), YZRGB(0x8c, 0x1d, 0x18), YZRGB(0x8c, 0x1d, 0x4a)); }
+ (UIColor *)onErrorContainerColor { return YZPick(YZRGB(0x41, 0x0e, 0x0b), YZRGB(0xf9, 0xde, 0xdc), YZRGB(0xf9, 0xde, 0xdc), YZRGB(0xff, 0xe0, 0xec)); }
// the strip under the status bar is black, deepest purple in private. from iOS 7 it is the toolbar color as
// in Chrome and Safari and the status text follows the theme, older systems draw their own black status bar
// which the strip continues
static BOOL YZModernStatusBar(void) {
    return [[[UIDevice currentDevice] systemVersion] floatValue] >= 7.0f;
}
+ (UIColor *)statusStripColor {
    // the classic bar starts at the top of the screen and its toolbar draws under the status bar, so the strip adds nothing
    if ([self isClassic])
        return [UIColor clearColor];
    if (YZModernStatusBar())
        return [self toolbarColor];
    return YZPaletteIsPrivate() ? YZRGB(0x10, 0x04, 0x20) : [UIColor blackColor];
}
+ (UIColor *)scrimColor { return [UIColor colorWithWhite:0 alpha:0.4f]; }

+ (CGFloat)cardRadius { return 12; }
+ (CGFloat)tileRadius { return 10; }
+ (CGFloat)sheetRadius { return 14; }

+ (CGFloat)textScale {
    CGFloat zoom = (CGFloat)[YZSettings textZoom] / 100;
    return MIN((CGFloat)1.3, MAX((CGFloat)0.85, 1 + (zoom - 1) * (CGFloat)0.65));
}

// half points keep the text sharp on a screen of two or three pixels to the point and make the steps of the setting show
+ (UIFont *)systemFontOfSize:(CGFloat)size { return [UIFont systemFontOfSize:round(size * [self textScale] * 2) / 2]; }
+ (UIFont *)boldSystemFontOfSize:(CGFloat)size { return [UIFont boldSystemFontOfSize:round(size * [self textScale] * 2) / 2]; }

+ (BOOL)isDark {
    return YES;
}
+ (void)setPrivatePalettePreview:(BOOL)on { YZPreviewsPrivate = on; }
+ (BOOL)isIncognito { return [YZSettings incognito]; }

static UIImage *YZSolidImage(UIColor *color) {
    static NSCache *cache;

    if (!cache) {
        cache = [[NSCache alloc] init];
        [cache setCountLimit:16];
    }

    UIImage *cached = [cache objectForKey:color];

    if (cached)
        return cached;

    UIGraphicsBeginImageContextWithOptions(
        CGSizeMake(1, 1), YES, 0
    );

    [color setFill];
    UIRectFill(CGRectMake(0, 0, 1, 1));

    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();

    UIGraphicsEndImageContext();

    image = [image stretchableImageWithLeftCapWidth:0
                                    topCapHeight:0];

    if (image)
        [cache setObject:image forKey:color];

    return image;
}

// a flat bar of the screen color with no line below, the system gradient and glossy buttons do not follow the
// theme
+ (void)styleNavigationBar:(UINavigationBar *)bar {
    [bar setBackgroundImage:YZSolidImage([self surfaceColor]) forBarMetrics:UIBarMetricsDefault];
    // an empty image takes the hairline away, the iOS 6 headers do not declare the property
    if ([bar respondsToSelector:NSSelectorFromString(@"setShadowImage:")])
        [bar setValue:[[[UIImage alloc] init] autorelease] forKey:@"shadowImage"];
    if ([bar respondsToSelector:@selector(setTitleTextAttributes:)])
        bar.titleTextAttributes = [NSDictionary dictionaryWithObject:[self textColor] forKey:YZTextColorAttribute];
    // ios 15 draws the scroll edge appearance (transparent, no shadow) whenever content sits at the top or is
    // short and ignores the background image, so every appearance is set to the opaque one
    Class appearanceClass = NSClassFromString(@"UINavigationBarAppearance");
    if (appearanceClass) {
        id appearance = [[[appearanceClass alloc] init] autorelease];
        [appearance performSelector:NSSelectorFromString(@"configureWithOpaqueBackground")];
        [appearance setValue:[self surfaceColor] forKey:@"backgroundColor"];
        [appearance setValue:[UIColor clearColor] forKey:@"shadowColor"];
        [appearance setValue:[NSDictionary dictionaryWithObject:[self textColor] forKey:YZTextColorAttribute] forKey:@"titleTextAttributes"];
        for (NSString *key in [NSArray arrayWithObjects:@"standardAppearance", @"scrollEdgeAppearance", @"compactAppearance", @"compactScrollEdgeAppearance", nil]) {
            NSString *setter = [NSString stringWithFormat:@"set%@%@:", [[key substringToIndex:1] uppercaseString], [key substringFromIndex:1]];
            if ([bar respondsToSelector:NSSelectorFromString(setter)])
                [bar setValue:appearance forKey:key];
        }
    }
}

+ (void)styleTransparentNavigationBar:(UINavigationBar *)bar {
    // the classic bar is opaque, lit and glossy, there is no content to show through it
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(1, 1), NO, 0);
    UIImage *clear = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    [bar setBackgroundImage:[clear stretchableImageWithLeftCapWidth:0 topCapHeight:0] forBarMetrics:UIBarMetricsDefault];
    if ([bar respondsToSelector:NSSelectorFromString(@"setShadowImage:")])
        [bar setValue:[[[UIImage alloc] init] autorelease] forKey:@"shadowImage"];
    if ([bar respondsToSelector:@selector(setTitleTextAttributes:)])
        bar.titleTextAttributes = [NSDictionary dictionaryWithObject:[self textColor] forKey:YZTextColorAttribute];
    // ios 5 and 6 let the content run under a translucent bar only
    bar.translucent = YES;
    Class appearanceClass = NSClassFromString(@"UINavigationBarAppearance");
    if (appearanceClass) {
        id appearance = [[[appearanceClass alloc] init] autorelease];
        [appearance performSelector:NSSelectorFromString(@"configureWithTransparentBackground")];
        [appearance setValue:[UIColor clearColor] forKey:@"shadowColor"];
        [appearance setValue:[NSDictionary dictionaryWithObject:[self textColor] forKey:YZTextColorAttribute] forKey:@"titleTextAttributes"];
        for (NSString *key in [NSArray arrayWithObjects:@"standardAppearance", @"scrollEdgeAppearance", @"compactAppearance", @"compactScrollEdgeAppearance", nil]) {
            NSString *setter = [NSString stringWithFormat:@"set%@%@:", [[key substringToIndex:1] uppercaseString], [key substringFromIndex:1]];
            if ([bar respondsToSelector:NSSelectorFromString(setter)])
                [bar setValue:appearance forKey:key];
        }
    }
}

// the classic bar is the navigation bar of the system with the accent as its tint: ios 5 and 6 light the gradient from tintColor,
// ios 7 asks for barTintColor and an opaque bar

// the system blue selection is dark gray on a light theme, a pressed row takes a rounded pill of the theme a
// little inside the row
+ (void)styleSelectionOfCell:(UITableViewCell *)cell {
    if (![cell.selectedBackgroundView isKindOfClass:[YZSelectionView class]])
        cell.selectedBackgroundView = [[[YZSelectionView alloc] initWithFrame:CGRectZero] autorelease];
    [(YZSelectionView *)cell.selectedBackgroundView applyTheme];
}

+ (UIView *)titleHeaderWithText:(NSString *)text width:(CGFloat)width {
    UIView *header = [[[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 76)] autorelease];
    header.backgroundColor = [self surfaceColor];
    UILabel *label = [[[UILabel alloc] initWithFrame:CGRectMake(28, 12, width - 56, 48)] autorelease];
    label.text = text;
    label.font = [self boldSystemFontOfSize:32];
    label.textColor = [self textColor];
    label.backgroundColor = [UIColor clearColor];
    label.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    // a title that does not fit goes whole to a second line, it was cut at the edge or shrunk until it no
    // longer looked like a title
    label.numberOfLines = 0;
    label.lineBreakMode = YZLineBreakWordWrapping;
    CGSize fitted = [label sizeThatFits:CGSizeMake(MAX((CGFloat)40, width - 56), 400)];
    CGFloat height = MAX((CGFloat)48, ceil(fitted.height));
    label.frame = CGRectMake(28, 12, width - 56, height);
    header.frame = CGRectMake(0, 0, width, MAX((CGFloat)76, height + 28));
    [header addSubview:label];
    return header;
}

+ (UIBarButtonItem *)barButtonItemWithTitle:(NSString *)title bold:(BOOL)bold target:(id)target action:(SEL)action {
    UIBarButtonItem *item = [[[UIBarButtonItem alloc]
        initWithTitle:title
                style:bold ? UIBarButtonItemStyleDone :
                             UIBarButtonItemStylePlain
               target:target
               action:action] autorelease];
    return item;
}

+ (UIImageView *)disclosureView {
    UIImageView *view = [[[UIImageView alloc] initWithImage:[self icon:YZIconChevron size:20 color:[self subtleTextColor]]] autorelease];
    return view;
}
+ (UIStatusBarStyle)statusBarStyle { return YZStatusBarStyle(YZModernStatusBar() ? [self isDark] : YES); }

+ (BOOL)isPad {
    return [[UIDevice currentDevice] userInterfaceIdiom] == UIUserInterfaceIdiomPad;
}

// icons of Firefox for Android (MPL 2.0, app/icons/ui, made by tools/make_ui_icons.py), one 96 pixel mask per
// glyph, flat in the bundle
// CHISTO_SCREEN_SCALE_GLYPHS
static BOOL YZDrawFlatGlyph(YZIcon icon, CGFloat s, UIColor *color);

+ (UIImage *)icon:(YZIcon)icon size:(CGFloat)size color:(UIColor *)color {
    static NSCache *cache;
    if (!cache) {
        cache = [[NSCache alloc] init];
        [cache setCountLimit:128];
    }
    CGFloat red = 0, green = 0, blue = 0, alpha = 0;
    [color getRed:&red green:&green blue:&blue alpha:&alpha];
    NSString *key = [NSString stringWithFormat:@"%d-%.0f-%.2f-%.2f-%.2f-%.2f", (int)icon, size, red, green, blue, alpha];
    UIImage *cached = [cache objectForKey:key];
    if (cached)
        return cached;

    UIGraphicsBeginImageContextWithOptions(
        CGSizeMake(size, size), NO, 0);

    BOOL drawn = YZDrawFlatGlyph(icon, size / 24.0f, color);

    if (!drawn) {
        NSString *label = nil;

        switch (icon) {
            case YZIconChevron: label = @"›"; break;
            case YZIconReload: label = @"↻"; break;
            case YZIconStop: label = @"×"; break;
            case YZIconHistory: label = @"◷"; break;
            case YZIconTabs: label = @"▣"; break;
            case YZIconShield: label = @"◇"; break;
            case YZIconSettings: label = @"⚙"; break;
            case YZIconPlay: label = @"▶"; break;
            case YZIconPause: label = @"Ⅱ"; break;
            case YZIconDownload: label = @"↓"; break;
            case YZIconIncognito: label = @"P"; break;
            case YZIconCopy: label = @"▤"; break;
            case YZIconCheck: label = @"✓"; break;
            case YZIconDelete: label = @"−"; break;
            case YZIconLanguage: label = @"A"; break;
            case YZIconPalette: label = @"◐"; break;
            case YZIconTextSize: label = @"Aa"; break;
            case YZIconCookie: label = @"C"; break;
            case YZIconSweep: label = @"×"; break;
            case YZIconCode: label = @"<>"; break;
            case YZIconSpeed: label = @"»"; break;
            case YZIconAnimation: label = @"▷"; break;
            case YZIconFont: label = @"A"; break;
            case YZIconInfo: label = @"i"; break;
            case YZIconDesktop: label = @"▭"; break;
            case YZIconTabNew: label = @"+"; break;
            case YZIconImage: label = @"▧"; break;
            case YZIconLink: label = @"↗"; break;
            case YZIconSwap: label = @"↔"; break;
            case YZIconHardware: label = @"H"; break;
            case YZIconBugReport: label = @"!"; break;
            case YZIconTerminal: label = @">_"; break;
            case YZIconReceiptLong: label = @"≡"; break;
            case YZIconBolt: label = @"Z"; break;
            case YZIconMemory: label = @"M"; break;
            case YZIconBrush: label = @"◈"; break;
            default: label = @"·"; break;
        }

        UIFont *font = [UIFont systemFontOfSize:
            size * (label.length > 1 ? 0.53f : 0.82f)];

        CGSize measured = YZTextSize(label, font);

        YZDrawText(
            label,
            CGPointMake(
                (size - measured.width) / 2,
                (size - measured.height) / 2),
            font, color);
    }

    UIImage *result = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();

    if (result)
        [cache setObject:result forKey:key];

    return result;

}

// the thin outline glyphs of the bars of ios 7, drawn on the 24 point grid of the masks. a glyph that is not drawn here keeps the
// mask of the bundle
static UIBezierPath *YZStroke(CGFloat s, CGFloat x0, CGFloat y0, CGFloat x1, CGFloat y1) {
    UIBezierPath *path = [UIBezierPath bezierPath];
    [path moveToPoint:CGPointMake(x0 * s, y0 * s)];
    [path addLineToPoint:CGPointMake(x1 * s, y1 * s)];
    return path;
}

static BOOL YZDrawFlatGlyph(YZIcon icon, CGFloat s, UIColor *color) {
    // ChistoChromeGeometry
    if (icon == YZIconReload ||
        icon == YZIconTabs) {

        CGContextRef context = UIGraphicsGetCurrentContext();

        CGContextSaveGState(context);
        CGContextScaleCTM(context, s, s);
        CGContextSetStrokeColorWithColor(context, color.CGColor);
        CGContextSetLineWidth(context, 1.65f);
        CGContextSetLineCap(context, kCGLineCapRound);
        CGContextSetLineJoin(context, kCGLineJoinRound);

        if (icon == YZIconReload) {
            CGContextAddArc(context, 12, 12, 7,
                -0.10f, 5.45f, 0);
            CGContextStrokePath(context);

            CGContextMoveToPoint(context, 15.5f, 2.5f);
            CGContextAddLineToPoint(context, 17.0f, 6.8f);
            CGContextAddLineToPoint(context, 12.5f, 6.8f);
            CGContextStrokePath(context);
        } else {
            // Two overlapping sheets, rather than a filled Android glyph.
            CGContextMoveToPoint(context, 8, 5);
            CGContextAddLineToPoint(context, 19, 5);
            CGContextAddLineToPoint(context, 19, 16);
            CGContextStrokePath(context);

            UIBezierPath *front =
                [UIBezierPath bezierPathWithRoundedRect:
                    CGRectMake(5, 8, 11, 11)
                    cornerRadius:1.6f];

            front.lineWidth = 1.65f;
            [color setStroke];
            [front stroke];
        }

        CGContextRestoreGState(context);
        return YES;
    }


    NSMutableArray *strokes = [NSMutableArray array];
    NSMutableArray *fills = [NSMutableArray array];
    CGFloat width = 1.5f * s;
    switch (icon) {
    case YZIconBack:
    case YZIconForward: {
        UIBezierPath *path = [UIBezierPath bezierPath];
        CGFloat x = icon == YZIconBack ? 15 : 9, tip = icon == YZIconBack ? 8 : 16;
        [path moveToPoint:CGPointMake(x * s, 4.5f * s)];
        [path addLineToPoint:CGPointMake(tip * s, 12 * s)];
        [path addLineToPoint:CGPointMake(x * s, 19.5f * s)];
        [strokes addObject:path];
        width = 2 * s;
        break;
    }
    case YZIconArrowUp:
    case YZIconArrowDown: {
        UIBezierPath *path = [UIBezierPath bezierPath];
        CGFloat from = icon == YZIconArrowUp ? 15 : 9, tip = icon == YZIconArrowUp ? 8.5f : 15.5f;
        [path moveToPoint:CGPointMake(5 * s, from * s)];
        [path addLineToPoint:CGPointMake(12 * s, tip * s)];
        [path addLineToPoint:CGPointMake(19 * s, from * s)];
        [strokes addObject:path];
        width = 2 * s;
        break;
    }
    case YZIconShare: {
        UIBezierPath *tray = [UIBezierPath bezierPath];
        [tray moveToPoint:CGPointMake(8.5f * s, 9.5f * s)];
        [tray addLineToPoint:CGPointMake(6 * s, 9.5f * s)];
        [tray addLineToPoint:CGPointMake(6 * s, 20 * s)];
        [tray addLineToPoint:CGPointMake(18 * s, 20 * s)];
        [tray addLineToPoint:CGPointMake(18 * s, 9.5f * s)];
        [tray addLineToPoint:CGPointMake(15.5f * s, 9.5f * s)];
        UIBezierPath *arrow = [UIBezierPath bezierPath];
        [arrow moveToPoint:CGPointMake(8.5f * s, 6.5f * s)];
        [arrow addLineToPoint:CGPointMake(12 * s, 3 * s)];
        [arrow addLineToPoint:CGPointMake(15.5f * s, 6.5f * s)];
        [strokes addObject:tray];
        [strokes addObject:arrow];
        [strokes addObject:YZStroke(s, 12, 3, 12, 14.5f)];
        break;
    }
    case YZIconMenu:
        for (int i = 0; i < 3; ++i)
            [fills addObject:[UIBezierPath bezierPathWithOvalInRect:CGRectMake((6 + 6 * i - 1.4f) * s, (12 - 1.4f) * s, 2.8f * s, 2.8f * s)]];
        break;
    case YZIconClose:
        [strokes addObject:YZStroke(s, 6.5f, 6.5f, 17.5f, 17.5f)];
        [strokes addObject:YZStroke(s, 17.5f, 6.5f, 6.5f, 17.5f)];
        width = 1.7f * s;
        break;
    case YZIconPlus:
        [strokes addObject:YZStroke(s, 12, 5, 12, 19)];
        [strokes addObject:YZStroke(s, 5, 12, 19, 12)];
        width = 1.7f * s;
        break;
    case YZIconSearch: {
        [strokes addObject:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(4.5f * s, 4.5f * s, 11 * s, 11 * s)]];
        [strokes addObject:YZStroke(s, 13.5f, 13.5f, 19.5f, 19.5f)];
        break;
    }
    case YZIconLock: {
        UIBezierPath *shackle = [UIBezierPath bezierPath];
        [shackle moveToPoint:CGPointMake(8.5f * s, 10.5f * s)];
        [shackle addLineToPoint:CGPointMake(8.5f * s, 8 * s)];
        [shackle addArcWithCenter:CGPointMake(12 * s, 8 * s) radius:3.5f * s startAngle:(CGFloat)M_PI endAngle:0 clockwise:YES];
        [shackle addLineToPoint:CGPointMake(15.5f * s, 10.5f * s)];
        [strokes addObject:shackle];
        [fills addObject:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(6 * s, 10.5f * s, 12 * s, 9.5f * s) cornerRadius:2 * s]];
        break;
    }
    case YZIconStar:
    case YZIconStarFilled: {
        UIBezierPath *star = [UIBezierPath bezierPath];
        for (int i = 0; i < 10; ++i) {
            CGFloat angle = (CGFloat)M_PI * (-0.5f + i / 5.0f), radius = (i % 2 ? 4.8f : 9.5f) * s;
            CGPoint point = CGPointMake(12 * s + radius * cos(angle), 12.8f * s + radius * sin(angle));
            if (i == 0)
                [star moveToPoint:point];
            else
                [star addLineToPoint:point];
        }
        [star closePath];
        if (icon == YZIconStarFilled)
            [fills addObject:star];
        [strokes addObject:star];
        break;
    }
    case YZIconBookmarks: {
        UIBezierPath *book = [UIBezierPath bezierPath];
        [book moveToPoint:CGPointMake(12 * s, 6.5f * s)];
        [book addCurveToPoint:CGPointMake(3 * s, 5 * s) controlPoint1:CGPointMake(9.5f * s, 4.8f * s) controlPoint2:CGPointMake(6 * s, 4.6f * s)];
        [book addLineToPoint:CGPointMake(3 * s, 18 * s)];
        [book addCurveToPoint:CGPointMake(12 * s, 19.5f * s) controlPoint1:CGPointMake(6.5f * s, 17.6f * s) controlPoint2:CGPointMake(9.8f * s, 17.9f * s)];
        [book addCurveToPoint:CGPointMake(21 * s, 18 * s) controlPoint1:CGPointMake(14.2f * s, 17.9f * s) controlPoint2:CGPointMake(17.5f * s, 17.6f * s)];
        [book addLineToPoint:CGPointMake(21 * s, 5 * s)];
        [book addCurveToPoint:CGPointMake(12 * s, 6.5f * s) controlPoint1:CGPointMake(18 * s, 4.6f * s) controlPoint2:CGPointMake(14.5f * s, 4.8f * s)];
        [strokes addObject:book];
        [strokes addObject:YZStroke(s, 12, 6.5f, 12, 19.5f)];
        break;
    }
    default:
        return NO;
    }
    [color setStroke];
    [color setFill];
    for (UIBezierPath *path in fills)
        [path fill];
    for (UIBezierPath *path in strokes) {
        path.lineWidth = width;
        path.lineCapStyle = kCGLineCapRound;
        path.lineJoinStyle = kCGLineJoinRound;
        [path stroke];
    }
    return YES;
}

// a glyph of the bars: the thin outline of ios 7 in the flat design where one is drawn, the mask of the bundle elsewhere
+ (UIImage *)chromeIcon:(YZIcon)icon size:(CGFloat)size color:(UIColor *)color {
    static NSCache *cache;
    if (!cache) {
        cache = [[NSCache alloc] init];
        [cache setCountLimit:128];
    }
    CGFloat red = 0, green = 0, blue = 0, alpha = 0;
    [color getRed:&red green:&green blue:&blue alpha:&alpha];
    NSString *key = [NSString stringWithFormat:@"%d-%.0f-%.2f-%.2f-%.2f-%.2f", (int)icon, size, red, green, blue, alpha];
    UIImage *cached = [cache objectForKey:key];
    if (cached)
        return cached;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(size, size), NO, 0);
    BOOL drawn = YZDrawFlatGlyph(icon, size / 24, color);
    UIImage *image = drawn ? UIGraphicsGetImageFromCurrentImageContext() : nil;
    UIGraphicsEndImageContext();
    if (!drawn)
        return [self icon:icon size:size color:color];
    [cache setObject:image forKey:key];
    return image;
}

+ (UIImage *)barIcon:(YZIcon)icon size:(CGFloat)size disabled:(BOOL)disabled {
    UIColor *color = disabled
        ? [[self subtleTextColor] colorWithAlphaComponent:0.45f]
        : [self accentColor];

    return [self chromeIcon:icon size:size color:color];
}

+ (UIImage *)barTabsIconWithCount:(NSUInteger)count size:(CGFloat)size {
    return [self tabsIconWithCount:count
                            size:size
                           color:[self accentColor]];
}

+ (UIColor *)barHighlightProgressColor {
    return [self accentColor];
}

+ (UIColor *)pressedColor {
    return YZGrey(YZRGB(0xdb, 0xdb, 0xe3), YZRGB(0x3a, 0x39, 0x42), YZRGB(0x2c, 0x2c, 0x30), YZRGB(0x4a, 0x28, 0x73), YES);
}

+ (UIColor *)barHighlightColor {
    return [self accentColor];
}

// the tab counter is a rounded square with the number inside. the tab tray glyph has a bar under the frame and reads as a monitor
+ (UIImage *)tabsIconWithCount:(NSUInteger)count size:(CGFloat)size color:(UIColor *)color {
    NSString *text = count > 99 ? @"99+" : [NSString stringWithFormat:@"%lu", (unsigned long)count];
    UIFont *font = [UIFont boldSystemFontOfSize:size * (count > 99 ? 0.24f : count > 9 ? 0.30f : 0.38f)];
    CGFloat line = size * 2 / 24, edge = size * 4 / 24;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(size, size), NO, 0);
    CGRect frame = CGRectInset(CGRectMake(0, 0, size, size), edge, edge);
    UIBezierPath *outline = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(frame, line / 2, line / 2) cornerRadius:size * 3 / 24];
    outline.lineWidth = line;
    [color setStroke];
    [outline stroke];
    CGSize textSize = YZTextSize(text, font);
    YZDrawText(text, CGPointMake((size - textSize.width) / 2, (size - textSize.height) / 2 + size * 0.01f), font, color);
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}


+ (UIImage *)mascotImage:(NSString *)place {
    (void)place;
    return nil;
}

+ (NSString *)mascotFilePrefix:(YZMascot)mascot {
    switch (mascot) {
    case YZMascotFox: return @"fox";
    case YZMascotSenko: return @"senko";
    default: return @"yozora";
    }
}

+ (UIImage *)mascotImage:(NSString *)place mascot:(YZMascot)mascot {
    (void)place;
    (void)mascot;
    return nil;
}

+ (UIImage *)wordmarkWithHeight:(CGFloat)height color:(UIColor *)color {

    UIFont *font = [UIFont boldSystemFontOfSize:height * 0.8f];
    NSString *name = @"chistonet";
    #if __IPHONE_OS_VERSION_MAX_ALLOWED >= 70000
    NSDictionary *attributes = @{
        NSFontAttributeName: font,
        NSForegroundColorAttributeName: color
    };
    CGSize measured = [name sizeWithAttributes:attributes];
#else
    CGSize measured = [name sizeWithFont:font];
#endif
    CGSize size = CGSizeMake(ceilf(measured.width + 4), height);
    UIGraphicsBeginImageContextWithOptions(size, NO, 0);
    [color setFill];
    #if __IPHONE_OS_VERSION_MAX_ALLOWED >= 70000
    [name drawAtPoint:CGPointMake(2, (height - measured.height) / 2)
       withAttributes:attributes];
#else
    [name drawAtPoint:CGPointMake(2, (height - measured.height) / 2)
             withFont:font];
#endif
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;

}

+ (UIColor *)tileColorForHost:(NSString *)host {
    static const int palette[][3] = {
        {255, 154, 162}, {255, 183, 120}, {255, 218, 120}, {170, 215, 130},
        {120, 205, 190}, {130, 190, 240}, {170, 160, 235}, {220, 160, 220}
    };
    unsigned hash = 5381;
    const char *bytes = [host UTF8String];
    for (; bytes && *bytes; ++bytes)
        hash = hash * 33 + (unsigned char)*bytes;
    const int *pick = palette[hash % (sizeof palette / sizeof palette[0])];
    return YZRGB(pick[0], pick[1], pick[2]);
}

// the reduced motion switch exists from ios 8, older systems have no such setting and keep the animations
+ (BOOL)animationsEnabled {
    return NO;
}

+ (void)animate:(void (^)(void))animations completion:(void (^)(BOOL finished))completion {
    if (![self animationsEnabled]) {
        animations();
        if (completion)
            completion(YES);
        return;
    }
    [UIView animateWithDuration:0.28 delay:0
                        options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                     animations:animations completion:completion];
}

+ (void)animateEntranceOfView:(UIView *)view offset:(CGPoint)offset delay:(NSTimeInterval)delay {
    if (!view)
        return;
    YZMotionAnimateEnter(view, CGAffineTransformConcat(view.transform, CGAffineTransformMakeTranslation(offset.x, offset.y)), 0,
                         YOZORA_MOTION_POPUP_ENTER, MIN((NSTimeInterval)0.12, MAX((NSTimeInterval)0, delay)));
}

// a pulse that grows back from 0.78 on the wobble curve, which passes the full size and swings back twice
+ (void)animateFeedbackOfView:(UIView *)view {
    if (!view)
        return;
    YZMotionAnimateEnter(view, CGAffineTransformConcat(view.transform, CGAffineTransformMakeScale(0.78f, 0.78f)), view.alpha, YOZORA_MOTION_WOBBLE, 0);
}

+ (void)stretchImage:(UIImage *)image caps:(CGFloat)caps onView:(UIView *)view {
    CGImageRef picture = image.CGImage;
    if (!picture || view.layer.contents == (id)picture)
        return;
    CGFloat side = image.size.width, height = image.size.height;
    if (side <= 2 * caps || height <= 2 * caps)
        return;
    view.layer.contents = (id)picture;
    view.layer.contentsScale = image.scale;
    // the stretched part is the middle, a rectangle of the picture in unit coordinates
    view.layer.contentsCenter = CGRectMake(caps / side, caps / height, (side - 2 * caps) / side, (height - 2 * caps) / height);
}

+ (void)setView:(UIView *)view shown:(BOOL)shown scale:(CGFloat)scale {
    CGAffineTransform away = CGAffineTransformMakeScale(scale, scale);
    if (shown) {
        if (!view.hidden && view.alpha == 1 && CGAffineTransformIsIdentity(view.transform))
            return;
        if (view.hidden) {
            view.alpha = 0;
            view.transform = away;
            view.hidden = NO;
        }
        // a view that grows into place wobbles into it, a plain fade takes the emphasized curve of a sheet
        YZMotionAnimateView(view, CGAffineTransformIdentity, 1, scale == 1 ? YOZORA_MOTION_POPUP_ENTER : YOZORA_MOTION_WOBBLE, 0, nil);
        return;
    }
    if (view.hidden)
        return;
    YZMotionAnimateView(view, away, 0, YOZORA_MOTION_DISMISS, 0, ^(BOOL finished) {
        (void)finished;
        // a view that was shown again while it faded stays
        if (view.alpha == 0) {
            view.hidden = YES;
            view.alpha = 1;
            view.transform = CGAffineTransformIdentity;
        }
    });
}
@end
