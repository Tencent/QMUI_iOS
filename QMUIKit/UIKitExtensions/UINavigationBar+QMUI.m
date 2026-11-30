/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  UINavigationBar+QMUI.m
//  QMUIKit
//
//  Created by QMUI Team on 2018/O/8.
//

#import "UINavigationBar+QMUI.h"
#import "QMUICore.h"
#import "NSObject+QMUI.h"
#import "UIView+QMUI.h"
#import "NSArray+QMUI.h"
#import "UINavigationItem+QMUI.h"

NSString *const kShouldFixTitleViewBugKey = @"kShouldFixTitleViewBugKey";

@implementation UINavigationBar (QMUI)

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        
        // [UIKit Bug] Xcode 14 编译的 App 在 iOS 16.0 上可能存在顶部标题布局错乱
        // https://github.com/Tencent/QMUI_iOS/issues/1457
//#ifdef IOS16_SDK_ALLOWED 有些机子在 Xcode 13 编译的包上也有问题，所以先不做 Xcode 版本判断
            if (@available(iOS 16.0, *)) {
                
                if (@available(iOS 16.1, *)) {
                    // iOS 16.1 系统已修复
                } else {
                    OverrideImplementation([UINavigationItem class], @selector(setTitleView:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
                        return ^(UINavigationItem *selfObject, UIView *firstArgv) {
                            
                            // call super
                            void (*originSelectorIMP)(id, SEL, UIView *);
                            originSelectorIMP = (void (*)(id, SEL, UIView *))originalIMPProvider();
                            originSelectorIMP(selfObject, originCMD, firstArgv);
                            
                            if (!firstArgv) return;
                            
                            UINavigationBar *navigationBar = selfObject.qmui_navigationBar;
                            [navigationBar qmuinb_fixTitleViewLayoutInIOS16];
                        };
                    });
                    
                    OverrideImplementation([UINavigationBar class], @selector(pushNavigationItem:animated:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
                        return ^(UINavigationBar *selfObject, UINavigationItem *navigationItem, BOOL animated) {
                            
                            if (!animated && !selfObject.topItem.titleView && navigationItem.titleView) {
                                [selfObject qmuinb_fixTitleViewLayoutInIOS16];
                            }
                            
                            // call super
                            void (*originSelectorIMP)(id, SEL, UINavigationItem *, BOOL);
                            originSelectorIMP = (void (*)(id, SEL, UINavigationItem *, BOOL))originalIMPProvider();
                            originSelectorIMP(selfObject, originCMD, navigationItem, animated);
                        };
                    });
                    
                    OverrideImplementation([UINavigationBar class], @selector(setItems:animated:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
                        return ^(UINavigationBar *selfObject, NSArray<UINavigationItem *> *items, BOOL animated) {
                            
                            if (!animated && !selfObject.topItem.titleView && items.lastObject.titleView) {
                                [selfObject qmuinb_fixTitleViewLayoutInIOS16];
                            }
                            
                            // call super
                            void (*originSelectorIMP)(id, SEL, NSArray<UINavigationItem *> *, BOOL);
                            originSelectorIMP = (void (*)(id, SEL, NSArray<UINavigationItem *> *, BOOL))originalIMPProvider();
                            originSelectorIMP(selfObject, originCMD, items, animated);
                        };
                    });
                }
            }
//#endif
        
        // _UIBarBackground
        Class barBackgroundClass = NSClassFromString([NSString qmui_stringByConcat:@"_", @"UIBar", @"Background", nil]);
        
        // [UIKit Bug] iPhone Duo 上 UINavigationBar 的背景 view 不会往上延伸到状态栏区域，导致导航栏顶部露出一条空隙，这里强制让背景往上铺满。
        // 仅折叠屏设备存在这个问题，普通机型（例如 iPhone 18 Pro）即便是 iOS 27.1 也是正常的，所以要同时判断机型，避免影响其他设备上系统对背景高度的控制。
        // iPhone Duo 出厂即搭载 iOS 27.1，所以版本判断只需到 27.1 即可。
        if (@available(iOS 27.1, *)) {
            if (IS_FOLDABLE_DEVICE) {
                
                // 转场过程中 NavigationBarTransition 用来模拟真 bar 的那条假 bar，它也是 UINavigationBar 的子类，所以下面的逻辑要特殊处理它，详见后面的注释
                Class transitionBarClass = NSClassFromString(@"_QMUITransitionNavigationBar");
                
                // 计算 background 应该有的 frame：把顶部对齐到 navigationBar.superview 的顶部（在 navigationBar 内即为负数的 y），底部保持在 navigationBar 的底部，x、width 保持系统给的值不变
                CGRect (^expectedBackgroundFrame)(UINavigationBar *, CGRect) = ^CGRect(UINavigationBar *navigationBar, CGRect followingFrame) {
                    return CGRectMake(CGRectGetMinX(followingFrame), -CGRectGetMinY(navigationBar.frame), CGRectGetWidth(followingFrame), CGRectGetMaxY(navigationBar.frame));
                };
                
                // -[UINavigationBar layoutSubviews]
                // 用 layoutSubviews 而不是只用 _UIBarBackground 的 qmui_frameWillChangeBlock 去拦截它的 frame 变化，是因为 background 需要延伸多少取决于 navigationBar 自身的位置，而当 navigationBar 的位置发生变化时，系统并不一定会重新设置 background 的 frame，也就无法触发拦截（例如 present 的场景），所以需要在每次布局时主动校正。
                OverrideImplementation([UINavigationBar class], @selector(layoutSubviews), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
                    return ^(UINavigationBar *selfObject) {
                        
                        // call super
                        void (*originSelectorIMP)(id, SEL);
                        originSelectorIMP = (void (*)(id, SEL))originalIMPProvider();
                        originSelectorIMP(selfObject, originCMD);
                        
                        if (CGRectIsEmpty(selfObject.bounds)) return;
                        
                        // 假 bar 不需要延伸 background：它的 frame 由 -[_QMUITransitionNavigationBar updateLayout] 根据真 bar 的 background 位置算出来（真 bar 的 background 已经被延伸到屏幕顶部，所以假 bar 整体也已经是贴顶的），而它自己的 background 则始终铺满自身 bounds。如果这里再去改它的 background，不仅会与它自己的 layoutSubviews 在同一帧内来回设置，还会让假 bar 的位置参与到上述循环中，表现为 push/pop 尤其是手势返回过程中导航栏不断上下抖动。
                        if ([selfObject isKindOfClass:transitionBarClass]) return;
                        
                        UIView *background = [selfObject.subviews qmui_firstMatchWithBlock:^BOOL(__kindof UIView * _Nonnull item) {
                            return [item isKindOfClass:barBackgroundClass];
                        }];
                        if (!background) return;
                        
                        // 除了在布局时校正，还要拦截 background 自身的 frame 变化，把「background 的 frame 一定是延伸后的值」变成一个不变量。
                        // 否则 background 的 frame 会在「系统设置的原始值」和「我们校正后的延伸值」之间反复切换，而 NavigationBarTransition 的假 bar 会在每次 viewWillLayoutSubviews 里读取真 bar 的 background.frame 来决定自己的 frame，两者的布局时机是交错的，于是假 bar 的高度会在新旧两个值之间逐帧跳动，表现为转场时导航栏上下抖动。
                        if (!background.qmui_frameWillChangeBlock) {
                            background.qmui_frameWillChangeBlock = ^CGRect(__kindof UIView * _Nonnull view, CGRect followingFrame) {
                                UINavigationBar *navigationBar = (UINavigationBar *)view.superview;
                                if (![navigationBar isKindOfClass:UINavigationBar.class] || [navigationBar isKindOfClass:transitionBarClass]) return followingFrame;
                                return expectedBackgroundFrame(navigationBar, followingFrame);
                            };
                        }
                        
                        CGRect frame = expectedBackgroundFrame(selfObject, background.frame);
                        if (!CGRectEqualToRect(background.frame, frame)) {
                            // 转场过程中系统可能在 UIView 动画上下文里触发布局，如果这里的校正被隐式动画化，background 会慢一拍才跟上，同样表现为抖动，所以强制不带动画
                            [UIView performWithoutAnimation:^{
                                background.frame = frame;
                            }];
                        }
                    };
                });
            }
        }
        
        // [UIKit Bug] iPhone Duo 上当返回按钮被系统挪到竖栏（vertical bar）里显示时，配置表的 NavBarBackIndicatorImage 不生效，依然显示系统默认的箭头，这里补上自定义的图。
        // 原因是竖栏里的返回按钮由 SwiftUI 侧创建，创建时没有把 UINavigationBar 的 appearance 传进来，于是按钮的 appearanceData 为 nil，取图时便一路 fallback 到系统默认的 chevron.backward，无论用 UINavigationBar.backIndicatorImage 还是 UINavigationBarAppearance 都改不了（iOS 27.2 实测）。
        // 顶部导航栏里的返回按钮用的是 Swift 版本的 visualProvider（UIKit.ButtonBarButtonVisualProvider），不会走到下面这个 ObjC 的 provider，所以这个 hook 不影响常规场景（iPhone 18 Pro 上实测一次都不会进入）。
        // 仅折叠屏设备才会出现竖栏，所以要同时判断机型。iPhone Duo 出厂即搭载 iOS 27.1，所以版本判断只需到 27.1 即可。
        if (@available(iOS 27.1, *)) {
            if (IS_FOLDABLE_DEVICE) {
                
#pragma mark - -[_UIButtonBarButtonVisualProviderIOS _backIndicatorImageForCompact:]
                Class buttonBarButtonVisualProviderClass = NSClassFromString([NSString qmui_stringByConcat:@"_", @"UIButtonBar", @"Button", @"VisualProvider", @"IOS", nil]);
                SEL backIndicatorImageForCompactSelector = NSSelectorFromString([NSString qmui_stringByConcat:@"_", @"backIndicator", @"Image", @"ForCompact:", nil]);
                if ([buttonBarButtonVisualProviderClass instancesRespondToSelector:backIndicatorImageForCompactSelector]) {
                    OverrideImplementation(buttonBarButtonVisualProviderClass, backIndicatorImageForCompactSelector, ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
                        return ^UIImage *(NSObject *selfObject, BOOL firstArgv) {
                            
                            // call super
                            UIImage *(*originSelectorIMP)(id, SEL, BOOL);
                            originSelectorIMP = (UIImage *(*)(id, SEL, BOOL))originalIMPProvider();
                            UIImage *result = originSelectorIMP(selfObject, originCMD, firstArgv);
                            
                            // 竖栏里的按钮不在 UINavigationBar 的 view 层级内，无法反查它属于哪条 bar，所以只能使用配置表的全局值，业务针对单个 bar 设置的 backIndicatorImage 无法在竖栏里生效。
                            // 这里用的 NavBarBackIndicatorImage 是经过 SizeNavBarBackIndicatorImageAutomatically 处理（尺寸被补白成 (13, 21)）后的图，与顶部导航栏保持一致，暂不针对竖栏单独处理。
                            if (!QMUICMIActivated || !NavBarBackIndicatorImage) return result;
                            
                            // appearanceData 非空说明系统已经把某条 bar 的 appearance 传给了这个按钮，此时它取到的图就是业务设置的值，不需要我们干预
                            NSObject *button = [selfObject qmui_valueForKey:@"button"];
                            if (!button || [button qmui_valueForKey:[NSString qmui_stringByConcat:@"appearance", @"Data", nil]]) return result;
                            
                            return NavBarBackIndicatorImage;
                        };
                    });
                }
            }
        }
        
        // [UIKit Bug] iOS 12 及以上的系统，如果设置了自己的 leftBarButtonItem，且 title 很长时，则当 pop 的时候，title 会瞬间跳到左边，与 leftBarButtonItem 重叠
        // https://github.com/Tencent/QMUI_iOS/issues/1217
        // _UITAMICAdaptorView
        Class adaptorClass = NSClassFromString([NSString qmui_stringByConcat:@"_", @"UITAMIC", @"Adaptor", @"View", nil]);
        
        // -[_UINavigationBarContentView didAddSubview:]
        OverrideImplementation(NSClassFromString([NSString qmui_stringByConcat:@"_", @"UINavigationBar", @"ContentView", nil]), @selector(didAddSubview:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UIView *selfObject, UIView *firstArgv) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, UIView *);
                originSelectorIMP = (void (*)(id, SEL, UIView *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, firstArgv);
                
                if ([firstArgv isKindOfClass:adaptorClass] || [firstArgv isKindOfClass:UILabel.class]) {
                    firstArgv.qmui_frameWillChangeBlock = ^CGRect(__kindof UIView * _Nonnull view, CGRect followingFrame) {
                        if ([view qmui_getBoundObjectForKey:kShouldFixTitleViewBugKey]) {
                            followingFrame = [[view qmui_getBoundObjectForKey:kShouldFixTitleViewBugKey] CGRectValue];
                        }
                        return followingFrame;
                    };
                }
            };
        });
        
        void (^boundTitleViewMinXBlock)(UINavigationBar *, BOOL) = ^void(UINavigationBar *navigationBar, BOOL cleanup) {
            
            if (!navigationBar.topItem.leftBarButtonItem) return;
            
            UIView *titleView = nil;
            UIView *adapterView = navigationBar.topItem.titleView.superview;
            if ([adapterView isKindOfClass:adaptorClass]) {
                titleView = adapterView;
            } else {
                titleView = [navigationBar.qmui_contentView.subviews qmui_filterWithBlock:^BOOL(__kindof UIView * _Nonnull item) {
                    return [item isKindOfClass:UILabel.class];
                }].firstObject;
            }
            if (!titleView) return;
            
            if (cleanup) {
                [titleView qmui_bindObject:nil forKey:kShouldFixTitleViewBugKey];
            } else if (CGRectGetWidth(titleView.frame) > CGRectGetWidth(navigationBar.bounds) / 2) {
                [titleView qmui_bindObject:[NSValue valueWithCGRect:titleView.frame] forKey:kShouldFixTitleViewBugKey];
            }
        };
        
        // // - [UINavigationBar _popNavigationItemWithTransition:]
        // - (id) _popNavigationItemWithTransition:(int)arg1; (0x1a15513a0)
        OverrideImplementation([UINavigationBar class], NSSelectorFromString([NSString qmui_stringByConcat:@"_", @"popNavigationItem", @"With", @"Transition:", nil]), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^id(UINavigationBar *selfObject, NSInteger firstArgv) {
                
                boundTitleViewMinXBlock(selfObject, NO);
                
                // call super
                id (*originSelectorIMP)(id, SEL, NSInteger);
                originSelectorIMP = (id (*)(id, SEL, NSInteger))originalIMPProvider();
                id result = originSelectorIMP(selfObject, originCMD, firstArgv);
                return result;
            };
        });
        
        // - (void) _completePopOperationAnimated:(BOOL)arg1 transitionAssistant:(id)arg2; (0x1a1551668)
        OverrideImplementation([UINavigationBar class], NSSelectorFromString([NSString qmui_stringByConcat:@"_", @"complete", @"PopOperationAnimated:", @"transitionAssistant:", nil]), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, BOOL firstArgv, id secondArgv) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, BOOL, id);
                originSelectorIMP = (void (*)(id, SEL, BOOL, id))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, firstArgv, secondArgv);
                
                boundTitleViewMinXBlock(selfObject, YES);
            };
        });
        
        // 以下是将旧版修改 UINavigationBar 样式的接口转换成用 UINavigationBarAppearance 的新接口去设置（因为新旧方法是互斥的，所以统一都用新方法，与 QMUIConfiguration.m 对应）。
        // 但这样有个风险，因为 QMUIConfiguration 配置表里都是用 appearance 的方式去设置 standardAppearance，所以如果在 UINavigationBar 实例被添加到 window 之前修改过旧版任意一个样式接口，就会导致一个新的 UINavigationBarAppearance 对象被设置给 standardAppearance 属性，这样系统就会认为你这个 UINavigationBar 实例自定义了 standardAppearance，那么当它被 moveToWindow 时就不会自动应用 appearance 的值了，因此需要保证在添加到 window 前不要自行修改属性
            
        void (^syncAppearance)(UINavigationBar *, void(^barActionBlock)(UINavigationBarAppearance *appearance)) = ^void(UINavigationBar *navigationBar, void(^barActionBlock)(UINavigationBarAppearance *appearance)) {
            if (!barActionBlock) return;
            
            // 需要确保这里获取到的 navigationBar.standardAppearance 是已经被应用了 UIAppearance 全局样式后的值，否则会出现下方 issue 描述的问题
            // https://github.com/Tencent/QMUI_iOS/issues/1437
            UINavigationBarAppearance *appearance = navigationBar.standardAppearance;
            barActionBlock(appearance);
            navigationBar.standardAppearance = appearance;
            if (QMUICMIActivated && NavBarUsesStandardAppearanceOnly) {
                navigationBar.scrollEdgeAppearance = appearance;
            }
        };
        
        OverrideImplementation([UINavigationBar class], @selector(setBarTintColor:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, UIColor *barTintColor) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, UIColor *);
                originSelectorIMP = (void (*)(id, SEL, UIColor *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, barTintColor);
                
                syncAppearance(selfObject, ^void(UINavigationBarAppearance *appearance) {
                    appearance.backgroundColor = barTintColor;
                });
            };
        });
        
        OverrideImplementation([UINavigationBar class], @selector(barTintColor), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^UIColor *(UINavigationBar *selfObject) {
                return selfObject.standardAppearance.backgroundColor;
            };
        });
        
        OverrideImplementation([UINavigationBar class], @selector(setBackgroundImage:forBarPosition:barMetrics:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, UIImage *image, UIBarPosition barPosition, UIBarMetrics barMetrics) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, UIImage *, UIBarPosition, UIBarMetrics);
                originSelectorIMP = (void (*)(id, SEL, UIImage *, UIBarPosition, UIBarMetrics))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, image, barPosition, barMetrics);
                
                syncAppearance(selfObject, ^void(UINavigationBarAppearance *appearance) {
                    appearance.backgroundImage = image;
                });
            };
        });
        
        OverrideImplementation([UINavigationBar class], @selector(backgroundImageForBarPosition:barMetrics:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^UIImage *(UINavigationBar *selfObject, UIBarPosition firstArgv, UIBarMetrics secondArgv) {
                return selfObject.standardAppearance.backgroundImage;
            };
        });
        
        OverrideImplementation([UINavigationBar class], @selector(setShadowImage:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, UIImage *shadowImage) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, UIImage *);
                originSelectorIMP = (void (*)(id, SEL, UIImage *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, shadowImage);
                
                syncAppearance(selfObject, ^void(UINavigationBarAppearance *appearance) {
                    appearance.shadowImage = shadowImage;
                });
            };
        });
        
        OverrideImplementation([UINavigationBar class], @selector(shadowImage), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^UIImage *(UINavigationBar *selfObject) {
                return selfObject.standardAppearance.shadowImage;
            };
        });
        
        OverrideImplementation([UINavigationBar class], @selector(setBarStyle:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, UIBarStyle barStyle) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, UIBarStyle);
                originSelectorIMP = (void (*)(id, SEL, UIBarStyle))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, barStyle);
                
                syncAppearance(selfObject, ^void(UINavigationBarAppearance *appearance) {
                    appearance.backgroundEffect = [UIBlurEffect effectWithStyle:barStyle == UIBarStyleDefault ? UIBlurEffectStyleSystemChromeMaterialLight : UIBlurEffectStyleSystemChromeMaterialDark];
                });
            };
        });
        
        // UINavigationBarAppearance 没有与 barStyle 对应的属性，所以 barStyle 的 getter 无法转换
        
        OverrideImplementation([UINavigationBar class], @selector(setTitleTextAttributes:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, NSDictionary<NSAttributedStringKey, id> *titleTextAttributes) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, NSDictionary<NSAttributedStringKey, id> *);
                originSelectorIMP = (void (*)(id, SEL, NSDictionary<NSAttributedStringKey, id> *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, titleTextAttributes);
                
                syncAppearance(selfObject, ^void(UINavigationBarAppearance *appearance) {
                    appearance.titleTextAttributes = titleTextAttributes;
                });
            };
        });
        
        if (!QMUICMIActivated) return;
        if (!(NavBarRemoveBackgroundEffectAutomatically || TabBarRemoveBackgroundEffectAutomatically || ToolBarRemoveBackgroundEffectAutomatically)
            && !(NavBarUsesStandardAppearanceOnly || TabBarUsesStandardAppearanceOnly || ToolBarUsesStandardAppearanceOnly)) return;
        
        // - [_UIBarBackground updateBackground]
        OverrideImplementation(barBackgroundClass, NSSelectorFromString(@"updateBackground"), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UIView *selfObject) {
                
                // call super
                void (*originSelectorIMP)(id, SEL);
                originSelectorIMP = (void (*)(id, SEL))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD);
                
                if (!selfObject.superview) return;
                if (!NavBarRemoveBackgroundEffectAutomatically && !NavBarUsesStandardAppearanceOnly && [selfObject.superview isKindOfClass:UINavigationBar.class]) return;
                if (!TabBarRemoveBackgroundEffectAutomatically && !TabBarUsesStandardAppearanceOnly && [selfObject.superview isKindOfClass:UITabBar.class]) return;
                if (!ToolBarRemoveBackgroundEffectAutomatically && !ToolBarUsesStandardAppearanceOnly && [selfObject.superview isKindOfClass:UIToolbar.class]) return;
                
                UIImageView *backgroundImageView1 = [selfObject valueForKey:@"_colorAndImageView1"];
                UIImageView *backgroundImageView2 = [selfObject valueForKey:@"_colorAndImageView2"];
                UIVisualEffectView *backgroundEffectView1 = [selfObject valueForKey:@"_effectView1"];
                UIVisualEffectView *backgroundEffectView2 = [selfObject valueForKey:@"_effectView2"];
                
                // iOS 14 系统默认特性是存在 backgroundImage 则不存在其他任何背景，但如果存在 barTintColor 则磨砂 view 也可以共存。
                // iOS 15 系统默认特性是 backgroundImage、backgroundColor、backgroundEffect 三者都可以共存，其中前两者共用 _colorAndImageView，而我们这个开关为了符合 iOS 14 的特性，仅针对 _colorAndImageView 是因为 backgroundImage 存在而出现的情况做处理。
                if (NavBarRemoveBackgroundEffectAutomatically || TabBarRemoveBackgroundEffectAutomatically || ToolBarRemoveBackgroundEffectAutomatically) {
                    BOOL hasBackgroundImage1 = backgroundImageView1 && backgroundImageView1.superview && !backgroundImageView1.hidden && backgroundImageView1.image;
                    BOOL hasBackgroundImage2 = backgroundImageView2 && backgroundImageView2.superview && !backgroundImageView2.hidden && backgroundImageView2.image;
                    BOOL shouldHideEffectView = hasBackgroundImage1 || hasBackgroundImage2;
                    if (shouldHideEffectView) {
                        backgroundEffectView1.hidden = YES;
                        backgroundEffectView2.hidden = YES;
                    } else {
                        // 把 backgroundImage 置为 nil，理应要恢复 effectView 的显示，但由于 iOS 15 里 effectView 有2个，什么时候显示哪个取决于 contentScrollView 的滚动位置，而这个位置在当前上下文里我们是无法得知的，所以先不处理了，交给系统在下一次 updateBackground 时刷新吧...
                    }
                }
                
                // 虽然 4.4.0 增加的这些开关会保证 scrollEdgeAppearance 也被设置，但系统始终都会同时显示两份 view（一份 standard 的一份 scrollEdge 的），当你的样式是不透明时没问题，但如果存在半透明，同时显示两份 view 就会导致两个半透明的效果重叠在一起，最终肉眼看到的样式和预期是不符合的，所以 4.4.4 开始，我们会强制让其中一份 view 隐藏掉。
                if (NavBarUsesStandardAppearanceOnly || TabBarUsesStandardAppearanceOnly || ToolBarUsesStandardAppearanceOnly) {
                    backgroundImageView2.hidden = YES;
                    backgroundEffectView2.hidden = YES;
                }
            };
        });
        
        // 尚未应用 UIAppearance 就已经修改 bar 的样式的场景，可能导致 bar 样式无法与全局保持一致，所以这里做个提醒
        // https://github.com/Tencent/QMUI_iOS/issues/1451
        // - [UINavigationBar setStandardAppearance:]
        OverrideImplementation([UINavigationBar class], @selector(setStandardAppearance:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, UINavigationBarAppearance * firstArgv) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, UINavigationBarAppearance *);
                originSelectorIMP = (void (*)(id, SEL, UINavigationBarAppearance *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, firstArgv);
                
                // 这里只希望识别 UINavigationController 自带的 navigationBar，不希望处理业务自己 new 的 bar，所以用 superview 是否为 UILayoutContainerView 来作为判断条件。
                BOOL isSystemBar = [NSStringFromClass(selfObject.superview.class) hasPrefix:@"UILayoutContainer"];
                BOOL alreadyMoveToWindow = !!selfObject.window;
                BOOL isPresenting = NO;
                if (!alreadyMoveToWindow) {
                    UINavigationController *nav = [selfObject.qmui_viewController isKindOfClass:UINavigationController.class] ? selfObject.qmui_viewController : nil;
                     isPresenting = nav && nav.presentedViewController;
                }
                if (isSystemBar && !alreadyMoveToWindow && !isPresenting) {
                    QMUIAssert(NO, @"UINavigationBar (QMUI)", @"试图在 UINavigationBar 尚未添加到 window 上时就修改它的样式，可能导致 UINavigationBar 的样式无法与全局保持一致。");
                }
            };
        });
        
        // [UIKit Bug] UINavigationBar 的 backgroundView 视觉上一直铺到屏幕顶部，但 bar 自身的命中区只从
        // navigationBar.frame.origin.y 开始，于是这段「看得见却点不到」的顶部区域的触摸会穿透到
        // navigationController 当前显示的内容视图，被其中的 scrollView / 手势识别器响应。这里在原命中结果为 nil 时，
        // 把 navigationController.view 顶部到 bar 顶部之间的整段区域都判给 bar 自己吸收，无需再精确计算状态栏
        // 点击区与 bar 之间的那条 gap。
        // 把状态栏区域一并包含进来是无害的：状态栏点击由系统（UIStatusBarTapAction → UIStatusBarManager
        // _handleScrollToTopAtXPosition:）在 app 的 hitTest: 之外处理，本来就不看 app 侧的命中结果。
        //
        // 实测覆盖（iOS 18 ~ iOS 27 区间，均为竖屏）：
        // - 非折叠屏机型：iOS 18.6 / iPhone 16 Pro（空隙 2.33pt）、iOS 26.5 / iPhone 17 Pro（8pt）、
        //   iOS 27.2 / iPhone 18 Pro（8pt），点击这段区域都会穿透到内容视图。
        // - 折叠屏：iOS 27.2 / iPhone Duo 折叠态外屏，状态栏被移到屏幕侧边的竖向区域
        //   （vertical bar），顶部整段 24pt 都会穿透。
        // 两类机型都存在该问题；区间内其余小版本未逐一验证，按同一逻辑处理。
        // iOS 18 以下未测试，行为是否一致未知，所以下面只对 iOS 18+ 安装 hook。
        //
        // 必须 hook hitTest:withEvent: 而不是 pointInside:withEvent:：UINavigationBar 没有自己的 pointInside: 实现
        // （直接替换会改到 UIView 全局），且 iOS 26+ 的 bar 自带 hitTest: 重写会绕过 pointInside:。
        // 注意 QMUINavigationButton.m 里也 hook 了 hitTest:withEvent: 用于扩大 customView 的点击热区，两处都由
        // OverrideImplementation 串成一条链，先后安装都能正确叠加：本 hook 先调原 IMP，只在返回 nil 时兜底。
        if (@available(iOS 18.0, *)) {
#pragma mark - -[UINavigationBar hitTest:withEvent:]
            OverrideImplementation([UINavigationBar class], @selector(hitTest:withEvent:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
                return ^UIView *(UINavigationBar *selfObject, CGPoint point, UIEvent *event) {
                    
                    // call super
                    UIView * (*originSelectorIMP)(id, SEL, CGPoint, UIEvent *);
                    originSelectorIMP = (UIView * (*)(id, SEL, CGPoint, UIEvent *))originalIMPProvider();
                    UIView *result = originSelectorIMP(selfObject, originCMD, point, event);
                    if (result) return result;
                    
                    if (selfObject.hidden || !selfObject.userInteractionEnabled || selfObject.alpha <= 0.01) return nil;
                    if (!selfObject.window) return nil;
                    
                    // 只处理 UINavigationController 自带的 bar：业务自己创建的独立 bar 没有这段由系统布局产生的空隙，
                    // NavigationBarTransition 用于模拟转场的假 bar 的 delegate 为空，也会被排除。
                    if (![selfObject.delegate isKindOfClass:UINavigationController.class]) return nil;
                    UIView *navigationView = selfObject.superview;
                    if (!navigationView) return nil;
                    
                    // 统一用 bar.superview（即 UINavigationController.view，实测为 UILayoutContainerView）的坐标系：
                    // hitTest: 传进来的 point 在 bar.bounds 坐标系里，bar 相对 superview 的几何也在同一个坐标系里，
                    // 只需 convertRect/convertPoint 到 superview 即可，无需绕道 window，也不再依赖 window.windowScene。
                    // 不用 bar.frame 是因为 frame 是 transform 之后的 bounding box，与 convertPoint: 的坐标变换可能不一致。
                    // 上沿取 navigationView.bounds.minY 即可：present sheet 时 bar 上方的 dimming view / presenting VC
                    // 不在这个 view 内；且 hitTest 能走到 bar，本身就说明点已经通过了 navigationView 的 pointInside:。
                    CGRect barFrame = [selfObject convertRect:selfObject.bounds toView:navigationView];
                    CGFloat gapTop = CGRectGetMinY(navigationView.bounds);
                    CGFloat gapBottom = CGRectGetMinY(barFrame);
                    if (gapBottom <= gapTop) return nil;
                    
                    CGRect gapRect = CGRectMake(CGRectGetMinX(barFrame), gapTop, CGRectGetWidth(barFrame), gapBottom - gapTop);
                    CGPoint pointInNavigationView = [selfObject convertPoint:point toView:navigationView];
                    return CGRectContainsPoint(gapRect, pointInNavigationView) ? selfObject : nil;
                };
            });
        }
    });
}

- (UIView *)qmui_contentView {
#ifdef IOS26_SDK_ALLOWED
    if (@available(iOS 26.0, *)) {
        // 如果 contentView 已经被构造出来，则通过遍历 view 层级树的方式获取
        UIView *contentView = [self.subviews qmui_firstMatchWithBlock:^BOOL(__kindof UIView * _Nonnull item) {
            return [NSStringFromClass(item.class) containsString:@"ContentView"];
        }];
        if (contentView) return contentView;
        
        // Xcode 26 编译在 iOS 26 上时，无法用以前的 KVC 方式获取 contentView，所以改为通过 Ivar 获取
        NSObject *provider = [self valueForKey:@"visualProvider"];
        __block UIView *result = nil;
        [provider qmui_getIvarWithName:@"contentView" getterBlock:^(Ivar  _Nonnull ivar) {
            if (strcmp(ivar_getName(ivar), "contentView") != 0) return;
            id value = getObjectIvarValue(provider, ivar);
            if ([value isKindOfClass:UIView.class]) result = value;
        }];
        return result;
    }
#endif
    // 在 bar init 完即可获取到 contentView，虽然此时尚未被添加到 view 上
    return [self valueForKeyPath:@"visualProvider.contentView"];
}

/// -[_UINavigationBarContentView buttonBarMinimumInterItemSpace]，安装 hook 与刷新已存在界面时都要用到，统一在这里拼接，避免两处写法不一致
static SEL qmuinb_buttonBarMinimumInterItemSpaceSelector(void) {
    return NSSelectorFromString([NSString qmui_stringByConcat:@"buttonBar", @"Minimum", @"InterItemSpace", nil]);
}

/**
 让导航栏上同一侧相邻两个 UIBarButtonItem 之间的间距可以被业务调整。

 一、调整的是什么

 调整的是相邻两个按钮（_UIButtonBarButton）边缘之间的距离，不是两个图标之间的视觉距离。按钮内部在图标或文字两侧还有
 系统自带的 padding，这部分本方案不改。以 iOS 18.6 iPhone 上的纯图片按钮为例（实测）：24pt 的图标所在的按钮宽 46pt，
 左右各留 11pt，所以两个图标之间的视觉距离约为 22 + 配置值。配置值为 0 时，紧贴的是两个按钮，而不是两个图标。
 系统默认值是 8，设为 0 也只能把视觉距离从约 30pt 收到约 22pt，变化不大，容易让人误以为没有生效。
 这个 padding 来自 `-[_UIButtonBarButtonVisualProviderIOS _defaultPaddingForInsets:]`，计算方式为
 (barType == 1 ? 22 : 10) - 图片左右 insets，再平分到两侧；贴着 bar 边缘的一侧改用 defaultEdgeSpacing。
 文字按钮、customView 按钮的 padding 尚未实测。

 二、实现原理

 经逆向 UIKitCore 与运行时实测确认，非液态玻璃下这个间距的唯一源头是 _UINavigationBarContentView 的私有方法
 `buttonBarMinimumInterItemSpace`。它返回一个只与 userInterfaceIdiom 有关的定值（iPhone 为 8，iPad 为 6），
 由 `-[_UINavigationBarContentViewLayout _newButtonBar]` 在创建 buttonBar 时读取一次，写入 _UIButtonBar.minimumInterItemSpace。
 实测 hook 它返回 N，相邻两个按钮的间距就精确等于 N。

 三、修改前务必了解的坑

 1. 系统还有一个 `buttonBarMinimumInterGroupSpace`（默认 6），控制的是 group 之间的间距。实测默认情况下同侧的多个
    UIBarButtonItem 属于同一个 group，改它没有额外效果；而它还会参与标题区域的布局计算（会被
    `_updateNavItemContentLayoutGuideEdgeConstraints`、`_getInitialLeadingFreeSpace:trailingFreeSpace:layoutWidth:` 调用），
    影响面更大，所以这里刻意不动它。
 2. 这个 getter 被调用时 contentView 尚未被添加到 navigationBar 上（selfObject.superview 为 nil），无法区分是哪个
    navigationBar 在取值，所以该能力只能做成全局配置，无法做成 UINavigationBar 的实例属性或 UI_APPEARANCE_SELECTOR。
 3. 系统只在创建 buttonBar 时读取一次该值，之后即便重设 items 也不会重新读取，所以修改配置表后需要由
    qmui_updateBarButtonSpacing 刷新已存在的界面。
 4. `setMinimumInterItemSpace:` 在系统内共有 4 个调用方，但只有 `_newButtonBar` 会读这个 getter，其余 3 个
    （_UIButtonGroupViewController、_UIToolbarContentView、__newButtonBar）各有其他来源，所以这里只影响导航栏，不会波及 toolbar。

 四、液态玻璃

 液态玻璃下导航栏按钮的布局改由 Swift 的 NavigationButtonBar 负责，_UINavigationBarContentView 不再出现在视图层级里，
 这个 getter 不会再被调用，配置项自然失效。这正好符合预期：液态玻璃下的按钮带有圆形磨砂背景，改变间距会连带改变磨砂背景的形状，不应该干预。

 生效条件以 IS_LIQUID_GLASS 为准，而不是系统版本：iOS 26.x 可以通过 Info.plist 的 UIDesignRequiresCompatibility
 整体回退旧设计，业务也可以通过 QMUIHelper.qmui_liquidGlassEnabledProvider 自行注入判定。回退后走的仍是
 _UINavigationBarContentView 这套旧实现，此时该配置项应当继续生效。

 但安装 hook 时不能判断 IS_LIQUID_GLASS：本方法由配置表 setter 调用，而配置表在首次访问 QMUICMI 时才应用，可能早至
 某个 +load（实测 +[UIScrollView(QMUI) load] 就会触发）。此时业务的 provider 可能还没注入，读到的值不可靠：若误判为液态玻璃而
 跳过安装，那么之后真实外观是旧设计时，配置项会静默失效，而且因为 oncePerIdentifier 的限制再也装不上。
 因此安装时只检查私有方法是否存在，IS_LIQUID_GLASS 放到 hook 内部实时判断。这个 getter 只会在创建 buttonBar 时被调用，
 那时已处于 view 生命周期内，provider 早已注入完毕；而且它不会被频繁调用，实时判断几乎没有开销。

 由 QMUIConfiguration.navBarButtonSpacing 的 setter 调用，只在业务设置过间距时才安装 hook。
 */
+ (void)qmui_applyBarButtonSpacingIfNeeded {
    [QMUIHelper executeBlock:^{
        
#pragma mark - -[_UINavigationBarContentView buttonBarMinimumInterItemSpace]
        Class contentViewClass = NSClassFromString([NSString qmui_stringByConcat:@"_", @"UINavigationBar", @"ContentView", nil]);
        SEL selector = qmuinb_buttonBarMinimumInterItemSpaceSelector();
        if (![contentViewClass instancesRespondToSelector:selector]) return;
        
        OverrideImplementation(contentViewClass, selector, ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^CGFloat(__unsafe_unretained UIView *selfObject) {
                
                // call super
                CGFloat (*originSelectorIMP)(id, SEL);
                originSelectorIMP = (CGFloat (*)(id, SEL))originalIMPProvider();
                CGFloat originResult = originSelectorIMP(selfObject, originCMD);
                
                // hook 一旦装上就无法卸载，所以每次都实时读取配置表和 IS_LIQUID_GLASS，保证业务把值改回负数或切换外观后能恢复系统默认间距
                if (IS_LIQUID_GLASS) return originResult;
                CGFloat spacing = NavBarButtonSpacing;
                return spacing >= 0 ? spacing : originResult;
            };
        });
    } oncePerIdentifier:@"UINavigationBar applyBarButtonSpacing"];
}

/// 刷新当前这个 navigationBar 上已存在的按钮间距，由 QMUIConfiguration.navBarButtonSpacing 的 setter 调用，不对业务暴露
- (void)qmui_updateBarButtonSpacing {
    // 液态玻璃下不存在这套旧的 buttonBar 实现，理由见 qmui_applyBarButtonSpacingIfNeeded 的注释。
    // 这里可以安全地读取 IS_LIQUID_GLASS：能走到这里说明已经有 navigationController 存在，view 生命周期已经开始，provider 早已注入。
    if (IS_LIQUID_GLASS) return;
    
    UIView *contentView = self.qmui_contentView;
    if (!contentView) return;
    
    // 这里取的是 hook 之后的值：配置表为负数时它返回的就是系统默认间距，所以无需区分「设置间距」与「恢复默认」两种情况
    SEL spacingSelector = qmuinb_buttonBarMinimumInterItemSpaceSelector();
    if (![contentView respondsToSelector:spacingSelector]) return;
    CGFloat spacing = 0;
    [contentView qmui_performSelector:spacingSelector withPrimitiveReturnValue:&spacing];
    
    // 间距值被系统缓存在 _UIButtonBarStackView 持有的 _UIButtonBar 上，而 _UIButtonBar 并不是 UIView，
    // 遍历 view 层级树是找不到它的，只能通过 stackView 的 ivar 拿到后直接修改。
    Class stackViewClass = NSClassFromString([NSString qmui_stringByConcat:@"_", @"UIButtonBar", @"StackView", nil]);
    NSString *buttonBarKey = [NSString qmui_stringByConcat:@"_", @"buttonBar", nil];
    NSString *spacingKey = [NSString qmui_stringByConcat:@"minimum", @"InterItemSpace", nil];
    [contentView.subviews enumerateObjectsUsingBlock:^(__kindof UIView * _Nonnull subview, NSUInteger idx, BOOL * _Nonnull stop) {
        if (![subview isKindOfClass:stackViewClass]) return;
        id buttonBar = [subview qmui_valueForKey:buttonBarKey];
        if (!buttonBar) return;
        [buttonBar qmui_setValue:@(spacing) forKey:spacingKey];
        [subview setNeedsLayout];
    }];
}

- (void)qmuinb_fixTitleViewLayoutInIOS16 {
    // _UINavigationBarTitleControl，在每次转场动画时都会被重建，但无动画则一直都是这个实例（横竖屏切换也是同一个实例）
    Class titleControlClass = NSClassFromString([NSString qmui_stringByConcat:@"_", @"UINavigationBar", @"TitleControl", nil]);
    UIView *titleControl = [self.qmui_contentView.subviews qmui_filterWithBlock:^BOOL(__kindof UIView * _Nonnull item) {
        return [item isKindOfClass:titleControlClass];
    }].firstObject;
    titleControl.qmui_frameWillChangeBlock = ^CGRect(__kindof UIView * _Nonnull view, CGRect followingFrame) {
        followingFrame = CGRectSetY(followingFrame, CGRectGetMinYVerticallyCenterInParentRect(view.superview.bounds, followingFrame));
        return followingFrame;
    };
}

#pragma mark - 修复尺寸为 0 的自定义 titleView 掉出 navigationBar 后再也回不来的 bug

/**
 navigationItem.titleView 在系统内部会被包进 _UITAMICAdaptorView，adaptor 量出 titleView 的尺寸后写进自己的宽高约束，
 系统再据此决定是否显示标题：量出 0 就把标题所在的容器从 navigationBar 上移除，titleView.window 随之变成 nil。

 而 adaptor 只在自己有 window 时才会重新量 titleView：didMoveToWindow、trait 变化等入口都会先判断 window；
 对 titleView 的几何变化监听（-[_UITAMICAdaptorView updateHasGeometryChangeObserver:]，内部就是
 [titleView _addGeometryChangeObserver:adaptor] / _removeGeometryChangeObserver:）也会在离开 window 时注销。
 所以只要 titleView 在被量的那一刻尺寸为 0，之后再给它设内容，adaptor 的约束也一直停在 0，标题再也回不来。常见触发场景：
 1. navigationBar 从隐藏变为显示：QMUI 在 viewWillAppear: 里先显示 navigationBar，之后才在 setupNavigationItems 里设置标题；
 2. push 时 titleView 还是空的，之后异步才填内容（navigationBar 一直显示也会出现）。

 修复方式：adaptor 离开 window 时不注销对 titleView 的几何监听，这样 titleView 之后改 frame 时 adaptor 仍会重新量，
 量出非 0 后系统会把标题容器重新挂回 navigationBar。这里不会给空标题撑出尺寸，有内容才显示，没内容时尺寸仍然是 0。
 只改 sizeThatFits:、不改 frame 的 titleView 不会触发几何变化，需要在内容变化时自己调用 invalidateIntrinsicContentSize，
 QMUINavigationTitleView 已在 -[UIView qmui_setNeedsUpdateNavigationTitleViewLayout] 里处理。

 几何监听表对 observer 是弱引用（-[UIView _addGeometryChangeObserver:] 里用 weak key 的 NSMapTable 存储），
 所以保留监听不会延长 adaptor 的生命周期，adaptor 释放后对应的记录会自动失效。

 实测范围（截至 2026-11）：
 - iOS 27.2 / iPhone Duo（折叠态）、iPhone 18 Pro：复现，修复后正常
 - iOS 18.6 / iPhone 16 Pro：不复现，且系统里没有 updateHasGeometryChangeObserver:，不会安装 hook
 - iOS 26.x、iPhone Duo 展开态：未实测
 该 bug 属于液态玻璃新外观下的导航栏实现，所以生效条件是 IS_LIQUID_GLASS 而不是系统版本：
 iOS 26.x 可通过 Info.plist 的 UIDesignRequiresCompatibility 回退旧外观，业务也可以通过 QMUIHelper.qmui_liquidGlassEnabledProvider 自行注入判定。

 但安装 hook 时不能判断 IS_LIQUID_GLASS：本方法由配置表 setter 调用，而配置表在首次访问 QMUICMI 时才应用，可能早至某个 +load，
 此时业务的 provider 可能还没注入，读到的值不可靠，若据此跳过安装，之后 IS_LIQUID_GLASS 变为 YES 时修复会静默失效。
 因此安装时只检查私有方法是否存在（不存在的系统上不安装），IS_LIQUID_GLASS 放到 hook 内每次实时判断（见 qmui_shouldApplyTitleViewDetachedFix），
 hook 只会在 adaptor 进出 window 时被调用，此时已处于 view 生命周期内，provider 早已注入完毕。

 由 QMUIConfiguration.shouldFixNavigationBarTitleViewDetachedBug 的 setter 调用，只在开关打开时才安装 hook。
 */
static BOOL qmuinb_hasInstalledTitleViewDetachedFix = NO;

/// 修复当前是否应该生效：hook 已安装、开关打开、且处于液态玻璃外观。会被频繁调用，且只应在 view 生命周期内调用（原因见上方 IS_LIQUID_GLASS 的时机说明）。
+ (BOOL)qmui_shouldApplyTitleViewDetachedFix {
    return qmuinb_hasInstalledTitleViewDetachedFix && ShouldFixNavigationBarTitleViewDetachedBug && IS_LIQUID_GLASS;
}

+ (void)qmui_fixTitleViewDetachedBugIfNeeded {
    [QMUIHelper executeBlock:^{
#pragma mark - -[_UITAMICAdaptorView updateHasGeometryChangeObserver:]
        Class adaptorClass = NSClassFromString([NSString qmui_stringByConcat:@"_", @"UITAMIC", @"AdaptorView", nil]);
        SEL selector = NSSelectorFromString([NSString qmui_stringByConcat:@"updateHas", @"GeometryChange", @"Observer:", nil]);
        if (!adaptorClass || ![adaptorClass instancesRespondToSelector:selector]) return;
        qmuinb_hasInstalledTitleViewDetachedFix = YES;
        
        static NSString * const kKeptGeometryChangeObserverKey = @"kKeptGeometryChangeObserverKey";
        OverrideImplementation(adaptorClass, selector, ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UIView *selfObject, BOOL hasObserver) {
                void (*originSelectorIMP)(id, SEL, BOOL) = (void (*)(id, SEL, BOOL))originalIMPProvider();
                BOOL kept = [selfObject qmui_getBoundBOOLForKey:kKeptGeometryChangeObserverKey];
                
                if (!hasObserver) {
                    // hook 一旦装上就无法卸载，所以这里每次都实时判断（开关、IS_LIQUID_GLASS），保证配置表关掉或回退旧外观后能恢复系统行为
                    if ([UINavigationBar qmui_shouldApplyTitleViewDetachedFix]) {
                        // 离开 window：保留监听，只做标记
                        [selfObject qmui_bindBOOL:YES forKey:kKeptGeometryChangeObserverKey];
                        return;
                    }
                    [selfObject qmui_bindBOOL:NO forKey:kKeptGeometryChangeObserverKey];
                    originSelectorIMP(selfObject, originCMD, NO);
                    return;
                }
                
                // 重新进入 window 时系统会再注册一次，先把之前保留的那次注销掉，保证注册与注销的次数一致
                if (kept) {
                    [selfObject qmui_bindBOOL:NO forKey:kKeptGeometryChangeObserverKey];
                    originSelectorIMP(selfObject, originCMD, NO);
                }
                originSelectorIMP(selfObject, originCMD, YES);
            };
        });
    } oncePerIdentifier:@"UINavigationBar swizzled fixTitleViewDetachedBug"];
}

@end
