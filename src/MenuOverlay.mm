// MenuOverlay.mm
#import "MenuOverlay.h"
#include "GameConfig.h"
#import <objc/runtime.h>

CheatState &GetCheatState() {
    static CheatState state;
    return state;
}

@interface DuckOverlayWindow : UIWindow
@end
@implementation DuckOverlayWindow
// Pass touches through everywhere except our own subviews, so the overlay
// never eats input meant for the game underneath it.
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    return (hit == self) ? nil : hit;
}
@end

@interface DuckMenuViewController : UIViewController
@property(nonatomic, strong) UIButton *fab;
@property(nonatomic, strong) UIView *panel;
@property(nonatomic, strong) UILabel *statusLabel;
@property(nonatomic, assign) BOOL panelVisible;
@end

@implementation DuckMenuViewController

- (void)loadView {
    self.view = [[UIView alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.view.backgroundColor = UIColor.clearColor;

    // Floating action button, draggable, toggles the panel.
    self.fab = [UIButton buttonWithType:UIButtonTypeSystem];
    self.fab.frame = CGRectMake(20, 100, 56, 56);
    self.fab.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.85];
    self.fab.layer.cornerRadius = 28;
    self.fab.layer.borderWidth = 1;
    self.fab.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.2].CGColor;
    [self.fab setTitle:@"D" forState:UIControlStateNormal];
    [self.fab setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    [self.fab addTarget:self action:@selector(onFabTap) forControlEvents:UIControlEventTouchUpInside];
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(onFabPan:)];
    [self.fab addGestureRecognizer:pan];
    [self.view addSubview:self.fab];

    // Panel, hidden until the FAB is tapped.
    self.panel = [[UIView alloc] initWithFrame:CGRectMake(20, 164, 230, 190)];
    self.panel.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.92];
    self.panel.layer.cornerRadius = 12;
    self.panel.hidden = YES;
    [self.view addSubview:self.panel];

    self.statusLabel = [[UILabel alloc] initWithFrame:CGRectMake(12, 8, 206, 32)];
    self.statusLabel.font = [UIFont systemFontOfSize:11];
    self.statusLabel.textColor = UIColor.lightGrayColor;
    self.statusLabel.numberOfLines = 2;
    [self.panel addSubview:self.statusLabel];
    [self refreshStatusLabel];

    [self addSwitchRow:@"ESP" y:48 getter:^BOOL{ return GetCheatState().espEnabled.load(); }
                setter:^(BOOL v){ GetCheatState().espEnabled.store(v); }];
    [self addSwitchRow:@"Aimbot" y:88 getter:^BOOL{ return GetCheatState().aimbotEnabled.load(); }
                setter:^(BOOL v){ GetCheatState().aimbotEnabled.store(v); }];
    [self addSwitchRow:@"Auto Dodge" y:128 getter:^BOOL{ return GetCheatState().autoDodgeEnabled.load(); }
                setter:^(BOOL v){ GetCheatState().autoDodgeEnabled.store(v); }];
}

- (void)refreshStatusLabel {
    BOOL matched = GetCheatState().buildIdentityMatched.load();
    self.statusLabel.text = matched
        ? @"build: matched (offsets usable)"
        : @"build: NOT matched -> hooks disabled";
    self.statusLabel.textColor = matched ? UIColor.greenColor : UIColor.systemRedColor;
}

- (void)addSwitchRow:(NSString *)title y:(CGFloat)y getter:(BOOL(^)(void))getter setter:(void(^)(BOOL))setter {
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(12, y, 140, 30)];
    label.text = title;
    label.textColor = UIColor.whiteColor;
    label.font = [UIFont systemFontOfSize:14];
    [self.panel addSubview:label];

    UISwitch *sw = [[UISwitch alloc] initWithFrame:CGRectZero];
    sw.frame = CGRectMake(160, y - 2, 51, 31);
    sw.on = getter();
    sw.transform = CGAffineTransformMakeScale(0.8, 0.8);
    objc_setAssociatedObject(sw, @selector(addSwitchRow:y:getter:setter:), setter, OBJC_ASSOCIATION_COPY);
    [sw addTarget:self action:@selector(onSwitchChanged:) forControlEvents:UIControlEventValueChanged];
    [self.panel addSubview:sw];
}

- (void)onSwitchChanged:(UISwitch *)sender {
    void (^setter)(BOOL) = objc_getAssociatedObject(sender, @selector(addSwitchRow:y:getter:setter:));
    if (setter) setter(sender.isOn);
}

- (void)onFabTap {
    self.panelVisible = !self.panelVisible;
    self.panel.hidden = !self.panelVisible;
    if (self.panelVisible) [self refreshStatusLabel];
}

- (void)onFabPan:(UIPanGestureRecognizer *)pan {
    CGPoint translation = [pan translationInView:self.view];
    self.fab.center = CGPointMake(self.fab.center.x + translation.x, self.fab.center.y + translation.y);
    [pan setTranslation:CGPointZero inView:self.view];
    // Keep the panel anchored to the FAB so it doesn't drift off separately.
    self.panel.frame = CGRectMake(self.fab.frame.origin.x, self.fab.frame.origin.y + 64,
                                   self.panel.frame.size.width, self.panel.frame.size.height);
}

@end

void ShowMenuOverlay() {
    static DuckOverlayWindow *window; // kept alive for the process lifetime
    if (window) return;

    UIWindowScene *scene = nil;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
        if ([s isKindOfClass:UIWindowScene.class]) { scene = (UIWindowScene *)s; break; }
    }

    if (scene) {
        window = [[DuckOverlayWindow alloc] initWithWindowScene:scene];
    } else {
        window = [[DuckOverlayWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    }
    window.windowLevel = UIWindowLevelAlert + 1;
    window.backgroundColor = UIColor.clearColor;
    window.rootViewController = [[DuckMenuViewController alloc] init];
    window.hidden = NO;
}
