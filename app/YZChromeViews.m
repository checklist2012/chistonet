#import <QuartzCore/QuartzCore.h>
#import "YZChromeViews.h"
#import "YZTheme.h"

@implementation YZTheme (ChromeControls)

+ (void)stampLabel:(UILabel *)label {
    label.shadowColor = nil;
    label.shadowOffset = CGSizeZero;
}

+ (void)lightView:(UIView *)view color:(UIColor *)color radius:(CGFloat)radius {
    view.backgroundColor = color;
    view.layer.cornerRadius = MIN(radius, (CGFloat)10);
}

+ (void)unlightView:(UIView *)view {
    [[view viewWithTag:90417] removeFromSuperview];
}

+ (void)styleKey:(UIButton *)button color:(UIColor *)color radius:(CGFloat)radius modernRadius:(CGFloat)modernRadius {
    (void)radius;
    [self unlightView:button];

    button.showsTouchWhenHighlighted = NO;
    [button setBackgroundImage:nil forState:UIControlStateNormal];
    [button setBackgroundImage:nil forState:UIControlStateHighlighted];

    button.backgroundColor = color;
    button.layer.cornerRadius = MIN(modernRadius, (CGFloat)10);
    button.titleLabel.shadowColor = nil;

    CGFloat white = 0, alpha = 0;
    if ([color getWhite:&white alpha:&alpha] && alpha > 0.5f) {
        UIColor *ink = white > 0.65f
            ? [UIColor blackColor]
            : [UIColor whiteColor];

        [button setTitleColor:ink forState:UIControlStateNormal];
    }
}

+ (void)styleGlyphKey:(UIButton *)button icon:(YZIcon)icon size:(CGFloat)size modernRadius:(CGFloat)modernRadius {
    [self styleKey:button
             color:[UIColor colorWithWhite:0.12f alpha:1]
            radius:0
      modernRadius:modernRadius];

    [button setImage:[YZTheme icon:icon size:size color:[UIColor whiteColor]]
            forState:UIControlStateNormal];
}

@end

@implementation YZGradientView

- (void)setTop:(UIColor *)top bottom:(UIColor *)bottom {
    (void)bottom;
    self.backgroundColor = top;
}

@end

@implementation YZSystemBarView

@synthesize hairlineAtTop = _hairlineAtTop;

- (id)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self)
        return nil;

    _hairline = [[UIView alloc] initWithFrame:CGRectZero];
    _hairline.userInteractionEnabled = NO;
    [self addSubview:_hairline];

    [self applyTheme];
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];

    CGFloat line = 1.0f / [[UIScreen mainScreen] scale];

    _hairline.frame = CGRectMake(
        0,
        _hairlineAtTop ? 0 : self.bounds.size.height - line,
        self.bounds.size.width,
        line);
}

- (void)applyTheme {
    self.backgroundColor = [YZTheme toolbarColor];
    _hairline.backgroundColor = [YZTheme separatorColor];
    [self setNeedsLayout];
}

- (void)dealloc {
    [_hairline release];
    [super dealloc];
}

@end

@implementation YZWellView

- (id)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self)
        [self applyTheme];
    return self;
}

- (void)applyTheme {
    self.backgroundColor = [YZTheme addressFieldColor];
}

@end

@implementation YZPlateView

@synthesize surfaceInModern = _surface;
@synthesize sheetCornersInModern = _sheetCorners;

- (id)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self)
        [self applyTheme];
    return self;
}

- (void)applyTheme {
    self.backgroundColor = _surface
        ? [YZTheme surfaceColor]
        : [YZTheme cardColor];

    self.layer.cornerRadius = _sheetCorners
        ? [YZTheme sheetRadius]
        : [YZTheme cardRadius];

    self.layer.borderWidth = 0;
}

@end
