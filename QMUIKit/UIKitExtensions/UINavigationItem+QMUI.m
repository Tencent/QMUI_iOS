/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  UINavigationItem+QMUI.m
//  qmui
//
//  Created by QMUI Team on 2020/10/28.
//

#import "UINavigationItem+QMUI.h"
#import "UIView+QMUI.h"
#import "QMUICore.h"
#import "NSObject+QMUI.h"

@implementation UINavigationItem (QMUI)

- (UINavigationBar *)qmui_navigationBar {
    // UINavigationItem 内部有个方法可以获取 navigationBar
    if ([self respondsToSelector:@selector(navigationBar)]) {
        return [self performSelector:@selector(navigationBar)];
    }
    return nil;
}

- (UINavigationController *)qmui_navigationController {
    UINavigationBar *navigationBar = self.qmui_navigationBar;
    UINavigationController *navigationController = (UINavigationController *)navigationBar.superview.qmui_viewController;
    if ([navigationController isKindOfClass:UINavigationController.class]) {
        return navigationController;
    }
    // 如果 navigationBar.hidden 为 YES，则上面方式无法获取到 controller，所以尝试通过 delegate 来获取
    if ([navigationBar.delegate isKindOfClass:UINavigationController.class]) {
        return (UINavigationController *)navigationBar.delegate;
    }
    return nil;
}

- (UIViewController *)qmui_viewController {
    UINavigationBar *navigationBar = self.qmui_navigationBar;
    UINavigationController *navigationController = self.qmui_navigationController;
    
    if (!navigationBar || !navigationController) return nil;
    
    NSInteger index = [navigationBar.items indexOfObject:self];
    if (index != NSNotFound && index < navigationController.viewControllers.count) {
        UIViewController *viewController = navigationController.viewControllers[index];
        return viewController;
    }
    return nil;
}

- (UINavigationItem *)qmui_previousItem {
    NSArray<UINavigationItem *> *items = self.qmui_navigationBar.items;
    if (!items.count) return nil;
    NSInteger index = [items indexOfObject:self];
    if (index != NSNotFound && index > 0) return items[index - 1];
    return nil;
}

- (UINavigationItem *)qmui_nextItem {
    NSArray<UINavigationItem *> *items = self.qmui_navigationBar.items;
    if (!items.count) return nil;
    NSInteger index = [items indexOfObject:self];
    if (index != NSNotFound && index < items.count - 1) return items[index + 1];
    return nil;
}

#pragma mark - 修复空内容时 navigationBar 高度被折叠为 0 的 bug

/**
 是否处于已知会出现「空内容时 navigationBar 高度被折叠为 0」的环境。

 实测范围（截至 2026-10）：
 - iOS 27.1 / iPhone Duo（iPhone19,4）：复现
 - iOS 27.0 / iPhone 18 Pro：不复现
 - iOS 26.0、26.2：未实测，故不纳入

 可见这个问题并非「系统版本到了就有」，而是和折叠屏设备的栏布局路径有关，所以这里用
 「iOS 27.1 及以上 && 折叠屏设备」来限定，避免在不存在该问题的环境上白白 hook 系统方法。
 若后续在别的机型或版本上也复现，在这里放宽条件即可。
 */
+ (BOOL)qmuini_hasCollapsingToZeroHeightBug {
    if (@available(iOS 27.1, *)) {
        return IS_FOLDABLE_DEVICE;
    }
    return NO;
}

/**
 内容为空（title 为空、titleView 为 nil 或尺寸为 0、left/rightBarButtonItems 均为空、也没有返回按钮）的
 navigationItem 会让 navigationBar 的高度变成 0，连带 safeAreaInsets.top 也只剩状态栏高度。

 经逆向 UIKitCore 与运行时实测确认，这条链路的唯一源头是 UINavigationItem 的私有方法 `_minimumDesiredHeightForBarMetrics:`：
 它读取 ivar `_minimumDesiredHeights`（一个以 barMetrics 为 key 的 NSMutableDictionary，默认为空），取不到值时返回 0。
 一旦它返回 0 且 item 又没有任何内容可度量，navigationBar 的 intrinsicContentSize、sizeThatFits:、
 `_canCollapseToZeroHeight` 会一并变成 0 / YES，最终由 UINavigationController 把 navBarFrame 的高度布局成 0。

 实测对照（iOS 27.1 / iPhone Duo，内屏竖屏）：
 - 什么都不做：minimumDesiredHeight=0，intrinsic=0，sizeThatFits=0，barFrame.height=0
 - 仅改 `_canCollapseToZeroHeight` 返回 NO：barFrame.height 依旧是 0（它只是派生结果，不是开关）
 - 仅改 intrinsicContentSize 或 sizeThatFits: 返回非 0：barFrame.height 依旧是 0（controller 不读这两个值）
 - 让 `_minimumDesiredHeightForBarMetrics:` 返回任意正值：intrinsic / sizeThatFits / barFrame.height 全部恢复成 58

 所以这里只兜底 `_minimumDesiredHeightForBarMetrics:` 的返回值。注意它是「最小期望高度」而非「最终高度」，
 系统仍会在此基础上算出当前 metrics 下的标准高度（实测传 1 与传 44 得到的最终高度都是 58），
 因此这里给的是一个安全下限，不会把 navigationBar 撑成一个写死的高度。

 由 QMUIConfiguration.shouldFixNavigationBarCollapsingToZeroHeightBug 的 setter 调用，只在开关打开时才安装 hook。
 */
+ (void)qmui_fixCollapsingToZeroHeightBugIfNeeded {
    if (![self qmuini_hasCollapsingToZeroHeightBug]) return;
    
    [QMUIHelper executeBlock:^{
#pragma mark - -[UINavigationItem _minimumDesiredHeightForBarMetrics:]
        SEL selector = NSSelectorFromString([NSString qmui_stringByConcat:@"_", @"minimumDesiredHeight", @"ForBarMetrics:", nil]);
        if (![UINavigationItem instancesRespondToSelector:selector]) return;
        
        OverrideImplementation([UINavigationItem class], selector, ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^CGFloat(UINavigationItem *selfObject, UIBarMetrics barMetrics) {
                CGFloat (*originSelectorIMP)(id, SEL, UIBarMetrics) = (CGFloat (*)(id, SEL, UIBarMetrics))originalIMPProvider();
                CGFloat result = originSelectorIMP(selfObject, originCMD, barMetrics);
                
                // 业务自己设置过最小高度时以业务的为准，不干预
                if (result > 0) return result;
                // hook 一旦装上就无法卸载，所以这里每次都读一遍开关，保证配置表关掉后能恢复系统行为
                if (!ShouldFixNavigationBarCollapsingToZeroHeightBug) return result;
                
                // 给一个安全下限即可，系统会在此基础上算出当前 metrics 下的标准高度
                switch (barMetrics) {
                    case UIBarMetricsCompact:
                    case UIBarMetricsCompactPrompt:
                        return 32;
                    default:
                        return 44;
                }
            };
        });
    } oncePerIdentifier:@"UINavigationItem swizzled fixCollapsingToZeroHeightBug"];
}

@end
