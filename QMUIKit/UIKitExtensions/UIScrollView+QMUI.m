/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  UIScrollView+QMUI.m
//  qmui
//
//  Created by QMUI Team on 15/7/20.
//

#import "UIScrollView+QMUI.h"
#import "QMUICore.h"
#import "NSNumber+QMUI.h"
#import "UIView+QMUI.h"
#import "UIViewController+QMUI.h"

@interface UIScrollView ()

@property(nonatomic, assign) CGFloat qmuiscroll_lastInsetTopWhenScrollToTop;
@property(nonatomic, assign) BOOL qmuiscroll_hasSetInitialContentInset;
@end

@implementation UIScrollView (QMUI)

QMUISynthesizeCGFloatProperty(qmuiscroll_lastInsetTopWhenScrollToTop, setQmuiscroll_lastInsetTopWhenScrollToTop)
QMUISynthesizeBOOLProperty(qmuiscroll_hasSetInitialContentInset, setQmuiscroll_hasSetInitialContentInset)

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        
        OverrideImplementation([UIScrollView class], @selector(description), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^NSString *(UIScrollView *selfObject) {
                // call super
                NSString *(*originSelectorIMP)(id, SEL);
                originSelectorIMP = (NSString *(*)(id, SEL))originalIMPProvider();
                NSString *result = originSelectorIMP(selfObject, originCMD);
                
                if (NSThread.isMainThread) {
                    result = ([NSString stringWithFormat:@"%@, contentInset = %@", result, NSStringFromUIEdgeInsets(selfObject.contentInset)]).mutableCopy;
                }
                return result;
            };
        });
        
        if (QMUICMIActivated && AdjustScrollIndicatorInsetsByContentInsetAdjustment) {
            OverrideImplementation([UIScrollView class], @selector(setContentInsetAdjustmentBehavior:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
                return ^(UIScrollView *selfObject, UIScrollViewContentInsetAdjustmentBehavior firstArgv) {
                    
                    // call super
                    void (*originSelectorIMP)(id, SEL, UIScrollViewContentInsetAdjustmentBehavior);
                    originSelectorIMP = (void (*)(id, SEL, UIScrollViewContentInsetAdjustmentBehavior))originalIMPProvider();
                    originSelectorIMP(selfObject, originCMD, firstArgv);
                    
                    if (firstArgv == UIScrollViewContentInsetAdjustmentNever) {
                        selfObject.automaticallyAdjustsScrollIndicatorInsets = NO;
                    } else {
                        selfObject.automaticallyAdjustsScrollIndicatorInsets = YES;
                    }
                };
            });
        }
    });
}

- (BOOL)qmui_alreadyAtTop {
    if (CGFloatEqualToFloat(self.contentOffset.y, -self.adjustedContentInset.top)) {
        return YES;
    }
    
    return NO;
}

- (BOOL)qmui_alreadyAtBottom {
    if (!self.qmui_canScroll) {
        return YES;
    }
    
    CGFloat a = self.contentOffset.y;
    CGFloat b = self.contentSize.height + self.adjustedContentInset.bottom - CGRectGetHeight(self.bounds);
    if (CGFloatEqualToFloat(a, b) || a > b) {
        return YES;
    }
    
    return NO;
}

- (UIEdgeInsets)qmui_contentInset {
    return self.adjustedContentInset;
}

static char kAssociatedObjectKey_initialContentInset;
- (void)setQmui_initialContentInset:(UIEdgeInsets)qmui_initialContentInset {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_initialContentInset, [NSValue valueWithUIEdgeInsets:qmui_initialContentInset], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    self.contentInset = qmui_initialContentInset;
    self.scrollIndicatorInsets = qmui_initialContentInset;
    if (!self.qmuiscroll_hasSetInitialContentInset || !self.qmui_viewController || self.qmui_viewController.qmui_visibleState < QMUIViewControllerDidAppear) {
        [self qmui_scrollToTopUponContentInsetTopChange];
    }
    self.qmuiscroll_hasSetInitialContentInset = YES;
}

- (UIEdgeInsets)qmui_initialContentInset {
    return [((NSValue *)objc_getAssociatedObject(self, &kAssociatedObjectKey_initialContentInset)) UIEdgeInsetsValue];
}

- (BOOL)qmui_canScroll {
    // 没有高度就不用算了，肯定不可滚动，这里只是做个保护
    if (CGSizeIsEmpty(self.bounds.size)) {
        return NO;
    }
    BOOL canVerticalScroll = self.contentSize.height + UIEdgeInsetsGetVerticalValue(self.adjustedContentInset) > CGRectGetHeight(self.bounds);
    BOOL canHorizontalScoll = self.contentSize.width + UIEdgeInsetsGetHorizontalValue(self.adjustedContentInset) > CGRectGetWidth(self.bounds);
    return canVerticalScroll || canHorizontalScoll;
}

- (void)qmui_scrollToTopForce:(BOOL)force animated:(BOOL)animated {
    if (force || (!force && [self qmui_canScroll])) {
        [self setContentOffset:CGPointMake(-self.adjustedContentInset.left, -self.adjustedContentInset.top) animated:animated];
    }
}

- (void)qmui_scrollToTopAnimated:(BOOL)animated {
    [self qmui_scrollToTopForce:NO animated:animated];
}

- (void)qmui_scrollToTop {
    [self qmui_scrollToTopAnimated:NO];
}

- (void)qmui_scrollToTopUponContentInsetTopChange {
    if (self.qmuiscroll_lastInsetTopWhenScrollToTop != self.contentInset.top) {
        [self qmui_scrollToTop];
        self.qmuiscroll_lastInsetTopWhenScrollToTop = self.contentInset.top;
    }
}

- (void)qmui_scrollToBottomAnimated:(BOOL)animated {
    if ([self qmui_canScroll]) {
        [self setContentOffset:CGPointMake(self.contentOffset.x, self.contentSize.height + self.adjustedContentInset.bottom - CGRectGetHeight(self.bounds)) animated:animated];
    }
}

- (void)qmui_scrollToBottom {
    [self qmui_scrollToBottomAnimated:NO];
}

- (void)qmui_stopDeceleratingIfNeeded {
    if (self.decelerating) {
        [self setContentOffset:self.contentOffset animated:NO];
    }
}

- (void)qmui_setContentInset:(UIEdgeInsets)contentInset animated:(BOOL)animated {
    [UIView qmui_animateWithAnimated:animated duration:.25 delay:0 options:QMUIViewAnimationOptionsCurveOut animations:^{
        self.contentInset = contentInset;
    } completion:nil];
}

- (void)qmui_scrollToRect:(CGRect)rect atPosition:(QMUIScrollPosition)scrollPosition animated:(BOOL)animated {
    if (!self.qmui_canScroll) return;
    BOOL fullyVisible = CGRectContainsRect(self.bounds, CGRectInsetEdges(rect, UIEdgeInsetsMake(0.5, 0.5, 0.5, 0.5)));// 四周故意减小一点点，避免小数点精度误差导致误以为无法 contains
    if (fullyVisible) return;
    if (scrollPosition == QMUIScrollPositionNone) {
        [self scrollRectToVisible:rect animated:animated];
        return;
    }
    CGFloat targetY = self.contentOffset.y;
    if (scrollPosition == QMUIScrollPositionTop) {
        targetY = CGRectGetMinY(rect);
    } else if (scrollPosition == QMUIScrollPositionBottom) {
        targetY = CGRectGetMaxY(rect) - CGRectGetHeight(self.bounds);
    } else if (scrollPosition == QMUIScrollPositionMiddle) {
        targetY = CGRectGetMinY(rect) - (CGRectGetHeight(self.bounds) - CGRectGetHeight(rect)) / 2;
    }
    CGFloat offsetY = MIN(self.contentSize.height + self.adjustedContentInset.bottom - CGRectGetHeight(self.bounds), MAX(-self.adjustedContentInset.top, targetY));
    self.contentOffset = CGPointMake(self.contentOffset.x, offsetY);
}

@end

@implementation UIScrollView (QMUI_Block)

static char kAssociatedObjectKey_contentInsetWillChange;
- (void)setQmui_contentInsetWillChangeBlock:(UIEdgeInsets (^)(__kindof UIScrollView *, UIEdgeInsets))qmui_contentInsetWillChangeBlock {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_contentInsetWillChange, qmui_contentInsetWillChangeBlock, OBJC_ASSOCIATION_COPY_NONATOMIC);
    if (qmui_contentInsetWillChangeBlock) {
        [self qmuisv_hookContentInsetIfNeeded];
    }
}

- (UIEdgeInsets (^)(__kindof UIScrollView *, UIEdgeInsets))qmui_contentInsetWillChangeBlock {
    return (UIEdgeInsets (^)(__kindof UIScrollView *, UIEdgeInsets))objc_getAssociatedObject(self, &kAssociatedObjectKey_contentInsetWillChange);
}

static char kAssociatedObjectKey_contentInsetDidChange;
- (void)setQmui_contentInsetDidChangeBlock:(void (^)(__kindof UIScrollView *, UIEdgeInsets))qmui_contentInsetDidChangeBlock {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_contentInsetDidChange, qmui_contentInsetDidChangeBlock, OBJC_ASSOCIATION_COPY_NONATOMIC);
    if (qmui_contentInsetDidChangeBlock) {
        [self qmuisv_hookContentInsetIfNeeded];
    }
}

- (void (^)(__kindof UIScrollView *, UIEdgeInsets))qmui_contentInsetDidChangeBlock {
    return (void (^)(__kindof UIScrollView *, UIEdgeInsets))objc_getAssociatedObject(self, &kAssociatedObjectKey_contentInsetDidChange);
}

- (void)qmuisv_hookContentInsetIfNeeded {
    [QMUIHelper executeBlock:^{
        OverrideImplementation([UIScrollView class], @selector(setContentInset:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UIScrollView *selfObject, UIEdgeInsets contentInset) {
                
                UIEdgeInsets precedingContentInset = selfObject.contentInset;
                BOOL valueChanged = UIEdgeInsetsEqualToEdgeInsets(contentInset, precedingContentInset);
                if (valueChanged && selfObject.qmui_contentInsetWillChangeBlock) {
                    contentInset = selfObject.qmui_contentInsetWillChangeBlock(selfObject, contentInset);
                }
                
                // call super
                void (*originSelectorIMP)(id, SEL, UIEdgeInsets);
                originSelectorIMP = (void (*)(id, SEL, UIEdgeInsets))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, contentInset);
                
                if (valueChanged && selfObject.qmui_contentInsetDidChangeBlock) {
                    selfObject.qmui_contentInsetDidChangeBlock(selfObject, precedingContentInset);
                }
            };
        });
    } oncePerIdentifier:@"UIScrollView contentInset"];
}

#pragma mark - 隐藏 scroll edge effect

/**
 iOS 26 起，当 scrollView 的内容滚到悬浮 bar（navigationBar / tabBar / toolbar）下方时，系统会在
 scrollView 的边缘插入一层渐变磨砂来压暗内容，避免内容与 bar 的液态玻璃叠在一起导致不可读。
 这层 view 的类名是 UIKit.ScrollEdgeEffectView（Swift 类，UIKit 内部把这套机制称为 pocket），
 由 UIScrollView 的 _edgeEffectInteraction 统一驱动，四条边各对应一个 UIScrollEdgeEffect 对象。

 UIScrollEdgeEffect 与 UIScrollView 上的 topEdgeEffect / leftEdgeEffect / bottomEdgeEffect /
 rightEdgeEffect 都是 iOS 26 的公开 API（声明在 UIScrollView.h 内，没有独立头文件），
 所以这里直接用公开的 hidden 属性关闭，不需要 hook 私有方法、也不要去视图树里找 ScrollEdgeEffectView
 然后 removeFromSuperview：那层 view 还负责把四条边的亮度上报给 scene（_UISceneScrollPocketClientSettings
 的 topScrollPocketLuma 等），暴力摘除会影响状态栏前景色的自适应，且会在下次布局时被系统重建。

 由 QMUIConfiguration.shouldHideScrollEdgeEffect 的 setter 调用，版本判断在 setter 内已经做过，
 低于 iOS 26 时不会走到这里，所以这里只负责装 hook。
 */
#ifdef IOS26_SDK_ALLOWED
+ (void)qmui_hideScrollEdgeEffectIfNeeded API_AVAILABLE(ios(26.0)) {
    [QMUIHelper executeBlock:^{
#pragma mark - -[UIScrollView didMoveToWindow]
        OverrideImplementation([UIScrollView class], @selector(didMoveToWindow), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UIScrollView *selfObject) {
                
                // call super
                void (*originSelectorIMP)(id, SEL);
                originSelectorIMP = (void (*)(id, SEL))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD);
                
                // hook 一旦装上就无法卸载，所以这里每次都读一遍开关，保证配置表关掉后能恢复系统行为
                if (!selfObject.window || !ShouldHideScrollEdgeEffect) return;
                
                selfObject.topEdgeEffect.hidden = YES;
                selfObject.leftEdgeEffect.hidden = YES;
                selfObject.bottomEdgeEffect.hidden = YES;
                selfObject.rightEdgeEffect.hidden = YES;
            };
        });
    } oncePerIdentifier:@"UIScrollView hideScrollEdgeEffect"];
}
#endif

@end
