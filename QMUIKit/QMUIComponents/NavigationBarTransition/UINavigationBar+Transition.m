/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  UINavigationBar+Transition.m
//  qmui
//
//  Created by QMUI Team on 11/25/16.
//

#import "UINavigationBar+Transition.h"
#import "QMUICore.h"
#import "UINavigationBar+QMUI.h"
#import "UINavigationBar+QMUIBarProtocol.h"
#import "QMUIWeakObjectContainer.h"
#import "UIImage+QMUI.h"

@implementation UINavigationBar (Transition)

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        
        OverrideImplementation([UINavigationBar class], @selector(setStandardAppearance:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, UINavigationBarAppearance *appearance) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, UINavigationBarAppearance *);
                originSelectorIMP = (void (*)(id, SEL, UINavigationBarAppearance *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, appearance);
                
                if (selfObject.qmuinb_copyStylesToBar) {
                    selfObject.qmuinb_copyStylesToBar.standardAppearance = appearance;
                }
            };
        });
        
        OverrideImplementation([UINavigationBar class], @selector(setScrollEdgeAppearance:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, UINavigationBarAppearance *appearance) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, UINavigationBarAppearance *);
                originSelectorIMP = (void (*)(id, SEL, UINavigationBarAppearance *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, appearance);
                
                if (selfObject.qmuinb_copyStylesToBar) {
                    selfObject.qmuinb_copyStylesToBar.standardAppearance = appearance;
                }
            };
        });
        
        OverrideImplementation([UINavigationBar class], @selector(setBarStyle:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, UIBarStyle barStyle) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, UIBarStyle);
                originSelectorIMP = (void (*)(id, SEL, UIBarStyle))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, barStyle);
                
                if (selfObject.qmuinb_copyStylesToBar && selfObject.qmuinb_copyStylesToBar.barStyle != barStyle) {
                    selfObject.qmuinb_copyStylesToBar.barStyle = barStyle;
                }
            };
        });
        
        OverrideImplementation([UINavigationBar class], @selector(setBarTintColor:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, UIColor *barTintColor) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, UIColor *);
                originSelectorIMP = (void (*)(id, SEL, UIColor *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, barTintColor);
                
                if (selfObject.qmuinb_copyStylesToBar && ![selfObject.qmuinb_copyStylesToBar.barTintColor isEqual:barTintColor]) {
                    selfObject.qmuinb_copyStylesToBar.barTintColor = barTintColor;
                }
            };
        });
        
        OverrideImplementation([UINavigationBar class], @selector(setBackgroundImage:forBarMetrics:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, UIImage *image, UIBarMetrics barMetrics) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, UIImage *, UIBarMetrics);
                originSelectorIMP = (void (*)(id, SEL, UIImage *, UIBarMetrics))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, image, barMetrics);
                
                if (selfObject.qmuinb_copyStylesToBar) {
                    [selfObject.qmuinb_copyStylesToBar setBackgroundImage:image forBarMetrics:barMetrics];
                }
            };
        });
        
        OverrideImplementation([UINavigationBar class], @selector(setShadowImage:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, UIImage *shadowImage) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, UIImage *);
                originSelectorIMP = (void (*)(id, SEL, UIImage *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, shadowImage);
                
                if (selfObject.qmuinb_copyStylesToBar) {
                    selfObject.qmuinb_copyStylesToBar.shadowImage = shadowImage;
                }
            };
        });
        
        OverrideImplementation([UINavigationBar class], @selector(setQmui_effect:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, UIBlurEffect *firstArgv) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, UIBlurEffect *);
                originSelectorIMP = (void (*)(id, SEL, UIBlurEffect *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, firstArgv);
                
                if (selfObject.qmuinb_copyStylesToBar) {
                    selfObject.qmuinb_copyStylesToBar.qmui_effect = firstArgv;
                }
            };
        });
        
        OverrideImplementation([UINavigationBar class], @selector(setQmui_effectForegroundColor:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, UIColor *firstArgv) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, UIColor *);
                originSelectorIMP = (void (*)(id, SEL, UIColor *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, firstArgv);
                
                if (selfObject.qmuinb_copyStylesToBar) {
                    selfObject.qmuinb_copyStylesToBar.qmui_effectForegroundColor = firstArgv;
                }
            };
        });
        
        // 磨砂前景渐变的四个属性也要同步给假 bar，否则转场过程中假 bar 会丢失渐变，退回系统默认的磨砂
        OverrideImplementation([UINavigationBar class], @selector(setQmui_effectForegroundGradientColors:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, NSArray<UIColor *> *firstArgv) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, NSArray<UIColor *> *);
                originSelectorIMP = (void (*)(id, SEL, NSArray<UIColor *> *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, firstArgv);
                
                if (selfObject.qmuinb_copyStylesToBar) {
                    // colors 是渐变的开关，放在最后设置，保证纯色/渐变「后设置的生效」的规则在假 bar 上同样成立
                    selfObject.qmuinb_copyStylesToBar.qmui_effectForegroundGradientColors = firstArgv;
                }
            };
        });
        
        OverrideImplementation([UINavigationBar class], @selector(setQmui_effectForegroundGradientLocations:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, NSArray<NSNumber *> *firstArgv) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, NSArray<NSNumber *> *);
                originSelectorIMP = (void (*)(id, SEL, NSArray<NSNumber *> *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, firstArgv);
                
                if (selfObject.qmuinb_copyStylesToBar) {
                    selfObject.qmuinb_copyStylesToBar.qmui_effectForegroundGradientLocations = firstArgv;
                }
            };
        });
        
        OverrideImplementation([UINavigationBar class], @selector(setQmui_effectForegroundGradientStartPoint:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, CGPoint firstArgv) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, CGPoint);
                originSelectorIMP = (void (*)(id, SEL, CGPoint))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, firstArgv);
                
                if (selfObject.qmuinb_copyStylesToBar) {
                    selfObject.qmuinb_copyStylesToBar.qmui_effectForegroundGradientStartPoint = firstArgv;
                }
            };
        });
        
        OverrideImplementation([UINavigationBar class], @selector(setQmui_effectForegroundGradientEndPoint:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, CGPoint firstArgv) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, CGPoint);
                originSelectorIMP = (void (*)(id, SEL, CGPoint))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, firstArgv);
                
                if (selfObject.qmuinb_copyStylesToBar) {
                    selfObject.qmuinb_copyStylesToBar.qmui_effectForegroundGradientEndPoint = firstArgv;
                }
            };
        });
    });
}

static char kAssociatedObjectKey_copyStylesToBar;
- (void)setQmuinb_copyStylesToBar:(UINavigationBar *)copyStylesToBar {
    QMUIWeakObjectContainer *weakContainer = objc_getAssociatedObject(self, &kAssociatedObjectKey_copyStylesToBar);
    if (!weakContainer) {
        weakContainer = [[QMUIWeakObjectContainer alloc] init];
    }
    weakContainer.object = copyStylesToBar;
    objc_setAssociatedObject(self, &kAssociatedObjectKey_copyStylesToBar, weakContainer, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    
    if (!copyStylesToBar) return;
    
    copyStylesToBar.standardAppearance = self.standardAppearance;
    copyStylesToBar.scrollEdgeAppearance = self.scrollEdgeAppearance;
    
    copyStylesToBar.qmui_effect = self.qmui_effect;
    copyStylesToBar.qmui_effectForegroundColor = self.qmui_effectForegroundColor;
    
    // 渐变的 locations/points 要先于 colors 设置，避免 colors 生效时假 bar 还没拿到完整的渐变参数
    copyStylesToBar.qmui_effectForegroundGradientLocations = self.qmui_effectForegroundGradientLocations;
    copyStylesToBar.qmui_effectForegroundGradientStartPoint = self.qmui_effectForegroundGradientStartPoint;
    copyStylesToBar.qmui_effectForegroundGradientEndPoint = self.qmui_effectForegroundGradientEndPoint;
    // 纯色 setter 会清空渐变，所以 colors 必须最后设置，保证假 bar 与真 bar 的「后设置的生效」结果一致
    copyStylesToBar.qmui_effectForegroundGradientColors = self.qmui_effectForegroundGradientColors;
}

- (UINavigationBar *)qmuinb_copyStylesToBar {
    return (UINavigationBar *)((QMUIWeakObjectContainer *)objc_getAssociatedObject(self, &kAssociatedObjectKey_copyStylesToBar)).object;
}

@end

@implementation _QMUITransitionNavigationBar

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        // 开启 customNavigationBarTransitionKey 的情况下转场效果错误
        // https://github.com/Tencent/QMUI_iOS/issues/1081
        // - [UINavigationBar _accessibility_navigationController]
        OverrideImplementation([_QMUITransitionNavigationBar class], NSSelectorFromString([NSString stringWithFormat:@"_%@_%@", @"accessibility", @"navigationController"]), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^UINavigationController *(_QMUITransitionNavigationBar *selfObject) {
                if (selfObject.originalNavigationBar) {
                    BeginIgnorePerformSelectorLeaksWarning
                    return [selfObject.originalNavigationBar performSelector:originCMD];
                    EndIgnorePerformSelectorLeaksWarning
                }
                
                // call super
                UINavigationController *(*originSelectorIMP)(id, SEL);
                originSelectorIMP = (UINavigationController *(*)(id, SEL))originalIMPProvider();
                UINavigationController *result = originSelectorIMP(selfObject, originCMD);
                return result;
            };
        });
        
        // - [UINavigationBar _didMoveFromWindow:toWindow:]
        OverrideImplementation([_QMUITransitionNavigationBar class], NSSelectorFromString(@"_didMoveFromWindow:toWindow:"), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(_QMUITransitionNavigationBar *selfObject, UIWindow *firstArgv, UIWindow *secondArgv) {
                
                if (selfObject.shouldPreventAppearance) {
                    return;
                }
                
                // call super
                void (*originSelectorIMP)(id, SEL, UIWindow *, UIWindow *);
                originSelectorIMP = (void (*)(id, SEL, UIWindow *, UIWindow *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, firstArgv, secondArgv);
            };
        });
    });
}

- (void)setOriginalNavigationBar:(UINavigationBar *)originBar {
    _originalNavigationBar = originBar;
    
    // 只复制当前 originBar 的样式，所以复制完立马就清空
    originBar.qmuinb_copyStylesToBar = self;
    originBar.qmuinb_copyStylesToBar = nil;
    
    [self updateLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    // 实测 iOS 11 Beta 1-5 里，自己 init 的 navigationBar.backgroundView.height 默认一直是 44，所以才加上这个兼容
    self.qmui_backgroundView.frame = self.bounds;
}

- (void)didMoveToSuperview {
    [super didMoveToSuperview];
    [self qmuinb_buildBackgroundIfNeeded];
}

/**
 iOS 26 起 UINavigationBar 的视觉实现换成了 Swift 的 visual provider（UIKit._UINavigationBarVisualProviderModernIOSSwift，由 +[UINavigationBar _visualProviderClassForNavigationBar:] 在 _UISMCBarsEnabled() 为 YES 时选出），它只在 bar 有 topItem 的情况下才会去构建自己的 view 层级（_UIBarBackground、NavigationBarContentView 等）。
 而假 bar 是手动 init 出来的、从不设置 items，于是它的 subviews 恒为空，背景完全不可见，push/pop 时看起来就像导航栏丢失了一样。
 实测 iOS 27.2：给它一个空的 UINavigationItem 就能让系统把 _UIBarBackground 构建出来并正确应用 standardAppearance；由于这个 item 既没有 title 也没有任何 barButtonItem，不会多渲染出任何内容，正好符合假 bar「只要背景」的需求。
 注意不要试图用这些方式替代（iOS 27.2 实测均无效）：
 1. -[UINavigationBar _setNeedsBackgroundViewUpdate]；
 2. -[_UINavigationBarVisualProvider _shim_updateBackgroundViewIgnoringFlag]；
 3. 重写 +[UINavigationBar _forceLegacyVisualProvider] 返回 YES 来强制走 Legacy provider —— 层级虽然建出来了，但 standardAppearance 不会被正确应用，背景渲染成了默认磨砂。
 这里用「subviews 为空」而非系统版本号来判断，是因为 iOS 26 以前 _UIBarBackground 在 bar init 阶段就已经被 add 进来了，无需干预，用这个条件可以天然地只在需要时才补救。
 */
- (void)qmuinb_buildBackgroundIfNeeded {
    if (!self.superview || self.subviews.count > 0 || self.items.count > 0) return;
    self.items = @[UINavigationItem.new];
}

// NavBarRemoveBackgroundEffectAutomatically 在开启了 AutomaticCustomNavigationBarTransitionStyle 时可能对假 bar 无效
// https://github.com/Tencent/QMUI_iOS/issues/1330
- (void)didAddSubview:(UIView *)subview {
    [super didAddSubview:subview];
    if (subview == self.qmui_backgroundView) {
        [subview qmui_performSelector:NSSelectorFromString(@"updateBackground") withArguments:nil];
    }
}

- (void)updateLayout {
    if ([self.parentViewController isViewLoaded] && self.originalNavigationBar) {
        [self.parentViewController.view bringSubviewToFront:self];
        UIView *backgroundView = self.originalNavigationBar.qmui_backgroundView;
        UIView *superview = backgroundView.superview ?: self.originalNavigationBar;// iOS 18 某些时机可能无法获取到 superview，做个保护
        CGRect rect = [superview convertRect:backgroundView.frame toView:self.parentViewController.view];
        self.frame = CGRectSetX(rect, 0);// push/pop 过程中系统的导航栏转换过来的 x 可能是 112、-112
    }
}

@end
