#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import "YZTheme.h"

@interface YZTheme (ChromeControls)
+ (void)stampLabel:(UILabel *)label;
+ (void)lightView:(UIView *)view color:(UIColor *)color radius:(CGFloat)radius;
+ (void)unlightView:(UIView *)view;
+ (void)styleKey:(UIButton *)button color:(UIColor *)color radius:(CGFloat)radius modernRadius:(CGFloat)modernRadius;
+ (void)styleGlyphKey:(UIButton *)button icon:(YZIcon)icon size:(CGFloat)size modernRadius:(CGFloat)modernRadius;
@end

/* a view whose layer is a gradient, which follows its bounds and carries its own corners, outline and shadow */
@interface YZGradientView : UIView
- (void)setTop:(UIColor *)top bottom:(UIColor *)bottom;
@end

/* a bar of the app. the classic design lays a system toolbar under whatever stands on it, so the gradient, the gloss and
   the edge lines are the ones of the system. the modern design is the flat toolbar color */
@interface YZSystemBarView : YZGradientView {
    UIView *_hairline;
    BOOL _hairlineAtTop;
}
/* the flat design ends a bar in a hairline: on its lower edge, or on its upper edge for the bar at the bottom */
@property(nonatomic, assign) BOOL hairlineAtTop;
/* takes the colors of the theme and the accent again */
- (void)applyTheme;
@end

/* the field that is set into a bar. the classic design draws a pill of brushed metal, rounded all the way: pale on the light theme,
   charcoal on the dark ones, a hard edged gloss over its upper half, a dark outline and a light
   line along the foot, all as layers so no picture is stretched. the modern design is the flat fill of the theme */
@interface YZWellView : UIView {
}
/* the fill and the border follow the design in use */
- (void)applyTheme;
@end

/* a plate for cards, sheets and popups: the classic design lays a toolbar of the system tinted for the theme under the content (pale
   glass on the light themes, charcoal on the dark ones), with a lit outline and a gloss over its upper half that ends in a hard
   edge. in the modern design it is the flat card color */
@interface YZPlateView : YZGradientView {
    BOOL _surface;
    BOOL _sheetCorners;
}
/* the modern design fills a plate with the card color and the corners of a card; these ask for the surface color and the larger corners of a sheet
   (a dialog is one). the classic plate is the same either way */
@property(nonatomic, assign) BOOL surfaceInModern;
@property(nonatomic, assign) BOOL sheetCornersInModern;
- (void)applyTheme;
@end
