//
//  QMUISheetPresentationSupports.m
//  QMUIKit
//
//  Created by molice on 2024/2/27.
//  Copyright © 2024 QMUI Team. All rights reserved.
//

#import "QMUISheetPresentationSupports.h"
#import "QMUICore.h"
#import "UIView+QMUI.h"
#import "UIViewController+QMUI.h"
#import "QMUISheetPresentationNavigationBar.h"
#import "QMUIMultipleDelegates.h"
#import "UINavigationItem+QMUI.h"

@interface QMUISheetRootContainerViewController ()
@property(nonatomic, strong) UIPercentDrivenInteractiveTransition *interactiveTransition;
@property(nonatomic, strong) UIScreenEdgePanGestureRecognizer *edgePan;
@property(nonatomic, strong) UIPanGestureRecognizer *pullPan;

@property(nonatomic, assign) BOOL shouldPerformPresentAnimation;
- (void)layout;
@end

@interface QMUISheetRootControllerAnimator : NSObject<UIViewControllerAnimatedTransitioning>
@property(nonatomic, assign) BOOL isPresenting;
@property(nonatomic, weak) QMUISheetRootContainerViewController *containerViewController;
@end

@implementation QMUISheetRootControllerAnimator

- (NSTimeInterval)transitionDuration:(id<UIViewControllerContextTransitioning>)transitionContext {
    return .25;// 在 viewSafeAreaInsetsDidChange 里也有一个 duration，两者保持一致
}

- (void)animateTransition:(id<UIViewControllerContextTransitioning>)transitionContext {
    
    if (self.isPresenting) {
        UIView *containerView = transitionContext.containerView;
        UIView *toView = [transitionContext viewForKey:UITransitionContextToViewKey];// 这个是 UINavigationController.view
        
        // 把 layout 独立一个方法，不直接调用 [self.view setNeedsLayout] 是因为后者的做法会影响业务界面生命周期方法的时序（具体参考上方 animateTransition 的注释）
        // 此时 nav 里的导航栏等 subviews 已经布局好，但 containerRootVc 尚未被添加到 nav 里，所以它的 safeAreaInsets 不准确（为0），所以无法在此刻就计算出一个准确的浮层高度，所以通过标志位的方式延后到 viewSafeAreaInsetsDidChange 里处理
        self.containerViewController.shouldPerformPresentAnimation = YES;
        [containerView addSubview:toView];
        toView.frame = containerView.bounds;
        [transitionContext completeTransition:!transitionContext.transitionWasCancelled];
        return;
    }
    
    // 交互式转场使用 Linear 保证跟手是线性的，非交互式保持 EaseOut 视觉更自然
    UIViewAnimationOptions curve = transitionContext.isInteractive ? UIViewAnimationOptionCurveLinear : UIViewAnimationOptionCurveEaseOut;
    [UIView qmui_animateWithAnimated:transitionContext.animated duration:[self transitionDuration:transitionContext] delay:0 options:curve animations:^{
        self.containerViewController.dimmingControl.alpha = 0;
        self.containerViewController.containerView.transform = CGAffineTransformMakeTranslation(0, CGRectGetHeight(self.containerViewController.containerView.frame));
    } completion:^(BOOL finished) {
        [transitionContext completeTransition:!transitionContext.transitionWasCancelled];
    }];
}

@end

@implementation QMUISheetRootContainerViewController

- (instancetype)initWithRootViewController:(UIViewController *)rootViewController {
    if (self = [self init]) {
        _rootViewController = rootViewController;
        [self addChildViewController:rootViewController];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    _dimmingControl = [[UIControl alloc] init];
    self.dimmingControl.backgroundColor = self.rootViewController.qmui_sheetPresentation.dimmingColor;
    self.dimmingControl.alpha = 0;
    [self.dimmingControl addTarget:self action:@selector(handleDimmingControlEvent) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.dimmingControl];
    
    _containerView = [[UIView alloc] init];
    self.containerView.layer.cornerRadius = self.rootViewController.qmui_sheetPresentation.cornerRadius;
    self.containerView.layer.maskedCorners = kCALayerMinXMinYCorner|kCALayerMaxXMinYCorner;
    self.containerView.layer.cornerCurve = kCACornerCurveContinuous;
    self.containerView.clipsToBounds = YES;
    [self.view addSubview:self.containerView];
    
    [self.containerView addSubview:self.rootViewController.view];
    
    _navigationBar = [[QMUISheetPresentationNavigationBar alloc] init];
    self.navigationBar.hidden = !self.rootViewController.qmui_sheetPresentation.shouldShowNavigationBar;
    self.navigationBar.navigationItem = self.rootViewController.navigationItem;// present 动画时又得再刷新一次
    self.navigationBar.backgroundColor = self.rootViewController.qmui_sheetPresentation.navigationBarBackgroundColor;
    self.navigationBar.tintColor = self.rootViewController.qmui_sheetPresentation.navigationBarTintColor;
    self.navigationBar.grabber.hidden = !self.rootViewController.qmui_sheetPresentation.prefersGrabberVisible;
    self.navigationBar.grabberMargins = self.rootViewController.qmui_sheetPresentation.grabberMargins;
    UITapGestureRecognizer *grabberTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleDimmingControlEvent)];
    [self.navigationBar.grabber addGestureRecognizer:grabberTap];
    self.navigationBar.grabber.userInteractionEnabled = YES;
    [self.containerView addSubview:self.navigationBar];
    
    [self.rootViewController didMoveToParentViewController:self];
    
    self.edgePan = [[UIScreenEdgePanGestureRecognizer alloc] initWithTarget:self action:@selector(handleEdgePan:)];
    self.edgePan.edges = UIRectEdgeLeft;
    self.edgePan.qmui_multipleDelegatesEnabled = YES;
    self.edgePan.delegate = self;
    [self.view addGestureRecognizer:self.edgePan];
    
    self.pullPan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePullPan:)];
    self.pullPan.qmui_multipleDelegatesEnabled = YES;
    self.pullPan.delegate = self;
    [self.pullPan requireGestureRecognizerToFail:self.edgePan];
    [self.view addGestureRecognizer:self.pullPan];
}

- (UINavigationItem *)navigationItem {
    return self.rootViewController.navigationItem;
}

- (void)viewSafeAreaInsetsDidChange {
    [super viewSafeAreaInsetsDidChange];
    if (!self.shouldPerformPresentAnimation) return;
    
    CGFloat bottom = self.view.safeAreaInsets.bottom;
    if (IS_NOTCHED_SCREEN && bottom <= 0) return;
    
    self.dimmingControl.alpha = 0;
    
    // titleView 在 present 动画过程中会被系统移除，这里重新补回来
    if (!self.navigationBar.hidden) {
        self.navigationBar.navigationItem = self.rootViewController.navigationItem;
    }
    
    [self layout];
    self.containerView.transform = CGAffineTransformMakeTranslation(0, CGRectGetHeight(self.containerView.frame));
    [UIView animateWithDuration:.25 delay:0 options:QMUIViewAnimationOptionsCurveOut animations:^{
        self.dimmingControl.alpha = 1;
        self.containerView.transform = CGAffineTransformIdentity;
    } completion:nil];
    
    self.shouldPerformPresentAnimation = NO;
}

// 把 layout 独立一个方法，不直接调用 [self.view setNeedsLayout] 是因为后者的做法会影响业务界面生命周期方法的时序（iOS 17 上验证，iOS 15 顺序一致，但两个 layout 方法会调用多两次）。
// 如果普通 push，时序应该是 viewWillAppear:-viewIsAppearing:-viewWillLayoutSubviews-viewDidLayoutSubviews，而在 viewSafeAreaInsetsDidChange 里做动画前就调用 [self.view setNeedsLayout]，时序会变成 viewWillLayoutSubviews-viewDidLayoutSubviews-viewWillAppear:-viewIsAppearing:，这令业务界面无法用一套代码同时兼容普通 push 模式和 sheet 模式。
- (void)layout {
    self.dimmingControl.frame = self.view.bounds;
    
    CGFloat navigationBarHeight = 0;
    if (!self.navigationBar.hidden) {
        [self.navigationBar sizeToFit];
        navigationBarHeight = CGRectGetHeight(self.navigationBar.frame);
    }
    CGFloat maximumWidth = MIN([QMUIHelper qmui_bottomSheetMaximumWidthInWindow:self.qmuiss_layoutWindow], CGRectGetWidth(self.view.bounds));
    CGFloat maximumHeight = CGRectGetHeight(self.view.bounds);

    // 第一趟：按「不避让」的宽度算一次高度，用得到的面板矩形判定是否伸进系统占用区。
    CGSize size = [self qmuiss_preferredSizeWithContentWidth:maximumWidth maximumHeight:maximumHeight navigationBarHeight:navigationBarHeight];
    CGSize containerSize = CGSizeMake(MIN(maximumWidth, size.width), MIN(maximumHeight, size.height));
    UIEdgeInsets horizontalInsets = [self qmuiss_panelHorizontalInsetsForPanelHeight:containerSize.height panelWidth:containerSize.width];

    // 第二趟：确实需要避让时，前景变窄会让内容变高，必须按避让后的前景宽度重算一次高度。
    // 避让只会让前景更窄、面板更高、顶部更靠上，不会反过来变成不重叠，所以不需要第三趟。
    if (UIEdgeInsetsGetHorizontalValue(horizontalInsets) > 0) {
        CGFloat contentWidth = MAX(maximumWidth - UIEdgeInsetsGetHorizontalValue(horizontalInsets), 0);
        size = [self qmuiss_preferredSizeWithContentWidth:contentWidth maximumHeight:maximumHeight navigationBarHeight:navigationBarHeight];
        // size.width 由业务返回（通常就是入参的前景宽度），这里要还原成「前景 + 避让量」的面板宽度，保证背景铺满
        CGFloat panelWidth = MIN(size.width + UIEdgeInsetsGetHorizontalValue(horizontalInsets), maximumWidth);
        containerSize = CGSizeMake(panelWidth, MIN(maximumHeight, size.height));
    }

    // 面板始终铺满可用宽度并居中。竖栏避让不改变这里的任何几何：
    // 面板（含业务 view）保持整宽贴边，横向安全区由 UIKit 自然传播给业务，前景由业务自己读 safeAreaInsets 内缩。
    // 不缩业务 view 的 frame —— 那会让它的 safeAreaInsets 归零，业务侧既有的避让代码全部失效，
    // 同时导致背景断裂、横向 scrollView 被截断在内缩边界。
    self.containerView.qmui_frameApplyTransform = CGRectMake(CGFloatGetCenter(CGRectGetWidth(self.view.bounds), containerSize.width), CGRectGetHeight(self.view.bounds) - containerSize.height, containerSize.width, containerSize.height);

    if (!self.navigationBar.hidden) {
        self.navigationBar.frame = CGRectMake(0, 0, CGRectGetWidth(self.containerView.bounds), navigationBarHeight);
        [self.navigationBar setNeedsLayout];
    }
    // qmui_prefersExtendedLayoutPresentedInSheet 方法返回 YES 的 vc，将其布局到导航栏下，并给予 safeAreaInsets
    if (self.rootViewController.qmui_prefersExtendedLayoutPresentedInSheet) {
        self.rootViewController.additionalSafeAreaInsets = UIEdgeInsetsMake(navigationBarHeight, 0, 0, 0);
        self.rootViewController.view.frame = CGRectMake(0, 0, CGRectGetWidth(self.containerView.bounds), CGRectGetHeight(self.containerView.bounds));
    } else {
        self.rootViewController.additionalSafeAreaInsets = UIEdgeInsetsZero;
        self.rootViewController.view.frame = CGRectMake(0, navigationBarHeight, CGRectGetWidth(self.containerView.bounds), CGRectGetHeight(self.containerView.bounds) - navigationBarHeight);
    }
}

/// 判定宽度上限与竖栏避让所用的 window。转场动画开始前内容还没入窗，回退到 keyWindow（两者都是全屏，坐标系等价）。
- (UIWindow *)qmuiss_layoutWindow {
    return self.view.window ?: QMUIHelper.qmui_keyWindow;
}

/// 按给定的前景宽度问业务要一次内容尺寸，并补上导航栏与底部安全区，口径与改动前一致。
- (CGSize)qmuiss_preferredSizeWithContentWidth:(CGFloat)contentWidth maximumHeight:(CGFloat)maximumHeight navigationBarHeight:(CGFloat)navigationBarHeight {
    CGSize size = CGSizeZero;
    if (self.rootViewController.qmui_sheetPresentation.preferredSheetContentSizeBlock) {
        size = self.rootViewController.qmui_sheetPresentation.preferredSheetContentSizeBlock(self.rootViewController.qmui_sheetPresentation, CGSizeMake(contentWidth, maximumHeight));
    } else {
        size = CGSizeMake(contentWidth, 200);// 随便搞个默认值
    }
    if (size.height != CGFLOAT_MAX && !isinf(size.height)) {// 如果业务传过来 CGFLOAT_MAX 则表示它希望撑满高度，此时就不要再进行叠加运算了，否则会因为溢出而产生错误的高度
        size.height = navigationBarHeight + size.height + self.view.safeAreaInsets.bottom;
    }
    return size;
}

/**
 iPhone Duo 竖栏避让判定，返回面板**前景内容**的横向内缩量，不需要避让时为 UIEdgeInsetsZero。

 只认「系统占用区」（摄像头 + 竖排状态栏）而不是整条竖栏：占用区由系统在 App 进程之外绘制，永远盖在浮层之上，
 面板伸进去就会被物理遮挡；而竖栏里的按钮列属于被浮层盖住的那个页面（在更低层级的 window 里），浮层本来就该盖住它。
 所以面板矮的时候完全不需要避让。

 判定用整个面板矩形而不是只取顶部一条边：外屏横屏把设备转 180° 时摄像头会转到下方，只看顶边会漏判。

 非竖栏场景（含 iOS 27.1 以下与所有非 Duo 机型）在第一个判断就返回，不执行任何新增计算。
 */
- (UIEdgeInsets)qmuiss_panelHorizontalInsetsForPanelHeight:(CGFloat)panelHeight panelWidth:(CGFloat)panelWidth {
    UIWindow *window = self.qmuiss_layoutWindow;
    CGRect occupiedRect = [QMUIHelper qmui_verticalBarSystemOccupiedRectInWindow:window];
    if (CGRectIsNull(occupiedRect)) {
        return UIEdgeInsetsZero;
    }
    // 避让量取 window 的安全区而不是面板自身的：面板内缩后它自己的 safeAreaInsets 会归零，用自身值会在两种状态间反复抖动
    UIEdgeInsets horizontalInsets = UIEdgeInsetsMake(0, window.safeAreaInsets.left, 0, window.safeAreaInsets.right);
    if (UIEdgeInsetsGetHorizontalValue(horizontalInsets) <= 0) {
        return UIEdgeInsetsZero;
    }
    CGRect panelRect = CGRectMake(CGFloatGetCenter(CGRectGetWidth(self.view.bounds), panelWidth), CGRectGetHeight(self.view.bounds) - panelHeight, panelWidth, panelHeight);
    panelRect = [self.view convertRect:panelRect toView:window];
    if (!CGRectIntersectsRect(panelRect, occupiedRect)) {
        return UIEdgeInsetsZero;
    }
    return horizontalInsets;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self layout];
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    return self.rootViewController.supportedInterfaceOrientations;
}

- (BOOL)prefersStatusBarHidden {
    return self.rootViewController.prefersStatusBarHidden;
}

- (UIViewController *)childViewControllerForStatusBarStyle {
    return self.rootViewController;
}

- (UIViewController *)childViewControllerForStatusBarHidden {
    return self.rootViewController;
}

- (UIViewController *)childViewControllerForHomeIndicatorAutoHidden {
    return self.rootViewController;
}

- (UIViewController *)qmui_visibleViewControllerIfExist {
    return self.rootViewController;
}

- (void)handleDimmingControlEvent {
    if (!self.rootViewController.qmui_sheetPresentation.modal) {
        [self dismissViewControllerAnimated:YES completion:nil];
        [[NSNotificationCenter defaultCenter] postNotificationName:@"QMUISheetRootContainerViewControllerDismiss" object:self.rootViewController];
    }
}

- (void)handleEdgePan:(UIScreenEdgePanGestureRecognizer *)pan {
    CGFloat process = [pan translationInView:pan.view].x / CGRectGetWidth(self.navigationController.view.bounds);
    process = MIN(1.0, MAX(0.0, process));
    switch (pan.state) {
        case UIGestureRecognizerStateBegan:
            self.interactiveTransition = [[UIPercentDrivenInteractiveTransition alloc] init];
            [self dismissViewControllerAnimated:YES completion:nil];
            break;
        case UIGestureRecognizerStateChanged:
            [self.interactiveTransition updateInteractiveTransition:process];
            break;
        case UIGestureRecognizerStateEnded:
        case UIGestureRecognizerStateCancelled: {
            CGPoint velocity = [pan velocityInView:pan.view];
            BOOL shouldFinish = velocity.x >= 0 && ((velocity.x > 800 && process > 0.1) || (velocity.x <= 800 && process > 0.2));
            if (shouldFinish) {
                [self.interactiveTransition finishInteractiveTransition];
                [[NSNotificationCenter defaultCenter] postNotificationName:@"QMUISheetRootContainerViewControllerDismiss" object:self.rootViewController];
            } else {
                [self.interactiveTransition cancelInteractiveTransition];
            }
            self.interactiveTransition = nil;
        }
            break;
        default:
            break;
    }
}

- (void)handlePullPan:(UIPanGestureRecognizer *)pan {
    CGFloat process = [pan translationInView:pan.view].y / CGRectGetHeight(self.containerView.frame);
    process = MIN(1.0, MAX(0.0, process));
    switch (pan.state) {
        case UIGestureRecognizerStateBegan:
            self.interactiveTransition = [[UIPercentDrivenInteractiveTransition alloc] init];
            [self dismissViewControllerAnimated:YES completion:nil];
            break;
        case UIGestureRecognizerStateChanged:
            [self.interactiveTransition updateInteractiveTransition:process];
            break;
        case UIGestureRecognizerStateEnded:
        case UIGestureRecognizerStateCancelled: {
            CGPoint velocity = [pan velocityInView:pan.view];
            BOOL shouldFinish = velocity.y >= 0 && ((velocity.y > 800 && process > 0.1) || (velocity.y <= 800 && process > 0.2));
            if (shouldFinish) {
                [self.interactiveTransition finishInteractiveTransition];
                [[NSNotificationCenter defaultCenter] postNotificationName:@"QMUISheetRootContainerViewControllerDismiss" object:self.rootViewController];
            } else {
                [self.interactiveTransition cancelInteractiveTransition];
            }
            self.interactiveTransition = nil;
        }
            break;
        default:
            break;
    }
}

#pragma mark - <UIGestureRecognizerDelegate>

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    if (gestureRecognizer == self.edgePan && !self.rootViewController.qmui_sheetPresentation.supportsSwipeToDismiss) return NO;
    if (gestureRecognizer == self.pullPan && !self.rootViewController.qmui_sheetPresentation.supportsPullToDismiss) return NO;
    return YES;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    if (gestureRecognizer != self.edgePan && gestureRecognizer != self.pullPan) {
        return YES;
    }
    // navigationBar 上的按钮优先响应点击，不响应手势
    BOOL result = !([touch.view isDescendantOfView:self.navigationBar] && [touch.view isKindOfClass:UIControl.class]);
    return result;
}

#pragma mark - <QMUINavigationControllerDelegate>

- (BOOL)preferredNavigationBarHidden {
    return YES;
}

- (BOOL)shouldCustomizeNavigationBarTransitionIfHideable {
    return YES;
}

#pragma mark - <UIViewControllerTransitioningDelegate>

- (id<UIViewControllerAnimatedTransitioning>)animationControllerForPresentedController:(UIViewController *)presented presentingController:(UIViewController *)presenting sourceController:(UIViewController *)source {
    QMUISheetRootControllerAnimator *animator = [[QMUISheetRootControllerAnimator alloc] init];
    animator.isPresenting = YES;
    animator.containerViewController = self;
    return animator;
}

- (id<UIViewControllerAnimatedTransitioning>)animationControllerForDismissedController:(UIViewController *)dismissed {
    QMUISheetRootControllerAnimator *animator = [[QMUISheetRootControllerAnimator alloc] init];
    animator.containerViewController = self;
    return animator;
}

- (id<UIViewControllerInteractiveTransitioning>)interactionControllerForDismissal:(id<UIViewControllerAnimatedTransitioning>)animator {
    return self.interactiveTransition;
}

@end


@interface QMUISheetPresentation ()

/// 对应 UINavigationController.rootViewController，也即承载浮层的全屏容器
@property(nonatomic, weak, nullable) QMUISheetRootContainerViewController *containerViewController;

/// 对应浮层内正在展示的实际界面
@property(nonatomic, weak, nullable) UIViewController *rootViewController;
@end

@implementation QMUISheetPresentation

- (instancetype)initObject {
    if (self = [super init]) {
        _supportsSwipeToDismiss = YES;
        _supportsPullToDismiss = YES;
        _shouldShowNavigationBar = YES;
        _grabberMargins = UIEdgeInsetsMake(8, 0, 8, 0);
        _navigationBarBackgroundColor = QMUICMIActivated ? NavBarBarTintColor : nil;
        _navigationBarTintColor = QMUICMIActivated ? NavBarTintColor : nil;
        _dimmingColor = QMUICMIActivated ? UIColorMask : [UIColor.blackColor colorWithAlphaComponent:.35];
        _cornerRadius = 10;
    }
    return self;
}

- (void)setModal:(BOOL)modal {
    _modal = modal;
    
    // 开启 modal 时关闭手势，业务可手动再打开
    if (modal) {
        self.supportsSwipeToDismiss = NO;
        self.supportsPullToDismiss = NO;
    }
}

- (void)setShouldShowNavigationBar:(BOOL)shouldShowNavigationBar {
    _shouldShowNavigationBar = shouldShowNavigationBar;
    self.containerViewController.navigationBar.hidden = !shouldShowNavigationBar;
    [self.containerViewController.view setNeedsLayout];
}

- (void)setNavigationBarBackgroundColor:(UIColor *)navigationBarBackgroundColor {
    _navigationBarBackgroundColor = navigationBarBackgroundColor;
    self.containerViewController.navigationBar.backgroundColor = navigationBarBackgroundColor;
}

- (void)setNavigationBarTintColor:(UIColor *)navigationBarTintColor {
    _navigationBarTintColor = navigationBarTintColor;
    self.containerViewController.navigationBar.tintColor = navigationBarTintColor;
}

- (void)setPrefersGrabberVisible:(BOOL)prefersGrabberVisible {
    _prefersGrabberVisible = prefersGrabberVisible;
    if (prefersGrabberVisible && !self.shouldShowNavigationBar) {
        self.shouldShowNavigationBar = YES;
    }
    self.containerViewController.navigationBar.grabber.hidden = !prefersGrabberVisible;
    [self.containerViewController.view setNeedsLayout];
}

- (void)setGrabberMargins:(UIEdgeInsets)grabberMargins {
    _grabberMargins = grabberMargins;
    self.containerViewController.navigationBar.grabberMargins = grabberMargins;
    [self.containerViewController.view setNeedsLayout];
}

- (void)setCornerRadius:(CGFloat)cornerRadius {
    _cornerRadius = cornerRadius;
    self.containerViewController.containerView.layer.cornerRadius = cornerRadius;
}

@end

@implementation UIViewController (QMUISheetSupports)

- (BOOL)qmui_isPresentedInSheet {
    return [self.parentViewController isKindOfClass:QMUISheetRootContainerViewController.class];
}

static char kAssociatedObjectKey_QMUISheetPresentation;
- (QMUISheetPresentation *)qmui_sheetPresentation {
    QMUISheetPresentation *result = (QMUISheetPresentation *)objc_getAssociatedObject(self, &kAssociatedObjectKey_QMUISheetPresentation);
    if (!result) {
        result = [[QMUISheetPresentation alloc] initObject];
        objc_setAssociatedObject(self, &kAssociatedObjectKey_QMUISheetPresentation, result, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return result;
}

- (QMUISheetPresentationNavigationBar *)qmui_sheetPresentationNavigationBar {
    return self.qmui_sheetPresentation.containerViewController.navigationBar;
}

- (UIScreenEdgePanGestureRecognizer *)qmui_sheetPresentationSwipeGestureRecognizer {
    return self.qmui_sheetPresentation.containerViewController.edgePan;
}

- (UIPanGestureRecognizer *)qmui_sheetPresentationPullGestureRecognizer {
    return self.qmui_sheetPresentation.containerViewController.pullPan;
}

- (void)qmui_invalidateSheetPresentationLayout {
    if (self.qmui_sheetPresentation.containerViewController.viewLoaded) {
        [self.qmui_sheetPresentation.containerViewController.view setNeedsLayout];
        if (self.view.window) {
            [UIView animateWithDuration:.25 delay:0 options:QMUIViewAnimationOptionsCurveOut animations:^{
                [self.qmui_sheetPresentation.containerViewController.view layoutIfNeeded];
            } completion:nil];
        }
    }
}

- (BOOL)qmui_prefersExtendedLayoutPresentedInSheet {
    return NO;
}

@end

@implementation QMUINavigationController (QMUISheetSupports)

- (instancetype)qmui_initWithSheetRootViewController:(UIViewController *)rootViewController {
    [QMUINavigationController qmuiss_hookViewControllerIfNeeded];
    
    QMUISheetRootContainerViewController *container = [[QMUISheetRootContainerViewController alloc] initWithRootViewController:rootViewController];
    rootViewController.qmui_sheetPresentation.containerViewController = container;
    rootViewController.qmui_sheetPresentation.rootViewController = rootViewController;
    
    __typeof(self)results = [self initWithRootViewController:container];
    results.modalPresentationStyle = UIModalPresentationCustom;
    results.transitioningDelegate = container;
    return results;
}

// navigationItem.titleView 等元素会受系统的 UINavigationBar 控制（在任何可能的时机添加到界面/从界面上移除）。例如在 present 过程中，QMUISheetPresentationNavigationBar init 时我们会将它们添加到自定义 bar 里，但后续又会被移到系统的 bar 上，导致最终看不见 bar 里的元素。实测需要在每次更新 navigationItem 内容时都得重新添加一遍到自定义 bar 里。
+ (void)qmuiss_updateNavigationBarWithNavigationItem:(UINavigationItem *)item {
    UIViewController *vc = item.qmui_viewController;
    if ([vc isKindOfClass:QMUISheetRootContainerViewController.class]) {
        vc = ((QMUISheetRootContainerViewController *)vc).rootViewController;
    }
    if (vc.qmui_isPresentedInSheet) {
        if (!vc.qmui_sheetPresentationNavigationBar.hidden) {
            vc.qmui_sheetPresentationNavigationBar.navigationItem = vc.navigationItem;
        }
    }
}

+ (void)qmuiss_hookViewControllerIfNeeded {
    [QMUIHelper executeBlock:^{
        
        // -[UIViewController viewWillAppear:]
        OverrideImplementation([UIViewController class], @selector(viewWillAppear:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UIViewController *selfObject, BOOL firstArgv) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, BOOL);
                originSelectorIMP = (void (*)(id, SEL, BOOL))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, firstArgv);
                
                // titleView 在 push 到下一级时天然地会被系统的 navigationBar 移除，这里补一句是为了 pop 回来时能重新添加到界面上
                if (selfObject.qmui_isPresentedInSheet) {
                    selfObject.qmui_sheetPresentationNavigationBar.navigationItem = selfObject.navigationItem;
                }
            };
        });
        
        // -[UINavigationItem setTitleView:]
        OverrideImplementation([UINavigationItem class], @selector(setTitleView:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationItem *selfObject, UIView *titleView) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, UIView *);
                originSelectorIMP = (void (*)(id, SEL, UIView *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, titleView);
                
                [QMUINavigationController qmuiss_updateNavigationBarWithNavigationItem:selfObject];
            };
        });

        // -[UINavigationItem setLeftBarButtonItem:animated:]
        OverrideImplementation([UINavigationItem class], @selector(setLeftBarButtonItem:animated:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationItem *selfObject, UIBarButtonItem *item, BOOL animated) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, UIBarButtonItem *, BOOL);
                originSelectorIMP = (void (*)(id, SEL, UIBarButtonItem *, BOOL))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, item, animated);
                
                [QMUINavigationController qmuiss_updateNavigationBarWithNavigationItem:selfObject];
            };
        });
        
        // -[UINavigationItem setLeftBarButtonItems:animated:]
        OverrideImplementation([UINavigationItem class], @selector(setLeftBarButtonItems:animated:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationItem *selfObject, NSArray<UIBarButtonItem *> *items, BOOL animated) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, NSArray<UIBarButtonItem *> *, BOOL);
                originSelectorIMP = (void (*)(id, SEL, NSArray<UIBarButtonItem *> *, BOOL))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, items, animated);
                
                [QMUINavigationController qmuiss_updateNavigationBarWithNavigationItem:selfObject];
            };
        });

        // -[UINavigationItem setRightBarButtonItem:animated:]
        OverrideImplementation([UINavigationItem class], @selector(setRightBarButtonItem:animated:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationItem *selfObject, UIBarButtonItem *item, BOOL animated) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, UIBarButtonItem *, BOOL);
                originSelectorIMP = (void (*)(id, SEL, UIBarButtonItem *, BOOL))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, item, animated);
                
                [QMUINavigationController qmuiss_updateNavigationBarWithNavigationItem:selfObject];
            };
        });
        
        // -[UINavigationItem setRightBarButtonItems:animated:]
        OverrideImplementation([UINavigationItem class], @selector(setRightBarButtonItems:animated:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationItem *selfObject, NSArray<UIBarButtonItem *> *items, BOOL animated) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, NSArray<UIBarButtonItem *> *, BOOL);
                originSelectorIMP = (void (*)(id, SEL, NSArray<UIBarButtonItem *> *, BOOL))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, items, animated);
                
                [QMUINavigationController qmuiss_updateNavigationBarWithNavigationItem:selfObject];
            };
        });
    } oncePerIdentifier:@"QMUISheetPresentation"];
}

@end
