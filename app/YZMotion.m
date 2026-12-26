#import "YZMotion.h"
#import <QuartzCore/QuartzCore.h>

void YZMotionAnimateView(
    UIView *view,
    CGAffineTransform transform,
    CGFloat alpha,
    yozora_motion_curve curve,
    NSTimeInterval delay,
    void (^completion)(BOOL finished)
) {
    (void)curve;

    void (^apply)(void) = ^{
        [CATransaction begin];
        [CATransaction setDisableActions:YES];

        view.transform = transform;
        view.alpha = alpha;

        [CATransaction commit];

        if (completion)
            completion(YES);
    };

    if (delay > 0 && view.window) {
        dispatch_after(
            dispatch_time(
                DISPATCH_TIME_NOW,
                (int64_t)(delay * NSEC_PER_SEC)),
            dispatch_get_main_queue(),
            apply);
    } else {
        apply();
    }
}

void YZMotionAnimateEnter(
    UIView *view,
    CGAffineTransform from,
    CGFloat fromAlpha,
    yozora_motion_curve curve,
    NSTimeInterval delay
) {
    (void)view;
    (void)from;
    (void)fromAlpha;
    (void)curve;
    (void)delay;
}

UIView *YZMotionBeginReveal(UIView *host) {
    (void)host;
    return nil;
}

void YZMotionFinishReveal(UIView *cover, CGPoint origin) {
    (void)origin;
    [cover removeFromSuperview];
}

void YZMotionAttachBounce(UIControl *control, CGFloat depth) {
    (void)control;
    (void)depth;
}
