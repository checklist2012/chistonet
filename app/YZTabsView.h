#import <UIKit/UIKit.h>

@protocol YZTabsViewDelegate;

@interface YZTabsView : UIView <UITableViewDataSource, UITableViewDelegate> {
    id<YZTabsViewDelegate> _delegate;
    UITableView *_table;
    UISegmentedControl *_modes;
    UIButton *_newTab;
    UIButton *_done;
    NSArray *_tabs;
    NSUInteger _selected;
    UIEdgeInsets _edgeInsets;
    BOOL _incognito;
}

@property(nonatomic, assign) id<YZTabsViewDelegate> delegate;
@property(nonatomic, assign) UIEdgeInsets edgeInsets;
@property(nonatomic, assign) BOOL incognito;

- (CGPoint)modeSwitchCenterInView:(UIView *)view;
- (void)showTabs:(NSArray *)tabs selected:(NSUInteger)selected;
- (void)present;
- (BOOL)presentNewTab:(NSArray *)tabs selected:(NSUInteger)selected;
- (void)applyTheme;
- (void)refreshThumbnails;

@end

@protocol YZTabsViewDelegate <NSObject>
- (void)tabsView:(YZTabsView *)view didSelectIndex:(NSUInteger)index;
- (void)tabsView:(YZTabsView *)view didCloseIndex:(NSUInteger)index;
- (void)tabsViewDidRequestNewTab:(YZTabsView *)view;
- (void)tabsViewDidFinish:(YZTabsView *)view;
@optional
/* where the page of the browser stands, in the coordinates of the tray: the flat stack lands an opened page there. CGRectNull for none */
- (CGRect)tabsViewPageFrame:(YZTabsView *)view;
/* the switch was moved: the tray shows the private tabs or the normal ones, the delegate swaps the tab list and calls showTabs again */
- (void)tabsView:(YZTabsView *)view didChooseIncognito:(BOOL)incognito;
@end
