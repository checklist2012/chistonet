#import "YZTabsView.h"
#import "YZTab.h"
#import "YZStrings.h"
#import "YZCompat.h"
#import "YZTheme.h"

@implementation YZTabsView

@synthesize delegate = _delegate;
@synthesize edgeInsets = _edgeInsets;
@synthesize incognito = _incognito;

- (id)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self)
        return nil;

    self.backgroundColor = [UIColor blackColor];

    _table = [[UITableView alloc] initWithFrame:CGRectZero
                                          style:UITableViewStylePlain];
    _table.dataSource = self;
    _table.delegate = self;
    _table.rowHeight = 56;
    _table.backgroundColor = [UIColor blackColor];
    _table.separatorColor = [UIColor colorWithWhite:0.18f alpha:1];
    [self addSubview:_table];

    _modes = [[UISegmentedControl alloc] initWithItems:
        [NSArray arrayWithObjects:YZT(@"Обычные"),
                                  YZT(@"Инкогнито"), nil]];
    _modes.selectedSegmentIndex = 0;
    _modes.tintColor = [UIColor whiteColor];
    [_modes addTarget:self action:@selector(modeChanged:)
        forControlEvents:UIControlEventValueChanged];
    [self addSubview:_modes];

    _newTab = [[UIButton buttonWithType:UIButtonTypeCustom] retain];
    _newTab.titleLabel.font = [UIFont systemFontOfSize:30];
    [_newTab setTitle:@"+" forState:UIControlStateNormal];
    [_newTab setTitleColor:[UIColor whiteColor]
                  forState:UIControlStateNormal];
    [_newTab addTarget:self action:@selector(newTabPressed)
        forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_newTab];

    _done = [[UIButton buttonWithType:UIButtonTypeCustom] retain];
    _done.titleLabel.font = [UIFont boldSystemFontOfSize:16];
    [_done setTitleColor:[UIColor whiteColor]
                forState:UIControlStateNormal];
    [_done addTarget:self action:@selector(donePressed)
        forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_done];

    [self applyTheme];
    return self;
}

- (void)dealloc {
    _table.delegate = nil;
    _table.dataSource = nil;
    [_table release];
    [_modes release];
    [_newTab release];
    [_done release];
    [_tabs release];
    [super dealloc];
}

- (void)setEdgeInsets:(UIEdgeInsets)insets {
    _edgeInsets = insets;
    [self setNeedsLayout];
}

- (void)setIncognito:(BOOL)incognito {
    _incognito = incognito;
    _modes.selectedSegmentIndex = incognito ? 1 : 0;
}

- (void)modeChanged:(UISegmentedControl *)sender {
    _incognito = sender.selectedSegmentIndex == 1;
    if ([_delegate respondsToSelector:
        @selector(tabsView:didChooseIncognito:)])
        [_delegate tabsView:self didChooseIncognito:_incognito];
}

- (CGPoint)modeSwitchCenterInView:(UIView *)view {
    CGFloat width = _modes.bounds.size.width;
    CGPoint point = CGPointMake(
        width * (_incognito ? 0.75f : 0.25f),
        CGRectGetMidY(_modes.bounds));
    return [view convertPoint:point fromView:_modes];
}

- (void)applyTheme {
    [_modes setTitle:YZT(@"Обычные") forSegmentAtIndex:0];
    [_modes setTitle:YZT(@"Инкогнито") forSegmentAtIndex:1];
    [_done setTitle:YZT(@"Готово") forState:UIControlStateNormal];
    _newTab.accessibilityLabel = YZT(@"Новая вкладка");
    [_table reloadData];
}

- (void)showTabs:(NSArray *)tabs selected:(NSUInteger)selected {
    NSArray *copy = [tabs copy];
    [_tabs release];
    _tabs = copy;
    _selected = selected;
    [_table reloadData];
}

- (void)present {
    [self layoutIfNeeded];
    if (_selected < [_tabs count]) {
        NSIndexPath *path =
            [NSIndexPath indexPathForRow:_selected inSection:0];
        [_table scrollToRowAtIndexPath:path
                     atScrollPosition:UITableViewScrollPositionMiddle
                             animated:NO];
    }
}

- (BOOL)presentNewTab:(NSArray *)tabs selected:(NSUInteger)selected {
    [self showTabs:tabs selected:selected];
    return NO;
}

- (void)refreshThumbnails {
    // No thumbnails are generated.
}

- (void)newTabPressed {
    [_delegate tabsViewDidRequestNewTab:self];
}

- (void)donePressed {
    [_delegate tabsViewDidFinish:self];
}

- (NSInteger)tableView:(UITableView *)table
 numberOfRowsInSection:(NSInteger)section {
    (void)table;
    (void)section;
    return [_tabs count];
}

- (UITableViewCell *)tableView:(UITableView *)table
        cellForRowAtIndexPath:(NSIndexPath *)path {

    static NSString *identifier = @"TextTab";
    UITableViewCell *cell =
        [table dequeueReusableCellWithIdentifier:identifier];

    if (!cell) {
        cell = [[[UITableViewCell alloc]
            initWithStyle:UITableViewCellStyleSubtitle
            reuseIdentifier:identifier] autorelease];

        cell.backgroundColor = [UIColor blackColor];
        cell.selectionStyle = UITableViewCellSelectionStyleGray;

        UIButton *close = [UIButton buttonWithType:UIButtonTypeCustom];
        close.frame = CGRectMake(0, 0, 44, 44);
        close.titleLabel.font = [UIFont systemFontOfSize:24];
        [close setTitle:@"×" forState:UIControlStateNormal];
        [close setTitleColor:[UIColor whiteColor]
                    forState:UIControlStateNormal];
        [close addTarget:self action:@selector(closePressed:)
            forControlEvents:UIControlEventTouchUpInside];
        cell.accessoryView = close;
    }

    YZTab *tab = [_tabs objectAtIndex:path.row];
    BOOL selected = (NSUInteger)path.row == _selected;

    cell.textLabel.text = [tab.title length] ? tab.title :
        ([tab.url length] ? tab.url : YZT(@"Новая вкладка"));

    cell.textLabel.font = selected ?
        [UIFont boldSystemFontOfSize:16] :
        [UIFont systemFontOfSize:16];

    cell.textLabel.textColor = [UIColor whiteColor];
    cell.detailTextLabel.textColor =
        [UIColor colorWithWhite:0.65f alpha:1];
    cell.detailTextLabel.font = [UIFont systemFontOfSize:12];
    cell.detailTextLabel.text = tab.url;

    cell.backgroundColor = selected ?
        [UIColor colorWithWhite:0.12f alpha:1] :
        [UIColor blackColor];

    UIButton *close = (UIButton *)cell.accessoryView;
    close.accessibilityLabel = YZT(@"Закрыть вкладку");

    return cell;
}

- (void)closePressed:(UIButton *)button {
    CGPoint point = [button convertPoint:
        CGPointMake(CGRectGetMidX(button.bounds),
                    CGRectGetMidY(button.bounds))
        toView:_table];

    NSIndexPath *path = [_table indexPathForRowAtPoint:point];

    if (path && (NSUInteger)path.row < [_tabs count])
        [_delegate tabsView:self didCloseIndex:path.row];
}

- (void)tableView:(UITableView *)table
 didSelectRowAtIndexPath:(NSIndexPath *)path {
    [table deselectRowAtIndexPath:path animated:NO];

    if ((NSUInteger)path.row < [_tabs count])
        [_delegate tabsView:self didSelectIndex:path.row];
}

- (void)layoutSubviews {
    [super layoutSubviews];

    CGFloat width = self.bounds.size.width;
    CGFloat height = self.bounds.size.height;
    CGFloat left = _edgeInsets.left;
    CGFloat top = _edgeInsets.top;
    CGFloat usable = MAX(0, width - left - _edgeInsets.right);
    CGFloat bottom = height - _edgeInsets.bottom;

    _modes.frame = CGRectMake(left + 12, top + 8,
                             MAX(0, usable - 24), 32);

    _table.frame = CGRectMake(left, top + 48, usable,
                             MAX(0, bottom - top - 96));

    _newTab.frame = CGRectMake(left, bottom - 48, 64, 48);
    _done.frame = CGRectMake(left + usable - 100,
                            bottom - 48, 100, 48);
}

@end
