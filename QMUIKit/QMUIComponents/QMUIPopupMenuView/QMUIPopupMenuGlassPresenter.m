/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  QMUIPopupMenuGlassPresenter.m
//  qmui
//
//  Created by QMUI Team on 2026/11/17.
//

#import "QMUIPopupMenuGlassPresenter.h"
#import "QMUICore.h"
#import "QMUILog.h"
#import "QMUICommonViewController.h"
#import "UIViewController+QMUI.h"
#import "NSString+QMUI.h"
#import "UIView+QMUI.h"
#import "UIWindow+QMUI.h"
#import "UIBarItem+QMUI.h"
#import <objc/message.h>

static NSString * const kQMUIPopupMenuGlassLogName = @"QMUIPopupMenuGlass";

/// 系统最终没有显示菜单时的兜底检查时机，用于把被搬走的 contentView 还回去，避免组件停留在中间状态
static NSTimeInterval const kQMUIPopupMenuGlassDisplayTimeout = 0.5;

#pragma mark - 私有符号

/// 私有类名、方法名统一在这里拆分，避免二进制里出现完整的私有符号字符串
static Class QMUIPopupMenuGlassCustomViewMenuElementClass(void) {
    static Class result = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        result = NSClassFromString([NSString qmui_stringByConcat:@"UI", @"CustomView", @"MenuElement", nil]);
    });
    return result;
}

static SEL QMUIPopupMenuGlassElementWithViewProviderSelector(void) {
    return NSSelectorFromString([NSString qmui_stringByConcat:@"element", @"WithViewProvider:", nil]);
}

/// -[UIControl setShowsMenuFromSource:]，详见 QMUIPopupMenuGlassAnchorControl.morphsFromSource 的注释
static SEL QMUIPopupMenuGlassShowsMenuFromSourceSetter(void) {
    return NSSelectorFromString([NSString qmui_stringByConcat:@"setShows", @"MenuFrom", @"Source:", nil]);
}

#pragma mark - 按菜单维度控制宽度

/**
 系统菜单的宽度由 -[_UIContextMenuPlatformMetrics defaultMenuWidth] 决定，而 metrics 是按 idiom 缓存的单例，
 光 hook 它只能做到全局改宽度。要精确到单个菜单，还需要知道「当前正在构建的是哪个菜单」：
 -[_UIContextMenuView _newListViewWithMenu:position:] 的第一个参数就是真正的 UIMenu，
 于是在它里面按 menu.identifier 查表、设置好当前宽度，再调用原实现即可。

 UIMenu 会被 UIKit 拷贝，但 identifier 在拷贝后保持不变，所以用 identifier 作为 key 是可靠的。
 每个 presenter 都有自己唯一的 identifier，且只在展示期间注册，因此不会影响 App 里其他菜单（包括系统自己弹出的菜单）。

 这两个 hook 属于增强，取不到私有符号时宽度回到系统默认值，功能依然可用，所以不参与 isSupported 的判定。
 */
static NSMutableDictionary<UIMenuIdentifier, NSNumber *> *QMUIPopupMenuGlassWidthByIdentifier(void) {
    static NSMutableDictionary<UIMenuIdentifier, NSNumber *> *result = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        result = [NSMutableDictionary dictionary];
    });
    return result;
}

/// 当前正在构建的菜单的宽度，0 表示用系统默认值
static CGFloat QMUIPopupMenuGlassCurrentMenuWidth = 0;

static void QMUIPopupMenuGlassSetupWidthHookIfNeeded(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class metricsClass = NSClassFromString([NSString qmui_stringByConcat:@"_", @"UIContextMenu", @"Platform", @"Metrics", nil]);
        SEL widthSelector = NSSelectorFromString([NSString qmui_stringByConcat:@"default", @"MenuWidth", nil]);
        Class menuViewClass = NSClassFromString([NSString qmui_stringByConcat:@"_", @"UIContextMenu", @"View", nil]);
        SEL listViewSelector = NSSelectorFromString([NSString qmui_stringByConcat:@"_new", @"ListViewWithMenu:", @"position:", nil]);
        
        // 两个 hook 必须同时成立，否则会出现「全局所有菜单都被改宽」的副作用，所以缺一个就都不装
        if (![metricsClass instancesRespondToSelector:widthSelector] || ![menuViewClass instancesRespondToSelector:listViewSelector]) {
            QMUILogWarn(kQMUIPopupMenuGlassLogName, @"用于控制菜单宽度的私有方法不存在，菜单宽度将由系统决定");
            return;
        }
        
#pragma mark - -[_UIContextMenuPlatformMetrics defaultMenuWidth]
        OverrideImplementation(metricsClass, widthSelector, ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^CGFloat(id selfObject) {
                if (QMUIPopupMenuGlassCurrentMenuWidth > 0) return QMUIPopupMenuGlassCurrentMenuWidth;
                CGFloat (*originSelectorIMP)(id, SEL) = (CGFloat (*)(id, SEL))originalIMPProvider();
                return originSelectorIMP(selfObject, originCMD);
            };
        });
        
#pragma mark - -[_UIContextMenuView _newListViewWithMenu:position:]
        OverrideImplementation(menuViewClass, listViewSelector, ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^UIView *(UIView *selfObject, UIMenu *menu, NSInteger position) {
                // 每次构建菜单列表前，按当前菜单的 identifier 决定宽度，没注册则恢复系统默认
                NSNumber *width = [menu isKindOfClass:UIMenu.class] ? QMUIPopupMenuGlassWidthByIdentifier()[menu.identifier] : nil;
                QMUIPopupMenuGlassCurrentMenuWidth = width.doubleValue;
                
                UIView * (*originSelectorIMP)(id, SEL, UIMenu *, NSInteger) = (UIView * (*)(id, SEL, UIMenu *, NSInteger))originalIMPProvider();
                return originSelectorIMP(selfObject, originCMD, menu, position);
            };
        });
    });
}

#pragma mark - 承载锚点的 window

/**
 锚点必须放在某个 rootViewController 的 view 里，而不能直接作为 UIWindow 的 subview。

 实测（iOS 27.2）：锚点直接挂在 UIWindow 上时，performPrimaryAction 只会触发
 contextMenuInteraction:configurationForMenuAtLocation:，之后系统就不再往下走了，willDisplayMenu 永远不会来，
 菜单也不会显示；把同一个锚点换挂到任意 rootViewController 的 view 上则一切正常（与 hitTest 的实现无关）。

 为了不污染业务的 view 层级，这里沿用 QMUIPopupContainerView 的思路，自建一个全屏透明 window 来承载锚点，
 并且只设置 hidden = NO 而不 makeKeyAndVisible（实测两者都能弹出菜单），从而不需要处理 keyWindow 的切换与恢复。
 */
@interface QMUIPopupMenuGlassAnchorContainerView : UIView
@end

@implementation QMUIPopupMenuGlassAnchorContainerView

- (instancetype)initWithFrame:(CGRect)frame {
    if (self = [super initWithFrame:frame]) {
        // 必须在这里就指定一个非 nil 的背景色，否则 QMUICommonViewController.viewDidLoad 会把它设成 UIColorForBackground，
        // 导致这个本该完全透明的 window 把整个屏幕盖成不透明的背景色
        self.backgroundColor = UIColorClear;
    }
    return self;
}

/// 容器本身不参与交互，让触摸继续往背后的业务界面传递
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *result = [super hitTest:point withEvent:event];
    return result == self ? nil : result;
}

@end

@interface QMUIPopupMenuGlassAnchorViewController : QMUICommonViewController
@end

@implementation QMUIPopupMenuGlassAnchorViewController

- (void)loadView {
    self.view = [[QMUIPopupMenuGlassAnchorContainerView alloc] init];
}

@end

@interface QMUIPopupMenuGlassWindow : UIWindow
@end

@implementation QMUIPopupMenuGlassWindow

/// 避免 UIWindow 拦截掉事件，保证让事件继续往背后传递
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *result = [super hitTest:point withEvent:event];
    return result == self ? nil : result;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.rootViewController.view.frame = self.bounds;// 保证来电模式下也是撑满全屏
}

@end

#pragma mark - 业务层级内的锚点宿主

/// 取 view 所属的 UIViewController（只用公开 API：UIView 的 nextResponder 在它是某个 VC 的 view 时就是该 VC，否则是 superview）。
static UIViewController *_Nullable QMUIPopupMenuGlassOwnerViewController(UIView *_Nullable view) {
    UIResponder *responder = view;
    while ((responder = responder.nextResponder)) {
        if ([responder isKindOfClass:UIViewController.class]) return (UIViewController *)responder;
        if ([responder isKindOfClass:UIWindow.class]) return nil;
    }
    return nil;
}

/**
 从锚点视图往上找第一个「挂得住系统菜单」的祖先，找不到返回 nil。

 约束与独立锚点 window 那条路径完全一致：祖先链上必须能找到 UIViewController，否则
 -[_UIClickPresentationInteraction _canPerformPresentation] 直接返回 NO、菜单静默不弹。

 刻意从 superview 起步而不是用锚点视图自身：避免把锚点塞进导航栏按钮内部影响它的布局。
 实际命中的基本都是 sourceBarItem.qmui_view 的直接 superview（按钮所在的那层容器），
 也即锚点会成为真实 bar button 的兄弟节点、并与它完全重叠。
 */
static UIView *_Nullable QMUIPopupMenuGlassHostForAnchorView(UIView *anchorView) {
    for (UIView *candidate = anchorView.superview; candidate; candidate = candidate.superview) {
        if ([candidate isKindOfClass:UIWindow.class]) break;
        if (QMUIPopupMenuGlassOwnerViewController(candidate)) return candidate;
    }
    return nil;
}

#pragma mark - 锚点

/**
 透明的锚点 control，用于把 QMUI 的「主动 show / hide」桥接到系统菜单上。

 UIControl 只有在子类实现了 contextMenuInteraction:configurationForMenuAtLocation: 时才会创建 contextMenuInteraction，
 再配合 showsMenuAsPrimaryAction，就可以通过 performPrimaryAction 以代码弹出竖向菜单（iOS 17.4+）。
 */
@interface QMUIPopupMenuGlassAnchorControl : UIControl

/**
 是否让系统把菜单与锚点做 iOS 26 的「源按钮形变为菜单」（magic morph）动画。默认 NO。

 仅在锚点挂进业务自己的视图层级（sourceBarItem 场景）时打开：此时锚点与真实 bar button 完全重叠，morph 出来的
 玻璃气泡正好从按钮的位置原地长出来并盖住它，也即 iOS 26 原生导航栏菜单的观感。
 其余场景（sourceView / sourceRect）保持 NO，维持「菜单停靠在源视图下方、不遮挡源视图」的既有观感——
 源视图往往是带文字的筛选按钮，被菜单盖住会让人认不出这个菜单属于哪个入口。

 ⚠️ 两个开关都要打开才有 morph，缺一不可。已在 iOS 27.2 的 UIKitCore 上核对：
 1. 「菜单是否盖住源」由 UIMenuStyle 的 shouldMenuOverlapSourcePreview 决定，它在
    -[UIControl _contextMenuInteraction:styleForMenuWithConfiguration:] 里被赋值为
    「showsMenuFromSource 位 && _UIContextMenuShouldMagicMorphFromControls()」。注意该方法是**直接读 ivar 位域**
    （ubfx w1, w8, #23, #1）而不是发消息，所以重写 getter 无效，只能改 ivar 本身；
 2. 「形变前的形态」来自 contextMenuInteraction:previewForHighlightingMenuWithConfiguration:。
    UIControl 对它的实现是恒返回 nil 的空桩，必须自己给出 preview。

 showsMenuFromSource 是 UIControl 的私有属性，全库只有 _UIButtonCommonInit()、
 -[_UIButtonBarButton initWithVisualProvider:]、-[_UINavigationBarTitleControl initWithFrame:] 三处写入，
 即继承 UIButton 可以免费拿到 YES —— 但那是**无条件**的，没法按场景关掉（上面第 1 条的 ivar 直读决定了这一点），
 会让 sourceView 场景的菜单也盖住源视图，所以这里改为继承 UIControl、只在需要时用私有 setter 打开。
 私有 setter 取不到时 morphsFromSource 会自动回落为 NO，行为退回「菜单在下方」，不会坏掉。
 */
@property(nonatomic, assign) BOOL morphsFromSource;

@property(nonatomic, copy, nullable) UIMenu * _Nullable (^menuProvider)(void);
@property(nonatomic, copy, nullable) void (^willDisplayBlock)(void);
@property(nonatomic, copy, nullable) void (^didDisplayBlock)(void);
@property(nonatomic, copy, nullable) void (^willEndBlock)(void);
@property(nonatomic, copy, nullable) void (^didEndBlock)(void);
@end

@implementation QMUIPopupMenuGlassAnchorControl

- (instancetype)initWithFrame:(CGRect)frame {
    if (self = [super initWithFrame:frame]) {
        self.backgroundColor = UIColor.clearColor;
        if (@available(iOS 16.0, *)) {
            self.contextMenuInteractionEnabled = YES;
            self.showsMenuAsPrimaryAction = YES;
        }
    }
    return self;
}

/// 锚点只是菜单的定位基准与 contextMenuInteraction 的载体，不应该拦截业务的触摸，所以让触摸完全穿透。
/// 实测恒返回 nil 也不影响 performPrimaryAction 以代码弹出菜单。
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    return nil;
}

- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)interaction configurationForMenuAtLocation:(CGPoint)location {
    __weak __typeof(self)weakSelf = self;
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu * _Nullable(NSArray<UIMenuElement *> * _Nonnull suggestedActions) {
        return weakSelf.menuProvider ? weakSelf.menuProvider() : nil;
    }];
}

/// morph 的开关之一：让 UIMenuStyle 的 shouldMenuOverlapSourcePreview 变成 YES，即菜单从源的位置原地长出来。
/// 详见 morphsFromSource 的注释。
- (void)setMorphsFromSource:(BOOL)morphsFromSource {
    SEL selector = QMUIPopupMenuGlassShowsMenuFromSourceSetter();
    if (morphsFromSource && ![self respondsToSelector:selector]) {
        // 私有属性没了就老老实实不做 morph，不要留下「菜单盖住源但没有形变动画」的中间状态
        QMUILogWarn(kQMUIPopupMenuGlassLogName, @"系统不再支持把菜单与源控件关联，本次展示不做 morph");
        morphsFromSource = NO;
    }
    _morphsFromSource = morphsFromSource;
    if ([self respondsToSelector:selector]) {
        ((void (*)(id, SEL, BOOL))objc_msgSend)(self, selector, morphsFromSource);
    }
}

/// morph 的开关之二：系统拿这个 preview 作为「形变前」的形态。UIControl 对该方法的实现是恒返回 nil 的空桩，
/// 所以返回 nil 就是原生默认行为——菜单停靠在锚点下方，源视图原样留在那里。
/// 锚点本身全透明，因此「形变前」的形态是看不见的，视觉上就是玻璃气泡从锚点 frame 原地长大。
- (nullable UITargetedPreview *)contextMenuInteraction:(UIContextMenuInteraction *)interaction previewForHighlightingMenuWithConfiguration:(UIContextMenuConfiguration *)configuration {
    if (!self.morphsFromSource) return nil;
    return [[UITargetedPreview alloc] initWithView:self];
}

/// 与 highlighting 成对处理，避免出现「弹出时 morph、收起时不 morph」的割裂动画。
- (nullable UITargetedPreview *)contextMenuInteraction:(UIContextMenuInteraction *)interaction previewForDismissingMenuWithConfiguration:(UIContextMenuConfiguration *)configuration {
    if (!self.morphsFromSource) return nil;
    return [[UITargetedPreview alloc] initWithView:self];
}

// 刻意不重写 menuAttachmentPointForConfiguration:：锚点的 frame 就是 sourceRect，系统默认的吸附点
// 实测返回的是锚点底边中心再往下 4pt（与 QMUI 的 distanceBetweenSource 语义一致），菜单不会盖住 sourceView，
// 且上下空间不足时由系统自行翻转方向，比我们自己返回中心点更合适。
// morphsFromSource 打开时系统会改为以 morph 的 preview 为基准计算，菜单会盖住源按钮——这正是 morph 的预期观感。

- (void)contextMenuInteraction:(UIContextMenuInteraction *)interaction willDisplayMenuForConfiguration:(UIContextMenuConfiguration *)configuration animator:(id<UIContextMenuInteractionAnimating>)animator {
    if (@available(iOS 16.0, *)) {
        [super contextMenuInteraction:interaction willDisplayMenuForConfiguration:configuration animator:animator];
    }
    if (self.willDisplayBlock) {
        self.willDisplayBlock();
    }
    void (^didDisplayBlock)(void) = self.didDisplayBlock;
    if (didDisplayBlock) {
        if (animator) {
            [animator addCompletion:didDisplayBlock];
        } else {
            didDisplayBlock();
        }
    }
}

- (void)contextMenuInteraction:(UIContextMenuInteraction *)interaction willEndForConfiguration:(UIContextMenuConfiguration *)configuration animator:(id<UIContextMenuInteractionAnimating>)animator {
    if (@available(iOS 16.0, *)) {
        [super contextMenuInteraction:interaction willEndForConfiguration:configuration animator:animator];
    }
    if (self.willEndBlock) {
        self.willEndBlock();
    }
    void (^didEndBlock)(void) = self.didEndBlock;
    if (didEndBlock) {
        if (animator) {
            [animator addCompletion:didEndBlock];
        } else {
            didEndBlock();
        }
    }
}

@end

#pragma mark - 内容宿主

/**
 承载 QMUIPopupMenuView.contentView 的容器，由 UICustomViewMenuElement 的 viewProvider 返回给系统。

 系统的 _UIContextMenuCustomViewCell 会对它加「与 cell bounds 相等」的约束，所以它的高度完全由自身的
 heightConstraint 决定，宽度则由菜单的宽度决定（见上文按菜单维度控制宽度的 hook）。

 contentView 内部（tableView、bottomAccessoryView）依然沿用 QMUIPopupMenuView 的 frame 布局，
 所以这里在 layoutSubviews 里把 contentView 铺满自身，再把内部布局转交回 menuView。
 */
@interface QMUIPopupMenuGlassContentHostView : UIView

@property(nonatomic, weak) QMUIPopupMenuView *menuView;
@property(nonatomic, strong) NSLayoutConstraint *heightConstraint;

/// 系统给出的实际宽度与预估宽度不一致时的回调，用于重新按真实宽度计算高度
@property(nonatomic, copy, nullable) void (^widthDidChangeBlock)(CGFloat width);
@end

@implementation QMUIPopupMenuGlassContentHostView {
    CGFloat _lastLayoutWidth;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (self = [super initWithFrame:frame]) {
        self.translatesAutoresizingMaskIntoConstraints = NO;
        self.backgroundColor = UIColor.clearColor;
        _lastLayoutWidth = -1;
        _heightConstraint = [self.heightAnchor constraintEqualToConstant:0];
        _heightConstraint.active = YES;
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    
    UIView *contentView = self.menuView.contentView;
    if (contentView.superview == self) {
        contentView.frame = self.bounds;
        [self.menuView layoutSubviewsInContentView];
    }
    
    CGFloat width = CGRectGetWidth(self.bounds);
    if (width > 0 && fabs(width - _lastLayoutWidth) > 0.1) {
        _lastLayoutWidth = width;
        if (self.widthDidChangeBlock) {
            self.widthDidChangeBlock(width);
        }
    }
}

@end

#pragma mark - QMUIPopupMenuGlassPresenter

@interface QMUIPopupMenuGlassPresenter ()

@property(nonatomic, weak, nullable) QMUIPopupMenuView *menuView;

/**
 展示期间对 menuView 的强引用，展示结束后置空。

 自绘模式下 menuView 会被自己的 popupWindow 持有（见 -[QMUIPopupContainerView initPopupContainerViewWindowIfNeeded]
 里的 `[self.popupWindow.rootViewController.view addSubview:self]`），所以业务即使不持有 menuView，
 浮层也能活到 hide 为止。玻璃模式下 menuView 没有进入任何视图层级，self.menuView 又是 weak，
 于是「业务只用一个局部变量 show 完就不管」的常见写法（各类 tab 切换、筛选器都是这么写的）会让 menuView
 在 show 之后立刻析构，表现为菜单一闪而过甚至完全不显示，而且 tableView 的 dataSource/delegate
 会变成悬垂指针，系统菜单下一次布局时就会崩溃。这里补回与自绘模式等价的持有，把生命周期对齐。
 */
@property(nonatomic, strong, nullable) QMUIPopupMenuView *retainedMenuView;
@property(nonatomic, assign) BOOL isShowing;
@property(nonatomic, strong, nullable) QMUIPopupMenuGlassAnchorControl *anchorControl;
@property(nonatomic, strong, nullable) QMUIPopupMenuGlassWindow *anchorWindow;
@property(nonatomic, strong, nullable) QMUIPopupMenuGlassContentHostView *hostView;
@property(nonatomic, copy) UIMenuIdentifier menuIdentifier;
@property(nonatomic, copy, nullable) void (^showCompletion)(BOOL finished);
@property(nonatomic, copy, nullable) void (^hideCompletion)(BOOL finished);

/// 本次隐藏是否由用户点击空白区域（或系统自行收起）导致，用于桥接 willHideBlock/didHideBlock 的 hidesByUserTap 参数
@property(nonatomic, assign) BOOL hidesByUserTap;

/// 本次隐藏是否由 hideWithCompletion: 主动发起
@property(nonatomic, assign) BOOL hidingProgrammatically;

/// 已经调用 performPrimaryAction，但系统还没回调 willDisplayMenu
@property(nonatomic, assign) BOOL waitingForDisplay;

/// contentView 被搬走之前，紧挨在它上面的那个兄弟 view（没有则为 nil），归还时据此还原层级
@property(nonatomic, weak, nullable) UIView *siblingViewAboveContentView;

/// 展示时预估的面板宽度，用于在系统没有给出实际宽度之前计算高度
@property(nonatomic, assign) CGFloat measuredWidth;
@end

@implementation QMUIPopupMenuGlassPresenter

+ (BOOL)isSupported {
    // 液态玻璃材质是 iOS 26 才有的，低版本没有以系统菜单作为外壳的必要
    if (@available(iOS 26.0, *)) {
    } else {
        return NO;
    }
    // 以代码弹出竖向菜单依赖 performPrimaryAction，iOS 26 必然满足，这里只是防御
    if (@available(iOS 17.4, *)) {
    } else {
        return NO;
    }
    Class elementClass = QMUIPopupMenuGlassCustomViewMenuElementClass();
    return elementClass && [elementClass respondsToSelector:QMUIPopupMenuGlassElementWithViewProviderSelector()];
}

- (instancetype)initWithMenuView:(QMUIPopupMenuView *)menuView {
    if (self = [super init]) {
        _menuView = menuView;
        _menuIdentifier = [NSString stringWithFormat:@"com.qmui.popupMenuView.glass.%@", NSUUID.UUID.UUIDString];
    }
    return self;
}

- (void)dealloc {
    // 保证 contentView 一定会回到 menuView 上，否则降级路径或二次展示时内容会丢失
    [self restoreContentView];
    [self teardownAnchor];
    QMUIPopupMenuGlassWidthByIdentifier()[_menuIdentifier] = nil;
}

#pragma mark - 展示与隐藏

- (BOOL)showWithCompletion:(void (^)(BOOL))completion {
    QMUIPopupMenuView *menuView = self.menuView;
    if (!menuView) return NO;
    
    if (self.isShowing || self.waitingForDisplay) {
        // 已经在显示（或正在弹出）时重复调用 show，视为无需处理
        if (completion) completion(YES);
        return YES;
    }
    
    UIWindow *sourceWindow = [self sourceWindow];
    UIWindowScene *windowScene = sourceWindow.windowScene ?: QMUIHelper.qmui_activeWindowScene;
    if (!sourceWindow || !windowScene) {
        QMUILogWarn(kQMUIPopupMenuGlassLogName, @"找不到用于承载系统菜单的 window，本次展示回退到自绘模式");
        return NO;
    }
    
    [self prepareContentHostView];
    
    CGSize panelSize = [self panelSizeWithFixedWidth:0 inWindow:sourceWindow];
    self.measuredWidth = panelSize.width;
    [self registerMenuWidth:panelSize.width];
    self.hostView.heightConstraint.constant = panelSize.height;
    
    UIView *barItemHostView = [self hostViewInBusinessHierarchyForSourceBarItem];
    UIView *anchorContainerView = barItemHostView ?: [self setupAnchorWindowForSourceWindow:sourceWindow inScene:windowScene];
    QMUIPopupMenuGlassAnchorControl *anchorControl = [self generateAnchorControlIfNeeded];
    anchorControl.morphsFromSource = barItemHostView != nil;
    anchorControl.frame = [self anchorFrameInContainerView:anchorContainerView sourceWindow:sourceWindow];
    [anchorContainerView addSubview:anchorControl];
    
    self.showCompletion = completion;
    self.waitingForDisplay = YES;
    // 从这一刻起接管 menuView 的生命周期，直到 handleMenuDidEnd / handleDisplayFailure 为止，
    // 对齐自绘模式下 popupWindow 对 menuView 的持有，见 retainedMenuView 的注释
    self.retainedMenuView = menuView;
    
    if (@available(iOS 17.4, *)) {
        [anchorControl performPrimaryAction];
    } else {
        [self handleDisplayFailure];
        return NO;
    }
    
    // 兜底：系统最终没有把菜单显示出来时（例如私有 API 在新系统上失效），把现场恢复干净
    __weak __typeof(self)weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kQMUIPopupMenuGlassDisplayTimeout * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (weakSelf.waitingForDisplay) {
            [weakSelf handleDisplayFailure];
        }
    });
    
    return YES;
}

- (void)hideWithCompletion:(void (^)(BOOL))completion {
    if (!self.isShowing) {
        if (completion) completion(YES);
        return;
    }
    self.hideCompletion = completion;
    self.hidingProgrammatically = YES;
    if (@available(iOS 16.0, *)) {
        [self.anchorControl.contextMenuInteraction dismissMenu];
    }
}

- (void)updatePanelSize {
    if (!self.isShowing) return;
    UIWindow *window = [self sourceWindow] ?: self.anchorWindow;
    if (!window) return;
    
    // 宽度在展示过程中无法再改变：实测 updateVisibleMenuWithBlock: 不会重新走 _newListViewWithMenu:position:，
    // 菜单宽度依然是首次弹出时的那个值，所以这里按当前的真实宽度算高度，内容变宽只会表现为截断
    CGFloat width = CGRectGetWidth(self.hostView.bounds) > 0 ? CGRectGetWidth(self.hostView.bounds) : self.measuredWidth;
    CGSize panelSize = [self panelSizeWithFixedWidth:width inWindow:window];
    BOOL heightChanged = fabs(self.hostView.heightConstraint.constant - panelSize.height) > 0.1;
    if (heightChanged) {
        self.hostView.heightConstraint.constant = panelSize.height;
    }
    // 高度没变也可能只是 item 的内容变了，所以无论如何都重新布局一次 contentView 内部
    [self.hostView setNeedsLayout];
    
    if (heightChanged) {
        // 实测只改高度约束，系统菜单不会跟着变：cell 的 contentView 上有一条「= 构建菜单那一刻的高度」的约束，
        // 必须通过公开的 updateVisibleMenuWithBlock: 重新给一个菜单，系统才会重新构建 cell 并按新约束测量
        __weak __typeof(self)weakSelf = self;
        [self.anchorControl.contextMenuInteraction updateVisibleMenuWithBlock:^UIMenu * _Nonnull(UIMenu * _Nonnull visibleMenu) {
            return [weakSelf generateMenu] ?: visibleMenu;
        }];
    }
}

#pragma mark - 系统菜单的回调

- (void)handleMenuWillDisplay {
    self.waitingForDisplay = NO;
    self.isShowing = YES;
    QMUIPopupMenuView *menuView = self.menuView;
    // 玻璃模式下动画由系统负责，无法关闭，所以 animated 恒为 YES
    if (menuView.willShowBlock) {
        menuView.willShowBlock(YES);
    }
}

- (void)handleMenuDidDisplay {
    void (^showCompletion)(BOOL finished) = self.showCompletion;
    self.showCompletion = nil;
    if (showCompletion) {
        showCompletion(YES);
    }
}

- (void)handleMenuWillEnd {
    // 不是由 hideWithCompletion: 发起的收起，就意味着是用户点击空白区域（或系统自行收起，例如旋转）导致的
    self.hidesByUserTap = !self.hidingProgrammatically;
    QMUIPopupMenuView *menuView = self.menuView;
    if (menuView.willHideBlock) {
        menuView.willHideBlock(self.hidesByUserTap, YES);
    }
}

- (void)handleMenuDidEnd {
    self.isShowing = NO;
    self.waitingForDisplay = NO;
    
    QMUIPopupMenuView *menuView = self.menuView;
    BOOL hidesByUserTap = self.hidesByUserTap;
    void (^hideCompletion)(BOOL finished) = self.hideCompletion;
    self.hideCompletion = nil;
    self.showCompletion = nil;
    self.hidingProgrammatically = NO;
    self.hidesByUserTap = NO;
    
    [self restoreContentView];
    [self teardownAnchor];
    [self registerMenuWidth:0];
    
    if (hideCompletion) {
        hideCompletion(YES);
    }
    if (menuView.didHideBlock) {
        menuView.didHideBlock(hidesByUserTap);
    }
    [self releaseRetainedMenuViewDeferred];
}

/**
 交还 menuView 的生命周期。

 必须延迟到下一个 runloop：menuView 持有 presenter（glassPresenter 是它的 strong 属性），
 如果 retainedMenuView 是最后一个强引用，在 presenter 自己的方法栈里同步释放会把 self 一起析构，
 回到调用栈后就是 use-after-free。
 */
- (void)releaseRetainedMenuViewDeferred {
    if (!self.retainedMenuView) return;
    __block QMUIPopupMenuView *menuView = self.retainedMenuView;
    self.retainedMenuView = nil;
    dispatch_async(dispatch_get_main_queue(), ^{
        menuView = nil;
    });
}

/// 调用了 performPrimaryAction 但系统始终没有显示菜单，此时把被搬走的 contentView 还回去，并让 menuView 回到自绘模式
- (void)handleDisplayFailure {
    if (!self.waitingForDisplay) return;
    self.waitingForDisplay = NO;
    self.isShowing = NO;
    
    void (^showCompletion)(BOOL finished) = self.showCompletion;
    self.showCompletion = nil;
    
    [self restoreContentView];
    [self teardownAnchor];
    [self registerMenuWidth:0];
    
    QMUILogWarn(kQMUIPopupMenuGlassLogName, @"系统没有把菜单显示出来，液态玻璃模式本次展示失败，请改用自绘模式（usesLiquidGlass = NO）");
    [self.menuView handleGlassPresentationFailure];
    
    if (showCompletion) {
        showCompletion(NO);
    }
    [self releaseRetainedMenuViewDeferred];
}

#pragma mark - 菜单与锚点

/**
 sourceBarItem 场景下，锚点应该被添加到的业务视图层级内的宿主 view；其余场景返回 nil，由调用方回退到独立的锚点 window。

 之所以要挂进业务自己的视图层级而不是独立的锚点 window：只有锚点与源按钮同处一个层级且完全重叠，系统才会把菜单
 与导航栏按钮关联起来，呈现 iOS 26 那种「源按钮形变为菜单」的 morph 效果（另一半前置条件见
 QMUIPopupMenuGlassAnchorControl 的注释）。锚点挂在独立 window 上时系统无从关联，只会在对应位置凭空弹出一个
 菜单，源按钮依旧原样停在导航栏上。

 其余场景（sourceView / sourceRect）维持原有的独立 window，不侵入业务层级。
 */
- (nullable UIView *)hostViewInBusinessHierarchyForSourceBarItem {
    UIView *barItemView = self.menuView.sourceBarItem.qmui_view;
    if (!barItemView.window) return nil;
    return QMUIPopupMenuGlassHostForAnchorView(barItemView);
}

/// 把 sourceRect 换算到锚点容器的坐标系内。容器可能在业务 window 里，也可能在独立的锚点 window 里，故要跨 window 转换一次。
- (CGRect)anchorFrameInContainerView:(UIView *)containerView sourceWindow:(UIWindow *)sourceWindow {
    CGRect rectInSourceWindow = [self sourceRectInWindow:sourceWindow];
    UIWindow *containerWindow = containerView.window ?: sourceWindow;
    CGRect rectInContainerWindow = [containerWindow convertRect:rectInSourceWindow fromWindow:sourceWindow];
    return [containerView convertRect:rectInContainerWindow fromView:containerWindow];
}

/// 创建（或复用）承载锚点的透明 window，返回锚点应该被添加到的容器 view
- (UIView *)setupAnchorWindowForSourceWindow:(UIWindow *)sourceWindow inScene:(UIWindowScene *)windowScene {
    if (!self.anchorWindow) {
        QMUIPopupMenuGlassWindow *window = [[QMUIPopupMenuGlassWindow alloc] init];
        window.windowScene = windowScene;// UIScene 生命周期下，未关联 windowScene 的 window 无法显示
        window.qmui_capturesStatusBarAppearance = NO;
        window.backgroundColor = UIColorClear;
        window.windowLevel = UIWindowLevelQMUIAlertView;
        QMUIPopupMenuGlassAnchorViewController *viewController = [[QMUIPopupMenuGlassAnchorViewController alloc] init];
        // 与业务所在 window 保持一致的旋转支持，避免这个浮在上面的 window 把 App 的旋转方向带偏
        viewController.supportedOrientationMask = sourceWindow.rootViewController.supportedInterfaceOrientations;
        window.rootViewController = viewController;// 利用 rootViewController 来管理横竖屏
        self.anchorWindow = window;
    }
    // 只需要可见即可，不必 makeKeyAndVisible，从而不影响业务的 keyWindow
    self.anchorWindow.hidden = NO;
    [self.anchorWindow layoutIfNeeded];
    return self.anchorWindow.rootViewController.view;
}

- (void)teardownAnchor {
    [_anchorControl removeFromSuperview];
    if (_anchorWindow) {
        // 主动置空 rootViewController，才能令 window 立即释放，参考 QMUIPopupContainerView 的做法
        _anchorWindow.rootViewController = nil;
        _anchorWindow.hidden = YES;
        _anchorWindow = nil;
    }
}

- (QMUIPopupMenuGlassAnchorControl *)generateAnchorControlIfNeeded {
    if (self.anchorControl) return self.anchorControl;
    
    __weak __typeof(self)weakSelf = self;
    QMUIPopupMenuGlassAnchorControl *anchorControl = [[QMUIPopupMenuGlassAnchorControl alloc] init];
    anchorControl.menuProvider = ^UIMenu * _Nullable{
        return [weakSelf generateMenu];
    };
    anchorControl.willDisplayBlock = ^{
        [weakSelf handleMenuWillDisplay];
    };
    anchorControl.didDisplayBlock = ^{
        [weakSelf handleMenuDidDisplay];
    };
    anchorControl.willEndBlock = ^{
        [weakSelf handleMenuWillEnd];
    };
    anchorControl.didEndBlock = ^{
        [weakSelf handleMenuDidEnd];
    };
    self.anchorControl = anchorControl;
    return anchorControl;
}

- (nullable UIMenu *)generateMenu {
    Class elementClass = QMUIPopupMenuGlassCustomViewMenuElementClass();
    SEL selector = QMUIPopupMenuGlassElementWithViewProviderSelector();
    if (![elementClass respondsToSelector:selector]) return nil;
    
    __weak __typeof(self)weakSelf = self;
    UIView * (^viewProvider)(id element) = ^UIView *(id element) {
        return [weakSelf contentHostViewForMenu];
    };
    id element = ((id (*)(id, SEL, id))objc_msgSend)(elementClass, selector, viewProvider);
    if (![element isKindOfClass:UIMenuElement.class]) return nil;
    
    // 刻意不设置 primaryActionHandler：一旦设置，系统会把整块面板当成一行来处理（_canBeHighlighted 为 YES），
    // 面板内部的 itemView 就取不到触摸了。
    // 也刻意不设置 menuElementRepresentation：私有类取不到时上层已经在 showWithAnimated: 阶段就回退到自绘模式了，
    // 这里再给一个兜底的普通菜单项反而会让 QMUI 的 item（自定义 itemView、勾选、分段…）失真。
    return [UIMenu menuWithTitle:@"" image:nil identifier:self.menuIdentifier options:0 children:@[element]];
}

- (UIView *)contentHostViewForMenu {
    [self prepareContentHostView];
    QMUIPopupMenuGlassContentHostView *hostView = self.hostView;
    // viewProvider 可能被多次调用，每次都要保证宿主容器处于「没有父节点」的状态，交给系统重新挂载
    if (hostView.superview) {
        [hostView removeFromSuperview];
    }
    return hostView;
}

#pragma mark - contentView 的搬运

- (void)prepareContentHostView {
    QMUIPopupMenuView *menuView = self.menuView;
    if (!menuView) return;
    
    if (!self.hostView) {
        __weak __typeof(self)weakSelf = self;
        QMUIPopupMenuGlassContentHostView *hostView = [[QMUIPopupMenuGlassContentHostView alloc] init];
        hostView.menuView = menuView;
        hostView.widthDidChangeBlock = ^(CGFloat width) {
            // 不在 layoutSubviews 的调用栈里直接改约束，避免与系统菜单的布局互相触发
            dispatch_async(dispatch_get_main_queue(), ^{
                [weakSelf handleHostViewWidthDidChange:width];
            });
        };
        self.hostView = hostView;
    }
    
    UIView *contentView = menuView.contentView;
    if (contentView.superview == self.hostView) return;
    
    // 记录「紧挨在 contentView 上面的那个兄弟 view」，归还时据此还原层级。
    // 刻意不记录 subviews 里的下标：QMUIPopupContainerView 的背景与边框是直接加在 self.layer 上的 CAShapeLayer 而非 UIView，
    // 用 insertSubview:atIndex: 还原会把 contentView.layer 插到那些 CAShapeLayer 的下面，表现为菜单内容被背景整个盖住。
    NSUInteger indexInMenuView = contentView.superview == menuView ? [menuView.subviews indexOfObject:contentView] : NSNotFound;
    self.siblingViewAboveContentView = (indexInMenuView != NSNotFound && indexInMenuView + 1 < menuView.subviews.count) ? menuView.subviews[indexInMenuView + 1] : nil;
    // 圆角交给系统的玻璃外壳负责，否则会出现双层圆角。归还 contentView 后 menuView 的 layoutSubviews 会自行把圆角改回来
    contentView.layer.cornerRadius = 0;
    [contentView removeFromSuperview];
    [self.hostView addSubview:contentView];
}

- (void)restoreContentView {
    QMUIPopupMenuView *menuView = self.menuView;
    if (!menuView) return;
    
    UIView *contentView = menuView.contentView;
    if (contentView.superview != self.hostView) return;
    
    [contentView removeFromSuperview];
    UIView *siblingView = self.siblingViewAboveContentView;
    if (siblingView.superview == menuView) {
        [menuView insertSubview:contentView belowSubview:siblingView];
    } else {
        // 搬走之前 contentView 就是最上面的 subview（QMUIPopupContainerView 的默认情况），直接加回最上面即可
        [menuView addSubview:contentView];
    }
    self.siblingViewAboveContentView = nil;
    [menuView setNeedsLayout];
}

- (void)handleHostViewWidthDidChange:(CGFloat)width {
    if (!self.isShowing && !self.waitingForDisplay) return;
    if (width <= 0 || fabs(width - self.measuredWidth) < 0.1) return;
    
    // 走到这里说明宽度 hook 没有生效（宽度由系统决定），需要按真实宽度重新算一次高度
    UIWindow *window = [self sourceWindow] ?: self.anchorWindow;
    if (!window) return;
    
    self.measuredWidth = width;
    CGSize panelSize = [self panelSizeWithFixedWidth:width inWindow:window];
    if (fabs(self.hostView.heightConstraint.constant - panelSize.height) > 0.1) {
        self.hostView.heightConstraint.constant = panelSize.height;
    }
    // sizeThatFitsInContentView: 会改写 tableView.frame，所以无论高度有没有变都要重新布局一次把它改回来
    [self.hostView setNeedsLayout];
}

#pragma mark - 尺寸与位置

/**
 计算面板的大小。

 @param fixedWidth 大于 0 表示宽度已经确定（系统菜单已经给出了实际宽度），此时只需要按这个宽度算高度
 @param window 承载系统菜单的 window，用于得到屏幕可用空间
 */
- (CGSize)panelSizeWithFixedWidth:(CGFloat)fixedWidth inWindow:(UIWindow *)window {
    QMUIPopupMenuView *menuView = self.menuView;
    if (!menuView) return CGSizeZero;
    
    UIEdgeInsets safetyMargins = menuView.safetyMarginsOfSuperview;
    UIEdgeInsets safeAreaInsets = window.safeAreaInsets;
    CGFloat maximumWidth = CGRectGetWidth(window.bounds) - UIEdgeInsetsGetHorizontalValue(safetyMargins) - UIEdgeInsetsGetHorizontalValue(safeAreaInsets);
    maximumWidth = MIN(menuView.maximumWidth, MAX(maximumWidth, 0));
    if (fixedWidth > 0) {
        maximumWidth = fixedWidth;
    }
    // 系统菜单的位置由系统决定，这里只能用整个屏幕的可用空间来夹取高度，避免内容过长时面板溢出屏幕
    CGFloat maximumHeight = CGRectGetHeight(window.bounds) - UIEdgeInsetsGetVerticalValue(safetyMargins) - UIEdgeInsetsGetVerticalValue(safeAreaInsets);
    maximumHeight = MIN(menuView.maximumHeight, MAX(maximumHeight, 0));
    
    CGSize limitSize = CGSizeMake(maximumWidth, CGFLOAT_MAX);
    CGSize contentSize = menuView.contentViewSizeThatFitsBlock ? menuView.contentViewSizeThatFitsBlock(limitSize) : [menuView sizeThatFitsInContentView:limitSize];
    
    CGFloat width = fixedWidth > 0 ? fixedWidth : MIN(MAX(contentSize.width, menuView.minimumWidth), maximumWidth);
    CGFloat height = MIN(MAX(contentSize.height, menuView.minimumHeight), maximumHeight);
    return CGSizeMake(flat(width), flat(height));
}

/// sourceView / sourceBarItem / sourceRect 所在的 window，也即用于计算屏幕可用空间的参照
- (nullable UIWindow *)sourceWindow {
    QMUIPopupMenuView *menuView = self.menuView;
    UIView *barItemView = menuView.sourceBarItem.qmui_view;
    if (barItemView.window) return barItemView.window;
    if (menuView.sourceView.window) return menuView.sourceView.window;
    return QMUIHelper.qmui_keyWindow;
}

/// 锚点的 frame，也即 QMUI 语义里的 sourceRect，统一转换到 window 坐标系内
- (CGRect)sourceRectInWindow:(UIWindow *)window {
    QMUIPopupMenuView *menuView = self.menuView;
    UIView *barItemView = menuView.sourceBarItem.qmui_view;
    if (barItemView.window) {
        return [barItemView qmui_convertRect:barItemView.bounds toView:window];
    }
    UIView *sourceView = menuView.sourceView;
    if (sourceView.window) {
        return [sourceView qmui_convertRect:sourceView.bounds toView:window];
    }
    // 文档要求 window 模式下业务给出的 sourceRect 就处于 window 坐标系内
    return menuView.sourceRect;
}

- (void)registerMenuWidth:(CGFloat)width {
    if (width > 0) {
        QMUIPopupMenuGlassSetupWidthHookIfNeeded();
        QMUIPopupMenuGlassWidthByIdentifier()[self.menuIdentifier] = @(width);
    } else {
        QMUIPopupMenuGlassWidthByIdentifier()[self.menuIdentifier] = nil;
    }
}

@end
