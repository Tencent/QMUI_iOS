/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  UITabBar+QMUI.m
//  qmui
//
//  Created by QMUI Team on 2017/2/14.
//

#import "UITabBar+QMUI.h"
#import "UITabBar+QMUIBarProtocol.h"
#import "QMUICore.h"
#import "UITabBarItem+QMUI.h"
#import "UIBarItem+QMUI.h"
#import "UIImage+QMUI.h"
#import "UIView+QMUI.h"
#import "UIApplication+QMUI.h"

NSInteger const kLastTouchedTabBarItemIndexNone = -1;

@interface UITabBar ()
@end

@implementation UITabBar (QMUI)

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        
#pragma mark - -[UITabBarButtonLabel setAttributedText:]
        // 修改 UITabBarAppearance.inlineLayoutAppearance.normal.titleTextAttributes[NSForegroundColor] 会导致 UITabBarItem 文字无法完整展示
        // https://github.com/Tencent/QMUI_iOS/issues/1110
        //
        // [UIKit Bug] 使用 UITabBarAppearance 将 UITabBarItem 选中时的字体设置为 bold 则无法完整显示 title
        // https://github.com/Tencent/QMUI_iOS/issues/1286
        OverrideImplementation(NSClassFromString(@"UITabBarButtonLabel"), @selector(setAttributedText:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UILabel *selfObject, NSAttributedString *firstArgv) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, NSAttributedString *);
                originSelectorIMP = (void (*)(id, SEL, NSAttributedString *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, firstArgv);
                
                // 只有在 bold 时才有问题，所以把额外的 sizeToFit 做一些判断，尽量减少调用次数
                UIFont *font = selfObject.font;
                BOOL isBold = [font.fontName containsString:@"bold"];
                if (isBold) {
                    [selfObject sizeToFit];
                }
            };
        });
        
        // 以下是将旧版修改 UITabBar 样式的接口转换成用 UITabBarAppearance 的新接口去设置（因为新旧方法是互斥的，所以统一都用新方法）
        // 但这样有个风险，因为 QMUIConfiguration 配置表里都是用 appearance 的方式去设置 standardAppearance，所以如果在 UITabBar 实例被添加到 window 之前修改过旧版任意一个样式接口，就会导致一个新的 UITabBarAppearance 对象被设置给 standardAppearance 属性，这样系统就会认为你这个 UITabBar 实例自定义了 standardAppearance，那么当它被 moveToWindow 时就不会自动应用 appearance 的值了，因此需要保证在添加到 window 前不要自行修改属性
        void (^syncAppearance)(UITabBar *, void(^barActionBlock)(UITabBarAppearance *appearance), void (^itemActionBlock)(UITabBarItemAppearance *itemAppearance)) = ^void(UITabBar *tabBar, void(^barActionBlock)(UITabBarAppearance *appearance), void (^itemActionBlock)(UITabBarItemAppearance *itemAppearance)) {
            if (!barActionBlock && !itemActionBlock) return;
            
            UITabBarAppearance *appearance = tabBar.standardAppearance;
            if (barActionBlock) {
                barActionBlock(appearance);
            }
            if (itemActionBlock) {
                [appearance qmui_applyItemAppearanceWithBlock:itemActionBlock];
            }
            tabBar.standardAppearance = appearance;
            if (QMUICMIActivated && TabBarUsesStandardAppearanceOnly) {
                tabBar.scrollEdgeAppearance = appearance;
            }
        };
        
#pragma mark - -[UITabBar setTintColor:]
        ExtendImplementationOfVoidMethodWithSingleArgument([UITabBar class], @selector(setTintColor:), UIColor *, ^(UITabBar *selfObject, UIColor *tintColor) {
            syncAppearance(selfObject, nil, ^void(UITabBarItemAppearance *itemAppearance) {
                itemAppearance.selected.iconColor = tintColor;
                
                NSMutableDictionary<NSAttributedStringKey, id> *textAttributes = itemAppearance.selected.titleTextAttributes.mutableCopy;
                textAttributes[NSForegroundColorAttributeName] = tintColor;
                itemAppearance.selected.titleTextAttributes = textAttributes.copy;
            });
        });
        
#pragma mark - -[UITabBar setBarTintColor:]
        ExtendImplementationOfVoidMethodWithSingleArgument([UITabBar class], @selector(setBarTintColor:), UIColor *, ^(UITabBar *selfObject, UIColor *barTintColor) {
            syncAppearance(selfObject, ^void(UITabBarAppearance *appearance) {
                appearance.backgroundColor = barTintColor;
            }, nil);
        });
        
#pragma mark - -[UITabBar setUnselectedItemTintColor:]
        ExtendImplementationOfVoidMethodWithSingleArgument([UITabBar class], @selector(setUnselectedItemTintColor:), UIColor *, ^(UITabBar *selfObject, UIColor *tintColor) {
            syncAppearance(selfObject, nil, ^void(UITabBarItemAppearance *itemAppearance) {
                itemAppearance.normal.iconColor = tintColor;
                
                NSMutableDictionary *textAttributes = itemAppearance.normal.titleTextAttributes.mutableCopy;
                textAttributes[NSForegroundColorAttributeName] = tintColor;
                itemAppearance.normal.titleTextAttributes = textAttributes.copy;
            });
        });
        
#pragma mark - -[UITabBar setBackgroundImage:]
        ExtendImplementationOfVoidMethodWithSingleArgument([UITabBar class], @selector(setBackgroundImage:), UIImage *, ^(UITabBar *selfObject, UIImage *image) {
            syncAppearance(selfObject, ^void(UITabBarAppearance *appearance) {
                appearance.backgroundImage = image;
            }, nil);
        });
        
#pragma mark - -[UITabBar setShadowImage:]
        ExtendImplementationOfVoidMethodWithSingleArgument([UITabBar class], @selector(setShadowImage:), UIImage *, ^(UITabBar *selfObject, UIImage *shadowImage) {
            syncAppearance(selfObject, ^void(UITabBarAppearance *appearance) {
                appearance.shadowImage = shadowImage;
            }, nil);
        });
        
#pragma mark - -[UITabBar setBarStyle:]
        ExtendImplementationOfVoidMethodWithSingleArgument([UITabBar class], @selector(setBarStyle:), UIBarStyle, ^(UITabBar *selfObject, UIBarStyle barStyle) {
            syncAppearance(selfObject, ^void(UITabBarAppearance *appearance) {
                appearance.backgroundEffect = [UIBlurEffect effectWithStyle:barStyle == UIBarStyleDefault ? UIBlurEffectStyleSystemChromeMaterialLight : UIBlurEffectStyleSystemChromeMaterialDark];
            }, nil);
        });
    });
}

@end

@implementation UITabBarAppearance (QMUI)

- (void)qmui_applyItemAppearanceWithBlock:(void (^)(UITabBarItemAppearance * _Nonnull))block {
    block(self.stackedLayoutAppearance);
    block(self.inlineLayoutAppearance);
    block(self.compactInlineLayoutAppearance);
}

@end
