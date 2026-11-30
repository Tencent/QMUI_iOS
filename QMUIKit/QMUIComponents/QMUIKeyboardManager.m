/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  QMUIKeyboardManager.m
//  qmui
//
//  Created by QMUI Team on 2017/3/23.
//

#import "QMUIKeyboardManager.h"
#import "QMUICore.h"
#import "QMUILog.h"
#import "QMUIAppearance.h"
#import "QMUIMultipleDelegates.h"
#import "NSArray+QMUI.h"
#import "UIView+QMUI.h"
#import "UIViewController+QMUI.h"

@interface QMUIKeyboardManager ()

@property(nonatomic, strong) NSMutableArray <NSValue *> *targetResponderValues;

@property(nonatomic, weak) UIResponder *currentResponder;

@property(nonatomic, assign) BOOL debug;

@end

@interface UIResponder ()

/// 系统自己的isFirstResponder有延迟，这里手动记录UIResponder是否isFirstResponder，QMUIKeyboardManager内部自己使用
@property(nonatomic, assign) BOOL qmuikbm_isFirstResponder;
@property(nonatomic, strong, readwrite) QMUIKeyboardManager *qmui_keyboardManager;
- (void)qmuikbm_initKeyboardManagerIfNeeded;
@end

@interface UIView (QMUIKeyboardManager)
- (NSArray<UIView *> *)qmuikbm_subviewsClassMatched:(NSString *)className;
- (UIView *)qmuikbm_subviewClassFirstMatched:(NSString *)className;
@end

@implementation UIView (QMUIKeyboardManager)
- (NSArray<UIView *> *)qmuikbm_subviewsClassMatched:(NSString *)className {
    return [self.subviews qmui_filterWithBlock:^BOOL(__kindof UIView * _Nonnull item) {
        return [NSStringFromClass(item.class) isEqualToString:className];
    }];
}
- (UIView *)qmuikbm_subviewClassFirstMatched:(NSString *)className {
    return [self.subviews qmui_firstMatchWithBlock:^BOOL(__kindof UIView * _Nonnull item) {
        return [NSStringFromClass(item.class) isEqualToString:className];
    }];
}
@end

typedef NS_ENUM(NSUInteger, QMUIKeyboardEvent) {
    QMUIKeyboardEventWillShow,
    QMUIKeyboardEventDidShow,
    QMUIKeyboardEventWillHide,
    QMUIKeyboardEventDidHide,
    QMUIKeyboardEventWillChange,
    QMUIKeyboardEventDidChange,
};

@interface QMUIKeyboardUserInfo ()

@property(nonatomic, weak, readwrite) QMUIKeyboardManager *keyboardManager;
@property(nonatomic, strong, readwrite) NSNotification *notification;
@property(nonatomic, assign, readonly) QMUIKeyboardEvent event;
@property(nonatomic, weak, readwrite) UIResponder *targetResponder;
@property(nonatomic, assign) BOOL isTargetResponderFocused;
@end

@implementation QMUIKeyboardUserInfo

- (instancetype)initWithNotification:(NSNotification *)notification keyboardManager:(QMUIKeyboardManager *)keyboardManager event:(QMUIKeyboardEvent)event {
    if (self = [super init]) {
        _keyboardManager = keyboardManager;
        _notification = notification;
        if (notification.userInfo) {
            _animationDuration = [[notification.userInfo objectForKey:UIKeyboardAnimationDurationUserInfoKey] doubleValue];
            _animationCurve = (UIViewAnimationCurve)[[notification.userInfo objectForKey:UIKeyboardAnimationCurveUserInfoKey] integerValue];
            _animationOptions = self.animationCurve<<16;
            _event = event;
            
            if (!QMUIKeyboardManager.floatingKeyboard) {
                CGRect beginFrame = [[notification.userInfo objectForKey:UIKeyboardFrameBeginUserInfoKey] CGRectValue];
                CGRect endFrame = [[notification.userInfo objectForKey:UIKeyboardFrameEndUserInfoKey] CGRectValue];
                
                // iOS 13 分屏键盘 x 不是 0，不知道是系统 BUG 还是故意这样，先这样保护，再观察一下后面的 beta 版本
                if (IS_SPLIT_SCREEN_IPAD && beginFrame.origin.x > 0) {
                    beginFrame.origin.x = 0;
                }
                if (IS_SPLIT_SCREEN_IPAD && endFrame.origin.x > 0) {
                    endFrame.origin.x = 0;
                }
                
                _beginFrame = beginFrame;
                _endFrame = endFrame;
            }
        }
    }
    return self;
}

- (NSString *)description {
    NSString *result = [super description];
    NSString *event = @[@"WillShow", @"DidShow", @"WillHide", @"DidHide", @"WillChange", @"DidChange"][self.event];
    return [NSString stringWithFormat:@"%@, %@, duration: %.2f, curve: %@, options: %@, begin: %@, end: %@", result, event, self.animationDuration, @(self.animationCurve), @(self.animationOptions), NSStringFromCGRect(self.beginFrame), NSStringFromCGRect(self.endFrame)];
}

- (void)setTargetResponder:(UIResponder *)targetResponder {
    _targetResponder = targetResponder;
    self.isTargetResponderFocused = targetResponder && targetResponder.qmuikbm_isFirstResponder;
}

- (BOOL)isExtensionInput {
    UITextInputMode *mode = self.targetResponder.textInputMode;
    if ([NSStringFromClass(mode.class) containsString:@"ExtensionInputMode"]) {
        return YES;
    }
    return NO;
}

- (CGFloat)heightInView:(UIView *)view {
    return [self heightInView:view shouldConsiderSafeAreaInsets:YES];
}

- (CGFloat)heightInView:(UIView *)view shouldConsiderSafeAreaInsets:(BOOL)shouldConsiderSafeAreaInsets {
    if (!view) {
        return CGRectGetHeight(_endFrame);
    }
    CGFloat minHeight = 0;
    if (self.isTargetResponderFocused && shouldConsiderSafeAreaInsets) {
        // 对应 performInView 里的 showBlock 分支，代表键盘正在显示，此时如果是外接键盘或浮动键盘等场景，最小的高度也应该是安全区域的高度，否则直接使用 heightInView 的返回值容易使输入框贴着屏幕底边缘，大部分情况下这是不符合预期的
        minHeight = view.safeAreaInsets.bottom;
    }
    if (QMUIKeyboardManager.floatingKeyboard) return minHeight;
    
    CGRect keyboardRect = _endFrame;

    keyboardRect = [QMUIKeyboardManager convertKeyboardRect:keyboardRect toView:view];
    CGRect visibleRect = CGRectIntersection(view.bounds, keyboardRect);
    if (!CGRectIsValidated(visibleRect)) {
        return minHeight;
    }
    CGFloat height = CGRectGetHeight(visibleRect);
    height = MAX(height, minHeight);
    return height;
}

// 判断本次事件是否为键盘离开屏幕。
// 例如 pop 返回时，系统发出键盘收起通知的瞬间上一页的输入框仍是 firstResponder，仅凭 isTargetResponderFocused 会把收起误判为显示，
// 导致 VC 残留 qmui_keyboardVisible = YES、qmui_keyboardHeightInView = 安全区高度。
- (BOOL)isKeyboardLeavingScreenInView:(UIView *)view {
    // 浮动键盘的通知不带 frame，无法据此判断，维持原逻辑
    if (QMUIKeyboardManager.floatingKeyboard) return NO;
    if (self.event == QMUIKeyboardEventWillHide || self.event == QMUIKeyboardEventDidHide) return YES;
    if (CGRectIsEmpty(_endFrame)) return NO;
    // 与屏幕（而非 view）比较，避免台前调度下键盘在屏幕内但不与 App 重叠时被误判为收起
    UIScreen *screen = view.window.windowScene.screen ?: UIScreen.mainScreen;
    return CGRectIsEmpty(CGRectIntersection(screen.bounds, _endFrame));
}

- (void)performInView:(__kindof UIView *)view animated:(BOOL)animated showBlock:(void (^)(__kindof UIView * _Nonnull, QMUIKeyboardUserInfo * _Nonnull, CGFloat))showBlock hideBlock:(void (^)(__kindof UIView * _Nonnull, QMUIKeyboardUserInfo * _Nonnull, CGFloat))hideBlock {
    if (!showBlock && !hideBlock) return;
    BOOL isLeaving = [self isKeyboardLeavingScreenInView:view];
    CGFloat height = [self heightInView:view shouldConsiderSafeAreaInsets:!isLeaving];
    if (self.isTargetResponderFocused && !isLeaving) {
        [UIView qmui_animateWithAnimated:animated duration:self.animationDuration delay:0 options:self.animationOptions animations:^{
            if (showBlock) {
                showBlock(view, self, height);
            }
        } completion:nil];
    } else {
        [UIView qmui_animateWithAnimated:animated duration:self.animationDuration delay:0 options:self.animationOptions animations:^{
            if (hideBlock) {
                hideBlock(view, self, height);
            }
        } completion:nil];
    }
}

@end


/**
 1. 系统键盘app启动第一次使用键盘的时候，会调用两轮键盘通知事件，之后就只会调用一次。而搜狗等第三方输入法的键盘，目前发现每次都会调用三次键盘通知事件。总之，键盘的通知事件是不确定的。

 2. 搜狗键盘可以修改键盘的高度，在修改键盘高度之后，会调用键盘的keyboardWillChangeFrameNotification和keyboardWillShowNotification通知。

 3. 如果从一个聚焦的输入框直接聚焦到另一个输入框，会调用前一个输入框的keyboardWillChangeFrameNotification，在调用后一个输入框的keyboardWillChangeFrameNotification，最后调用后一个输入框的keyboardWillShowNotification（如果此时是浮动键盘，那么后一个输入框的keyboardWillShowNotification不会被调用；）。

 4. iPad可以变成浮动键盘，固定->浮动：会调用keyboardWillChangeFrameNotification和keyboardWillHideNotification；浮动->固定：会调用keyboardWillChangeFrameNotification和keyboardWillShowNotification；浮动键盘在移动的时候只会调用keyboardWillChangeFrameNotification通知，并且endFrame为zero，fromFrame不为zero，而是移动前键盘的frame。浮动键盘在聚焦和失焦的时候只会调用keyboardWillChangeFrameNotification，不会调用show和hide的notification。

 5. iPad可以拆分为左右的小键盘，小键盘的通知具体基本跟浮动键盘一样。

 6. iPad可以外接键盘，外接键盘之后屏幕上就没有虚拟键盘了，但是当我们输入文字的时候，发现底部还是有一条灰色的候选词，条东西也是键盘，它也会触发跟虚拟键盘一样的通知事件。如果点击这条候选词右边的向下箭头，则可以完全隐藏虚拟键盘，这个时候如果失焦再聚焦发现还是没有这条候选词，也就是键盘完全不出来了，如果输入文字，候选词才会重新出来。总结来说就是这条候选词是可以关闭的，关闭之后只有当下次输入才会重新出现。（聚焦和失焦都只调用keyboardWillChangeFrameNotification和keyboardWillHideNotification通知，而且frame始终不变，都是在屏幕下面）

 7. iOS8 hide 之后高度变成0了，keyboardWillHideNotification还是正常的，所以建议不要使用键盘高度来做动画，而是用键盘的y值；在show和hide的时候endFrame会出现一些奇怪的中间值，但最终值是对的；两个输入框切换聚焦，iOS8不会触发任何键盘通知；iOS8的浮动切换正常；

 8. iOS8在 固定->浮动 的过程中，后面的keyboardWillChangeFrameNotification和keyboardWillHideNotification里面的endFrame是正确的，而iOS10和iOS9是错的，iOS9的y值是键盘的MaxY，而iOS10的y值是隐藏状态下的y，也就是屏幕高度。所以iOS9和iOS10需要在keyboardDidChangeFrameNotification里面重新刷新一下。
 */
@implementation QMUIKeyboardManager

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        if (@available(iOS 16.0, *)) {
            [self hookForRemoteKeyboardWindow];
        }
    });
}

+ (instancetype)appearance {
    return [QMUIAppearance appearanceForClass:self];
}

- (instancetype)init {
    NSAssert(NO, @"请使用initWithDelegate:初始化");
    BeginIgnoreClangWarning(-Wnonnull)
    return [self initWithDelegate:nil];
    EndIgnoreClangWarning
}

- (instancetype)initWithCoder:(NSCoder *)coder {
    NSAssert(NO, @"请使用initWithDelegate:初始化");
    BeginIgnoreClangWarning(-Wnonnull)
    return [self initWithDelegate:nil];
    EndIgnoreClangWarning
}

- (instancetype)initWithDelegate:(id <QMUIKeyboardManagerDelegate>)delegate {
    if (self = [super init]) {
        _debug = NO;
        _delegate = delegate;
        _delegateEnabled = YES;
        _targetResponderValues = [[NSMutableArray alloc] init];
        [self addKeyboardNotification];
        [self qmui_applyAppearance];
        [QMUIKeyboardManager hookForFloatingKeyboard];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (BOOL)addTargetResponder:(UIResponder *)targetResponder {
    if (!targetResponder || ![targetResponder isKindOfClass:[UIResponder class]]) {
        return NO;
    }
    targetResponder.qmui_keyboardManager = self;
    [self.targetResponderValues addObject:[self packageTargetResponder:targetResponder]];
    return YES;
}

- (NSArray<UIResponder *> *)allTargetResponders {
    NSMutableArray *targetResponders = nil;
    for (int i = 0; i < self.targetResponderValues.count; i++) {
        if (!targetResponders) {
            targetResponders = [[NSMutableArray alloc] init];
        }
        id unPackageValue = [self unPackageTargetResponder:self.targetResponderValues[i]];
        if (unPackageValue && [unPackageValue isKindOfClass:[UIResponder class]]) {
            [targetResponders addObject:(UIResponder *)unPackageValue];
        }
    }
    return [targetResponders copy];
}

- (BOOL)removeTargetResponder:(UIResponder *)targetResponder {
    if (targetResponder && [self.targetResponderValues containsObject:[self packageTargetResponder:targetResponder]]) {
        [self.targetResponderValues removeObject:[self packageTargetResponder:targetResponder]];
        return YES;
    }
    return NO;
}

- (NSValue *)packageTargetResponder:(UIResponder *)targetResponder {
    if (![targetResponder isKindOfClass:[UIResponder class]]) {
        return nil;
    }
    return [NSValue valueWithNonretainedObject:targetResponder];
}

- (UIResponder *)unPackageTargetResponder:(NSValue *)value {
    if (!value) {
        return nil;
    }
    id unPackageValue = [value nonretainedObjectValue];
    if (![unPackageValue isKindOfClass:[UIResponder class]]) {
        return nil;
    }
    return (UIResponder *)unPackageValue;
}

#pragma mark - Notification

- (void)addKeyboardNotification {
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardWillShowNotification:) name:UIKeyboardWillShowNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardDidShowNotification:) name:UIKeyboardDidShowNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardWillHideNotification:) name:UIKeyboardWillHideNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardDidHideNotification:) name:UIKeyboardDidHideNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardWillChangeFrameNotification:) name:UIKeyboardWillChangeFrameNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardDidChangeFrameNotification:) name:UIKeyboardDidChangeFrameNotification object:nil];
}

- (BOOL)isAppActive {
    if (self.ignoreApplicationState) {
        return YES;
    }
    if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) {
        return YES;
    }
    return NO;
}

- (BOOL)isLocalKeyboard:(NSNotification *)notification {
    if ([[notification.userInfo valueForKey:UIKeyboardIsLocalUserInfoKey] boolValue]) {
        return YES;
    }
    if (IS_SPLIT_SCREEN_IPAD) {
        return YES;
    }
    return NO;
}

- (void)keyboardWillShowNotification:(NSNotification *)notification {
    if (![self isAppActive] || ![self isLocalKeyboard:notification]) {
        QMUILog(NSStringFromClass(self.class), @"app is not active");
        return;
    }
    
    if (![self shouldReceiveShowNotification]) {
        return;
    }
    
    QMUIKeyboardUserInfo *userInfo = [[QMUIKeyboardUserInfo alloc] initWithNotification:notification keyboardManager:self event:QMUIKeyboardEventWillShow];
    userInfo.targetResponder = self.currentResponder ?: nil;
    
    if (self.debug) {
        QMUILog(NSStringFromClass(self.class), @"%@", userInfo);
    }
    
    if (self.delegateEnabled && [self.delegate respondsToSelector:@selector(keyboardWillShowWithUserInfo:)]) {
        [self.delegate keyboardWillShowWithUserInfo:userInfo];
    }
}

- (void)keyboardDidShowNotification:(NSNotification *)notification {
    if (![self isAppActive] || ![self isLocalKeyboard:notification]) {
        QMUILog(NSStringFromClass(self.class), @"app is not active");
        return;
    }
    
    QMUIKeyboardUserInfo *userInfo = [[QMUIKeyboardUserInfo alloc] initWithNotification:notification keyboardManager:self event:QMUIKeyboardEventDidShow];
    userInfo.targetResponder = self.currentResponder ?: nil;
    
    id firstResponder = [QMUIKeyboardManager firstResponder];
    BOOL shouldReceiveDidShowNotification = self.targetResponderValues.count <= 0 || (firstResponder && firstResponder == self.currentResponder);
    
    if (shouldReceiveDidShowNotification) {
        if (self.debug) {
            QMUILog(NSStringFromClass(self.class), @"%@", userInfo);
        }
        
        // iOS 26，台前调度模式，全键盘（浮动键盘反而没事），如果键盘与 App 没有重叠的区域，则键盘升起时不会触发 willShow/willChange 事件，只能自己手动模拟一下
        if (@available(iOS 26.0, *)) {
            if (IS_STAGE_MANAGER_IPAD && !QMUIKeyboardManager.floatingKeyboard) {
                CGFloat height = [userInfo heightInView:UIApplication.sharedApplication.delegate.window shouldConsiderSafeAreaInsets:NO];
                if (!height) {
                    [self keyboardWillShowNotification:notification];
                }
            }
        }
        
        if (self.delegateEnabled && [self.delegate respondsToSelector:@selector(keyboardDidShowWithUserInfo:)]) {
            [self.delegate keyboardDidShowWithUserInfo:userInfo];
        }
    }
}

- (void)keyboardWillHideNotification:(NSNotification *)notification {
    if (![self isAppActive] || ![self isLocalKeyboard:notification]) {
        QMUILog(NSStringFromClass(self.class), @"app is not active");
        return;
    }
    
    if (![self shouldReceiveHideNotification]) {
        return;
    }
    
    QMUIKeyboardUserInfo *userInfo = [[QMUIKeyboardUserInfo alloc] initWithNotification:notification keyboardManager:self event:QMUIKeyboardEventWillHide];
    userInfo.targetResponder = self.currentResponder ?: nil;
    
    if (self.debug) {
        QMUILog(NSStringFromClass(self.class), @"%@", userInfo);
    }
    
    if (self.delegateEnabled && [self.delegate respondsToSelector:@selector(keyboardWillHideWithUserInfo:)]) {
        [self.delegate keyboardWillHideWithUserInfo:userInfo];
    }
}

- (void)keyboardDidHideNotification:(NSNotification *)notification {
    if (![self isAppActive] || ![self isLocalKeyboard:notification]) {
        QMUILog(NSStringFromClass(self.class), @"app is not active");
        return;
    }
    
    QMUIKeyboardUserInfo *userInfo = [[QMUIKeyboardUserInfo alloc] initWithNotification:notification keyboardManager:self event:QMUIKeyboardEventDidHide];
    userInfo.targetResponder = self.currentResponder ?: nil;
    
    if ([self shouldReceiveHideNotification]) {
        
        if (self.debug) {
            QMUILog(NSStringFromClass(self.class), @"%@", userInfo);
        }
        
        if (self.delegateEnabled && [self.delegate respondsToSelector:@selector(keyboardDidHideWithUserInfo:)]) {
            [self.delegate keyboardDidHideWithUserInfo:userInfo];
        }
    }
    
    if (self.currentResponder && !self.currentResponder.qmuikbm_isFirstResponder && !IS_IPAD) {
        // 时机最晚，设置为 nil
        self.currentResponder = nil;
    }
}

- (void)keyboardWillChangeFrameNotification:(NSNotification *)notification {
    if (![self isAppActive] || ![self isLocalKeyboard:notification]) {
        QMUILog(NSStringFromClass(self.class), @"app is not active");
        return;
    }
    
    QMUIKeyboardUserInfo *userInfo = [[QMUIKeyboardUserInfo alloc] initWithNotification:notification keyboardManager:self event:QMUIKeyboardEventWillChange];
    
    if ([self shouldReceiveShowNotification] || [self shouldReceiveHideNotification]) {
        userInfo.targetResponder = self.currentResponder ?: nil;
    } else {
        return;
    }
    
    if (self.debug) {
        QMUILog(NSStringFromClass(self.class), @"%@", userInfo);
    }
    
    if (self.delegateEnabled && [self.delegate respondsToSelector:@selector(keyboardWillChangeFrameWithUserInfo:)]) {
        [self.delegate keyboardWillChangeFrameWithUserInfo:userInfo];
    }
}

- (void)keyboardDidChangeFrameNotification:(NSNotification *)notification {
    if (![self isAppActive] || ![self isLocalKeyboard:notification]) {
        QMUILog(NSStringFromClass(self.class), @"app is not active");
        return;
    }
    
    QMUIKeyboardUserInfo *userInfo = [[QMUIKeyboardUserInfo alloc] initWithNotification:notification keyboardManager:self event:QMUIKeyboardEventDidChange];
    
    if ([self shouldReceiveShowNotification] || [self shouldReceiveHideNotification]) {
        userInfo.targetResponder = self.currentResponder ?: nil;
    } else {
        return;
    }
    
    if (self.debug) {
        QMUILog(NSStringFromClass(self.class), @"%@", userInfo);
    }
    
    // iOS 26，台前调度模式，全键盘（浮动键盘反而没事），如果键盘与 App 没有重叠的区域，则键盘升起时不会触发 willShow/willChange 事件，只能自己手动模拟一下
    if (@available(iOS 26.0, *)) {
        if (IS_STAGE_MANAGER_IPAD && !QMUIKeyboardManager.floatingKeyboard) {
            CGFloat height = [userInfo heightInView:UIApplication.sharedApplication.delegate.window shouldConsiderSafeAreaInsets:NO];
            if (!height) {
                [self keyboardWillChangeFrameNotification:notification];
            }
        }
    }
    
    if (self.delegateEnabled && [self.delegate respondsToSelector:@selector(keyboardDidChangeFrameWithUserInfo:)]) {
        [self.delegate keyboardDidChangeFrameWithUserInfo:userInfo];
    }
}

- (BOOL)shouldReceiveShowNotification {
    UIResponder *firstResponder = [QMUIKeyboardManager firstResponder];
    // 如果点击了 webview 导致键盘下降，这个时候运行 shouldReceiveHideNotification 就会判断错误，所以如果发现是 nil 或是 WKContentView 则值不变
    // WKContentView
    if (!self.currentResponder || (firstResponder && ![firstResponder isKindOfClass:NSClassFromString([NSString stringWithFormat:@"%@%@", @"WK", @"ContentView"])])) {
        self.currentResponder = firstResponder;
    }

    if (self.targetResponderValues.count <= 0) {
        return YES;
    } else {
        return self.currentResponder && [self.targetResponderValues containsObject:[self packageTargetResponder:self.currentResponder]];
    }
}

- (BOOL)shouldReceiveHideNotification {
    if (self.targetResponderValues.count <= 0) {
        return YES;
    } else {
        if (self.currentResponder) {
            return [self.targetResponderValues containsObject:[self packageTargetResponder:self.currentResponder]];
        } else {
            return NO;
        }
    }
}

#pragma mark - 工具方法

+ (CGRect)convertKeyboardRect:(CGRect)rect toView:(UIView *)view {
    if (CGRectIsNull(rect) || CGRectIsInfinite(rect)) return rect;
    if (!view || !view.window) return rect;
    
    // 多屏适配（iPhone Duo）：展开态下 mainScreen 仍是外屏，需用 view 所在 window 的 screen 换算，否则结果为 inf。
    UIScreen *screen = view.window.windowScene.screen ?: UIScreen.mainScreen;
    CGRect result = [view convertRect:rect fromCoordinateSpace:screen.coordinateSpace];
    return result;
}

/**
 从所有 window 里寻找代表键盘当前布局位置的 view。
 iOS 15 及以前，通过 UIApplicationDelegate.windows 能直接获取 UIRemoteKeyboardWindow，iOS 16 及以后，需要通过 hook 手动将 window 添加到 windows 里之后才可以。
 键盘的 UI 层级是：
 |- UIApplication.windows
    |- UIRemoteKeyboardWindow
        |- UIInputSetContainerView
            |- _UIKeyboardPopover 浮动键盘才存在
                |-_UIPopoverView
                    |- UIView 通过 _UIPopoverView.contentView 访问，浮动键盘时这个 view 才能代表真正的键盘尺寸（包含底部的拖拽小横条区域）
            |- UIInputSetHostView - 键盘的完整区域，包括 webView 里的输入工具栏（上下键、Done键）
                |- _UIKBCompatInputView - 键盘主体按键
                |- TUISystemInputAssistantView - 键盘顶部的候选词栏、emoji 键盘顶部的搜索框
 
 但 UIRemoteKeyboardWindow 仅对 local 的键盘事件有效，如果是 iPad 同时显示多个 App（分栏或台前调度）的情况，在其他 App 升起的键盘，我们是无法获取到 UIRemoteKeyboardWindow 的，此时只能通过 UITextEffectsWindow 里的 UIInputSetHostView 来获取键盘的位置——这个 view 在布局层面可以理解为实际键盘的镜像关系。
 此时 iOS 18 及以前的 UI 层级如下：
 |- UIApplication.windows
    |- UITextEffectsWindow
        |- UIInputSetContainerView
            |- UIInputSetHostView - 键盘的完整区域，包括 webView 里的输入工具栏（上下键、Done键）
                |- _UIRemoteKeyboardPlaceholderView - 整个键盘的主体区域，包含顶部候选词栏、emoji 键盘顶部搜索栏，不包含底部 safeAreaInsets 区域（有时候不一定存在）
                |- UIWebFormAccessory - webView 里的输入工具栏的占位
                |- TUIInputAssistantHostView - 外接键盘时可能存在，此时不一定有 placeholder
        |- UIInputSetHostView - 可能存在多个，但只有一个里面有 _UIRemoteKeyboardPlaceholderView
 
 iOS 26 及以后（包括 Xcode 16 编译的 App 运行在 iOS 26 上的场景）的 UI 层级如下：
 |- UIApplication.windows
    |- UITextEffectsWindow
        |- UITrackingWindowView
            |- UIKeyboardItemContainerView - 整个键盘的区域，当键盘消失时这个节点依然存在，只是内部没有 subviews
                |- _UIRemoteKeyboardPlaceholderView - 整个键盘的区域（与旧版本不同，iOS 26 里这个 view 也包含 safeAreaInsets 区域）
            |- UIEditingOverlayGestureView
 */
+ (UIView *)keyboardView {
    __block UIView *result = nil;
    
    // 注意这里必须使用 UIApplication.windows 而不是 QMUIHelper.qmui_allWindows，因为 UIRemoteKeyboardWindow 不属于任何 windowScene.windows，需依赖下方 hookForRemoteKeyboardWindow 里对 -[UIApplication windows] 的 hook 才能获取到
    BeginIgnoreDeprecatedWarning
    NSArray<UIWindow *> *windows = UIApplication.sharedApplication.windows;
    EndIgnoreDeprecatedWarning

    // 优先从 remote window 找，对应 local keyboard
    UIWindow *window = [windows qmui_firstMatchWithBlock:^BOOL(__kindof UIWindow * _Nonnull item) {
        return [NSStringFromClass(item.class) isEqualToString:@"UIRemoteKeyboardWindow"];
    }];
    if (window) {
        result = [self keyboardViewInWindow:window];
        return result;
    }
    
    // remote window 找不到了才找 textEffects，对应非 local keyboard
    [windows enumerateObjectsUsingBlock:^(__kindof UIWindow * _Nonnull item, NSUInteger idx, BOOL * _Nonnull stop) {
        if ([NSStringFromClass(item.class) isEqualToString:@"UITextEffectsWindow"]) {
            UIView *view = [self keyboardViewInWindow:item];
            if (view) {
                result = view;
                *stop = YES;
            }
        }
    }];
    return result;
}

// window 有可能是 UIRemoteKeyboardWindow 或者 UITextEffectsWindow
+ (UIView *)keyboardViewInWindow:(UIWindow *)window {
    // iOS 26 非 local keyboard 走这里
    UIView *trackingWindowView = [window qmuikbm_subviewClassFirstMatched:@"UITrackingWindowView"];
    UIView *itemContainerView = [trackingWindowView qmuikbm_subviewClassFirstMatched:@"UIKeyboardItemContainerView"];
    if (itemContainerView.subviews.count > 0) {
        return itemContainerView;
    }
    
    // iOS 18 及以前 local keyboard 走这里
    UIView *containerView = [window qmuikbm_subviewClassFirstMatched:@"UIInputSetContainerView"];
    UIView *popover = [[containerView qmuikbm_subviewClassFirstMatched:@"_UIKeyboardPopover"] qmuikbm_subviewClassFirstMatched:@"_UIPopoverView"];
    if (popover) {
        // 浮动键盘
        if ([popover respondsToSelector:@selector(contentView)]) {
            BeginIgnorePerformSelectorLeaksWarning
            UIView *contentView = [popover performSelector:@selector(contentView)];
            EndIgnorePerformSelectorLeaksWarning
            return contentView;
        }
    }
    
    // iOS 18 及以前非 local keyboard 走这里
    UIView *inputSetHostView = [containerView qmuikbm_subviewClassFirstMatched:@"UIInputSetHostView"];
    return inputSetHostView;
}

+ (BOOL)isKeyboardVisible {
    CGRect keyboardRect = self.keyboardRectInScreenCoordinates;
    if (CGRectIsEmpty(keyboardRect)) return NO;
    return YES;
}

+ (BOOL)isFloatingKeyboard {
    CGRect keyboardRect = self.keyboardRectInScreenCoordinates;
    if (!CGRectIsEmpty(keyboardRect)) {
        // 多屏适配（iPhone Duo）：与键盘所在 screen 比较，而非 mainScreen。
        UIScreen *screen = self.keyboardView.window.windowScene.screen ?: UIScreen.mainScreen;
        BOOL result = CGRectGetWidth(keyboardRect) < CGRectGetWidth(screen.bounds);
        return result;
    }
    
    BOOL isFloatingKeyboard = NO;
    // -[UIKeyboardImpl isFloating]
    // 一旦键盘显示过一次，后续不管键盘显示或隐藏，都可以通过这个私有方法判断键盘是否为浮动键盘
    Class clz = NSClassFromString([NSString qmui_stringByConcat:@"UIKeyb", @"oard", @"Impl", nil]);
    SEL sel = NSSelectorFromString(@"isFloating");
    NSAssert([clz respondsToSelector:sel], @"请检查 iOS 版本兼容");
    [clz qmui_performSelector:sel withPrimitiveReturnValue:&isFloatingKeyboard];
    return isFloatingKeyboard;
}

+ (CGRect)keyboardRectInScreenCoordinates {
    UIView *keyboardView = self.keyboardView;
    if (!keyboardView) {
        return CGRectZero;
    }
    CGRect keyboardRect = [keyboardView convertRect:keyboardView.bounds toView:nil];
    
    // 应该用屏幕尺寸去判断，而不是用 App 当前尺寸，因为 App 可能处于分屏、台前调度等模式，这些模式下 App 窗口和键盘不一定会有坐标上的重叠，而我们这个方法语义是表达键盘是否在屏幕上可见
    // 多屏适配（iPhone Duo）：用键盘所在 window 的 screen，展开态下 mainScreen 是外屏，会把内屏键盘裁剪错。
    UIScreen *screen = keyboardView.window.windowScene.screen ?: UIScreen.mainScreen;
    CGRect visibleRect = CGRectIntersection(screen.bounds, keyboardRect);
    if (CGRectIsValidated(visibleRect) && !CGRectIsEmpty(visibleRect)) {
        return visibleRect;
    }
    return CGRectZero;
}

+ (CGFloat)heightInView:(UIView *)view {
    if (QMUIKeyboardManager.floatingKeyboard) {
        return 0;
    }
    CGRect rect = self.keyboardRectInScreenCoordinates;
    if (!view) {
        return CGRectGetHeight(rect);
    }
    CGRect keyboardRect = [QMUIKeyboardManager convertKeyboardRect:rect toView:view];
    CGRect visibleRect = CGRectIntersection(view.bounds, keyboardRect);
    if (!CGRectIsValidated(visibleRect)) {
        return 0;
    }
    return CGRectGetHeight(visibleRect);
}

+ (UIResponder *)firstResponder {
    BeginIgnorePerformSelectorLeaksWarning
    UIResponder *result = [QMUIHelper.qmui_keyWindow performSelector:NSSelectorFromString(@"firstResponder")];
    EndIgnorePerformSelectorLeaksWarning
    return result;
}

+ (void)hookForFloatingKeyboard {
    [QMUIHelper executeBlock:^{
        // 系统在使用浮动键盘时，只会触发 willChangeFrame/didChangeFrame 通知，不会触发 willShow/didShow，且通知里的 frame 尺寸为0，这令业务 App 无法判断当前键盘是否正在显示，所以这里做了个补刀
        // 注意 iPad 分屏、台前调度，可能同时显示多个 App，因此键盘通知可能是由其他 App 触发的，业务如需分辨，可通过 UIKeyboardIsLocalUserInfoKey 的值区分（系统键盘通知也是这样设定的）
#pragma mark -[UIKeyboardSceneDelegate setInputViews:animated:]
        // -(void)setInputViews:(UIInputViewSet *)inputViews animated:(BOOL)animated;
        Class keyboardSceneDelegateClass = NSClassFromString([NSString qmui_stringByConcat:@"UI", @"Keyboard", @"SceneDelegate", nil]);
        OverrideImplementation(keyboardSceneDelegateClass, NSSelectorFromString(@"setInputViews:animated:"), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(NSObject *selfObject, id inputViews, BOOL animated) {
                // call super
                void (^callSuperBlock)(void) = ^void(void) {
                    void (*originSelectorIMP)(id, SEL, id, BOOL);
                    originSelectorIMP = (void (*)(id, SEL, id, BOOL))originalIMPProvider();
                    originSelectorIMP(selfObject, originCMD, inputViews, animated);
                };
                
                BOOL isFloatingKeyboard = QMUIKeyboardManager.floatingKeyboard;
                if (!isFloatingKeyboard) {
                    callSuperBlock();
                    return;
                }
                
                double duration = animated ? .25 : 0;

                UIResponder *firstResponder = [QMUIKeyboardManager firstResponder];
                BOOL isLocal = !!firstResponder;// 如果是自己 App 里的输入框升起的键盘，不管键盘是显示/隐藏，都可以拿到 firstResponder
                NSDictionary<NSString *, id> *userInfo = @{
                    UIKeyboardAnimationCurveUserInfoKey: @(7),
                    UIKeyboardAnimationDurationUserInfoKey: @(0.25),
                    UIKeyboardIsLocalUserInfoKey: @(isLocal),
                    // 浮动键盘不应该关注键盘尺寸，业务 App 均应将其视为大小为0，所以这里干脆不传
//                    UIKeyboardFrameBeginUserInfoKey: [NSValue valueWithCGRect:CGRectZero],
//                    UIKeyboardFrameEndUserInfoKey: [NSValue valueWithCGRect:CGRectZero],
                };
                
                // 当键盘出现时，isEmpty 为 NO，隐藏时为 YES。不管该键盘是否由当前 App 触发。但有一个例外，iOS 26 台前调度模式如果键盘与 App 没有布局上的重叠，则 isEmpty 一直为 YES，这就导致触发的事件总是视为 willHide/didHide，暂时没有什么想法可以解决。
                // -[UIInputViewSet isEmpty]
                SEL isEmptySEL = NSSelectorFromString(@"isEmpty");
                NSAssert([inputViews respondsToSelector:isEmptySEL], @"请检查 iOS 版本兼容");
                BOOL isEmpty = NO;
                [inputViews qmui_performSelector:isEmptySEL withPrimitiveReturnValue:&isEmpty];
                if (isEmpty) {
                    [NSNotificationCenter.defaultCenter postNotificationName:UIKeyboardWillHideNotification object:nil userInfo:userInfo];
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(duration * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                        [NSNotificationCenter.defaultCenter postNotificationName:UIKeyboardDidHideNotification object:nil userInfo:userInfo];
                    });
                } else {
                    [NSNotificationCenter.defaultCenter postNotificationName:UIKeyboardWillShowNotification object:nil userInfo:userInfo];
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(duration * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                        [NSNotificationCenter.defaultCenter postNotificationName:UIKeyboardDidShowNotification object:nil userInfo:userInfo];
                    });
                }
                
                callSuperBlock();
            };
        });
    } oncePerIdentifier:@"QMUIKeyboardManager floatingKeyboard"];
}

// iOS 16 开始，无法直接从 UIApplication.windows 获取到 UIRemoteKeyboardWindow，在 iOS 26 以前我们还可以通过 UITextEffectsWindow 里的 UIInputSetHostView 来代替，但 iOS 26 之后，这种方式获取到的第三方输入法的高度是错的，所以干脆通过 hook 的方式，借助 layer 拿到 UIRemoteKeyboardWindow 的引用再手动添加到 UIApplication.windows 数组里
static __weak UIWindow *_remoteKeyboardWindow = nil;
+ (void)hookForRemoteKeyboardWindow {
    if (@available(iOS 16.0, *)) {
#pragma mark - -[UIWindowLayer setHidden:]
        OverrideImplementation(NSClassFromString([NSString qmui_stringByConcat:@"UIWindow", @"Layer", nil]), @selector(setHidden:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(CALayer *selfObject, BOOL hidden) {
                UIWindow *window = (UIWindow *)selfObject.delegate;
                if ([window isKindOfClass:NSClassFromString(@"UIRemoteKeyboardWindow")]) {
                    if (!hidden) {
                        _remoteKeyboardWindow = window;
                    }
                }
                
                // call super
                void (*originSelectorIMP)(id, SEL, BOOL);
                originSelectorIMP = (void (*)(id, SEL, BOOL))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, hidden);
            };
        });
        
#pragma mark - -[UIApplication windows]
        OverrideImplementation([UIApplication class], @selector(windows), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^NSArray *(UIApplication *selfObject) {
                // call super
                NSArray *(*originSelectorIMP)(id, SEL);
                originSelectorIMP = (NSArray * (*)(id, SEL))originalIMPProvider();
                NSArray *result = originSelectorIMP(selfObject, originCMD);
                
                if (_remoteKeyboardWindow) {
                    result = [result arrayByAddingObject:_remoteKeyboardWindow];
                }
                return result;
            };
        });
    }
}

@end


@implementation UIResponder (QMUIKeyboardManager)

QMUISynthesizeIdStrongProperty(qmui_keyboardManager, setQmui_keyboardManager)
QMUISynthesizeBOOLProperty(qmuikbm_isFirstResponder, setQmuikbm_isFirstResponder)

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        OverrideImplementation([UIResponder class], @selector(becomeFirstResponder), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^BOOL(UIResponder *selfObject) {
                selfObject.qmuikbm_isFirstResponder = YES;
                
                // call super
                BOOL (*originSelectorIMP)(id, SEL);
                originSelectorIMP = (BOOL (*)(id, SEL))originalIMPProvider();
                BOOL result = originSelectorIMP(selfObject, originCMD);
                
                return result;
            };
        });
        
        OverrideImplementation([UIResponder class], @selector(resignFirstResponder), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^BOOL(UIResponder *selfObject) {
                selfObject.qmuikbm_isFirstResponder = NO;
                
                // call super
                BOOL (*originSelectorIMP)(id, SEL);
                originSelectorIMP = (BOOL (*)(id, SEL))originalIMPProvider();
                BOOL result = originSelectorIMP(selfObject, originCMD);
                
                return result;
            };
        });
    });
}

static char kAssociatedObjectKey_keyboardWillShowNotificationBlock;
- (void)setQmui_keyboardWillShowNotificationBlock:(void (^)(QMUIKeyboardUserInfo *))qmui_keyboardWillShowNotificationBlock {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_keyboardWillShowNotificationBlock, qmui_keyboardWillShowNotificationBlock, OBJC_ASSOCIATION_COPY_NONATOMIC);
    if (qmui_keyboardWillShowNotificationBlock) {
        [self qmuikbm_initKeyboardManagerIfNeeded];
    }
}

- (void (^)(QMUIKeyboardUserInfo *))qmui_keyboardWillShowNotificationBlock {
    return (void (^)(QMUIKeyboardUserInfo *))objc_getAssociatedObject(self, &kAssociatedObjectKey_keyboardWillShowNotificationBlock);
}

static char kAssociatedObjectKey_keyboardDidShowNotificationBlock;
- (void)setQmui_keyboardDidShowNotificationBlock:(void (^)(QMUIKeyboardUserInfo *))qmui_keyboardDidShowNotificationBlock {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_keyboardDidShowNotificationBlock, qmui_keyboardDidShowNotificationBlock, OBJC_ASSOCIATION_COPY_NONATOMIC);
    if (qmui_keyboardDidShowNotificationBlock) {
        [self qmuikbm_initKeyboardManagerIfNeeded];
    }
}

- (void (^)(QMUIKeyboardUserInfo *))qmui_keyboardDidShowNotificationBlock {
    return (void (^)(QMUIKeyboardUserInfo *))objc_getAssociatedObject(self, &kAssociatedObjectKey_keyboardDidShowNotificationBlock);
}

static char kAssociatedObjectKey_keyboardWillHideNotificationBlock;
- (void)setQmui_keyboardWillHideNotificationBlock:(void (^)(QMUIKeyboardUserInfo *))qmui_keyboardWillHideNotificationBlock {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_keyboardWillHideNotificationBlock, qmui_keyboardWillHideNotificationBlock, OBJC_ASSOCIATION_COPY_NONATOMIC);
    if (qmui_keyboardWillHideNotificationBlock) {
        [self qmuikbm_initKeyboardManagerIfNeeded];
    }
}

- (void (^)(QMUIKeyboardUserInfo *))qmui_keyboardWillHideNotificationBlock {
    return (void (^)(QMUIKeyboardUserInfo *))objc_getAssociatedObject(self, &kAssociatedObjectKey_keyboardWillHideNotificationBlock);
}

static char kAssociatedObjectKey_keyboardDidHideNotificationBlock;
- (void)setQmui_keyboardDidHideNotificationBlock:(void (^)(QMUIKeyboardUserInfo *))qmui_keyboardDidHideNotificationBlock {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_keyboardDidHideNotificationBlock, qmui_keyboardDidHideNotificationBlock, OBJC_ASSOCIATION_COPY_NONATOMIC);
    if (qmui_keyboardDidHideNotificationBlock) {
        [self qmuikbm_initKeyboardManagerIfNeeded];
    }
}

- (void (^)(QMUIKeyboardUserInfo *))qmui_keyboardDidHideNotificationBlock {
    return (void (^)(QMUIKeyboardUserInfo *))objc_getAssociatedObject(self, &kAssociatedObjectKey_keyboardDidHideNotificationBlock);
}

static char kAssociatedObjectKey_keyboardWillChangeFrameNotificationBlock;
- (void)setQmui_keyboardWillChangeFrameNotificationBlock:(void (^)(QMUIKeyboardUserInfo *))qmui_keyboardWillChangeFrameNotificationBlock {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_keyboardWillChangeFrameNotificationBlock, qmui_keyboardWillChangeFrameNotificationBlock, OBJC_ASSOCIATION_COPY_NONATOMIC);
    if (qmui_keyboardWillChangeFrameNotificationBlock) {
        [self qmuikbm_initKeyboardManagerIfNeeded];
    }
}

- (void (^)(QMUIKeyboardUserInfo *))qmui_keyboardWillChangeFrameNotificationBlock {
    return (void (^)(QMUIKeyboardUserInfo *))objc_getAssociatedObject(self, &kAssociatedObjectKey_keyboardWillChangeFrameNotificationBlock);
}

static char kAssociatedObjectKey_keyboardDidChagneFrameNotificationBlock;
- (void)setQmui_keyboardDidChangeFrameNotificationBlock:(void (^)(QMUIKeyboardUserInfo *))qmui_keyboardDidChangeFrameNotificationBlock {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_keyboardDidChagneFrameNotificationBlock, qmui_keyboardDidChangeFrameNotificationBlock, OBJC_ASSOCIATION_COPY_NONATOMIC);
    if (qmui_keyboardDidChangeFrameNotificationBlock) {
        [self qmuikbm_initKeyboardManagerIfNeeded];
    }
}

- (void (^)(QMUIKeyboardUserInfo *))qmui_keyboardDidChangeFrameNotificationBlock {
    return (void (^)(QMUIKeyboardUserInfo *))objc_getAssociatedObject(self, &kAssociatedObjectKey_keyboardDidChagneFrameNotificationBlock);
}

BeginIgnoreClangWarning(-Wobjc-protocol-method-implementation)
- (void)qmuikbm_initKeyboardManagerIfNeeded {
    if (!self.qmui_keyboardManager) {
        self.qmui_keyboardManager = [[QMUIKeyboardManager alloc] initWithDelegate:self];
        if ([self conformsToProtocol:@protocol(UITextInput)]) {
            // UITextView、UITextField
            [self.qmui_keyboardManager addTargetResponder:self];
        }
    }
}
EndIgnoreClangWarning

#pragma mark - <QMUIKeyboardManagerDelegate>

- (void)keyboardWillShowWithUserInfo:(QMUIKeyboardUserInfo *)keyboardUserInfo {
    if (self.qmui_keyboardWillShowNotificationBlock) {
        self.qmui_keyboardWillShowNotificationBlock(keyboardUserInfo);
    }
}

- (void)keyboardWillHideWithUserInfo:(QMUIKeyboardUserInfo *)keyboardUserInfo {
    if (self.qmui_keyboardWillHideNotificationBlock) {
        self.qmui_keyboardWillHideNotificationBlock(keyboardUserInfo);
    }
}

- (void)keyboardWillChangeFrameWithUserInfo:(QMUIKeyboardUserInfo *)keyboardUserInfo {
    if (self.qmui_keyboardWillChangeFrameNotificationBlock) {
        self.qmui_keyboardWillChangeFrameNotificationBlock(keyboardUserInfo);
    }
}

- (void)keyboardDidShowWithUserInfo:(QMUIKeyboardUserInfo *)keyboardUserInfo {
    if (self.qmui_keyboardDidShowNotificationBlock) {
        self.qmui_keyboardDidShowNotificationBlock(keyboardUserInfo);
    }
}

- (void)keyboardDidHideWithUserInfo:(QMUIKeyboardUserInfo *)keyboardUserInfo {
    if (self.qmui_keyboardDidHideNotificationBlock) {
        self.qmui_keyboardDidHideNotificationBlock(keyboardUserInfo);
    }
}

- (void)keyboardDidChangeFrameWithUserInfo:(QMUIKeyboardUserInfo *)keyboardUserInfo {
    if (self.qmui_keyboardDidChangeFrameNotificationBlock) {
        self.qmui_keyboardDidChangeFrameNotificationBlock(keyboardUserInfo);
    }
}

@end

@implementation UIViewController (QMUIKeyboardManager)

QMUISynthesizeBOOLProperty(qmui_keyboardVisible, setQmui_keyboardVisible)
QMUISynthesizeCGFloatProperty(qmui_keyboardHeightInView, setQmui_keyboardHeightInView)

static char kAssociatedObjectKey_keyboardShowAnimationBlock;
- (void)setQmui_keyboardShowAnimationBlock:(void (^)(__kindof UIView * _Nonnull, QMUIKeyboardUserInfo * _Nonnull, CGFloat))qmui_keyboardShowAnimationBlock {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_keyboardShowAnimationBlock, qmui_keyboardShowAnimationBlock, OBJC_ASSOCIATION_COPY_NONATOMIC);
    if (qmui_keyboardShowAnimationBlock) {
        [self qmuikbm_initKeyboardManagerIfNeeded];
    }
}

- (void (^)(__kindof UIView * _Nonnull, QMUIKeyboardUserInfo * _Nonnull, CGFloat))qmui_keyboardShowAnimationBlock {
    return (void (^)(__kindof UIView * _Nonnull, QMUIKeyboardUserInfo * _Nonnull, CGFloat))objc_getAssociatedObject(self, &kAssociatedObjectKey_keyboardShowAnimationBlock);
}

static char kAssociatedObjectKey_keyboardHideAnimationBlock;
- (void)setQmui_keyboardHideAnimationBlock:(void (^)(__kindof UIView * _Nonnull, QMUIKeyboardUserInfo * _Nonnull, CGFloat))qmui_keyboardHideAnimationBlock {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_keyboardHideAnimationBlock, qmui_keyboardHideAnimationBlock, OBJC_ASSOCIATION_COPY_NONATOMIC);
    if (qmui_keyboardHideAnimationBlock) {
        [self qmuikbm_initKeyboardManagerIfNeeded];
    }
}

- (void (^)(__kindof UIView * _Nonnull, QMUIKeyboardUserInfo * _Nonnull, CGFloat))qmui_keyboardHideAnimationBlock {
    return (void (^)(__kindof UIView * _Nonnull, QMUIKeyboardUserInfo * _Nonnull, CGFloat))objc_getAssociatedObject(self, &kAssociatedObjectKey_keyboardHideAnimationBlock);
}

- (void)qmuikbm_initKeyboardManagerIfNeeded {
    [super qmuikbm_initKeyboardManagerIfNeeded];
    if (self.qmui_keyboardManager) {
        [self.class qmuikbm_hookForUIViewController];
    }
}

+ (void)qmuikbm_hookForUIViewController {
    [QMUIHelper executeBlock:^{
#pragma mark - -[UIViewController viewWillAppear:]
        OverrideImplementation([UIViewController class], @selector(viewWillAppear:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UIViewController *selfObject, BOOL animated) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, BOOL);
                originSelectorIMP = (void (*)(id, SEL, BOOL))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, animated);
                
                // 在 viewWillDisappear: 里禁用，则在 viewWillAppear: 里要恢复
                if (selfObject.qmui_keyboardManager) {
                    selfObject.qmui_keyboardManager.delegateEnabled = YES;
                }
            };
        });
        
#pragma mark - -[UIViewController viewWillDisappear:]
        OverrideImplementation([UIViewController class], @selector(viewWillDisappear:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UIViewController *selfObject, BOOL animated) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, BOOL);
                originSelectorIMP = (void (*)(id, SEL, BOOL))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, animated);
                
                // 键盘升起状态下触发手势返回，要屏蔽键盘的响应，否则会看到键盘停留在原地，但界面的布局却随着手势返回的进行而往下掉
                if (selfObject.qmui_keyboardManager) {
                    selfObject.qmui_keyboardManager.delegateEnabled = NO;
                }
            };
        });
    } oncePerIdentifier:@"QMUIKeyboardManager hookForUIViewController"];
}

- (void)keyboardWillChangeFrameWithUserInfo:(QMUIKeyboardUserInfo *)keyboardUserInfo {
    [super keyboardWillChangeFrameWithUserInfo:keyboardUserInfo];
    if (self.qmui_keyboardShowAnimationBlock || self.qmui_keyboardHideAnimationBlock) {
        __weak __typeof(self)weakSelf = self;
        [keyboardUserInfo performInView:self.view animated:self.qmui_visibleState == QMUIViewControllerDidAppear showBlock:^(__kindof UIView * _Nonnull aView, QMUIKeyboardUserInfo * _Nonnull aUserInfo, CGFloat aKeyboardHeight) {
            __strong __typeof(weakSelf)strongSelf = weakSelf;
            strongSelf.qmui_keyboardVisible = YES;
            strongSelf.qmui_keyboardHeightInView = aKeyboardHeight;
            if (self.qmui_keyboardShowAnimationBlock) {
                self.qmui_keyboardShowAnimationBlock(aView, aUserInfo, aKeyboardHeight);
            }
        } hideBlock:^(__kindof UIView * _Nonnull aView, QMUIKeyboardUserInfo * _Nonnull aUserInfo, CGFloat aKeyboardHeight) {
            __strong __typeof(weakSelf)strongSelf = weakSelf;
            strongSelf.qmui_keyboardVisible = NO;
            strongSelf.qmui_keyboardHeightInView = 0;
            if (self.qmui_keyboardHideAnimationBlock) {
                self.qmui_keyboardHideAnimationBlock(aView, aUserInfo, aKeyboardHeight);
            }
        }];
    }
}

@end
