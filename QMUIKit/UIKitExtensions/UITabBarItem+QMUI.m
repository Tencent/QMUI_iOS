/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  UITabBarItem+QMUI.m
//  qmui
//
//  Created by QMUI Team on 15/7/20.
//

#import "UITabBarItem+QMUI.h"
#import "QMUICore.h"
#import "UIBarItem+QMUI.h"
#import "NSArray+QMUI.h"

@interface UITabBar (QMUITabBarItemDoubleTap)
@property(nonatomic, assign) NSInteger qmuitbi_indexOfDetectingDoubleTapItem;
@property(nonatomic, assign) NSInteger qmuitbi_doubleTapTouchCount;
@end
@implementation UITabBar (QMUITabBarItemDoubleTap)

QMUISynthesizeNSIntegerProperty(qmuitbi_doubleTapTouchCount, setQmuitbi_doubleTapTouchCount)

static char kAssociatedObjectKey_indexOfDetectingDoubleTapItem;
- (void)setQmuitbi_indexOfDetectingDoubleTapItem:(NSInteger)qmuitbi_indexOfDetectingDoubleTapItem {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_indexOfDetectingDoubleTapItem, @(qmuitbi_indexOfDetectingDoubleTapItem), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (NSInteger)qmuitbi_indexOfDetectingDoubleTapItem {
    NSNumber *value = (NSNumber *)objc_getAssociatedObject(self, &kAssociatedObjectKey_indexOfDetectingDoubleTapItem);
    if (!value) {
        return NSNotFound;
    }
    return value.integerValue;
}

// 基于旧版 UITabBar 的实现，仅对 iOS 26 以下的系统，或者 Xcode 16 编译运行在 iOS 26 下的情况有效
- (NSInteger)qmuitbi_indexOfTabBarButton:(UIControl *)tabBarButton {
    // UITabBar.subviews 里的按钮顺序和肉眼看到的顺序不一定一致（例如展示完 tabBar 后再手动修改第一个 item.title，触发其重新构建，则这个新构建的按钮会被摆到 subviews 的最后，但肉眼看它还是在第一个）
    NSArray<UIControl *> *tabBarButtons = [[self.subviews qmui_filterWithBlock:^BOOL(__kindof UIView * _Nonnull item) {
        return [NSStringFromClass(item.class) isEqualToString:@"UITabBarButton"];
    }] sortedArrayUsingComparator:^NSComparisonResult(UIControl * _Nonnull obj1, UIControl * _Nonnull obj2) {
        return CGRectGetMinX(obj1.frame) < CGRectGetMinX(obj2.frame) ? NSOrderedAscending : NSOrderedDescending;
    }];
    NSInteger index = [tabBarButtons indexOfObject:tabBarButton];
    return index;
}

// index 为正在被点击的 item 的 index
- (void)qmuitbi_handleDoubleTapWithItemIndex:(NSInteger)index {
    NSInteger selectedIndex = [self.items indexOfObject:self.selectedItem];
    if (selectedIndex != index) return;// 只有已经选中的 item 才能响应双击事件
    if (index >= self.items.count) return;
    if (!self.items[index].qmui_doubleTapBlock) return;
    
    // 如果一定时间后仍未触发双击，则废弃当前的点击状态
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self qmuitbi_revertItemDoubleTap];
    });
    
    if (self.qmuitbi_indexOfDetectingDoubleTapItem == NSNotFound) {
        self.qmuitbi_indexOfDetectingDoubleTapItem = index;
    } else if (self.qmuitbi_indexOfDetectingDoubleTapItem != index) {
        [self qmuitbi_revertItemDoubleTap];
        return;
    }
    
    self.qmuitbi_doubleTapTouchCount++;
    if (self.qmuitbi_doubleTapTouchCount == 2) {
        self.items[index].qmui_doubleTapBlock(self.items[index], index);
        [self qmuitbi_revertItemDoubleTap];
    }
}

- (void)qmuitbi_revertItemDoubleTap {
    self.qmuitbi_indexOfDetectingDoubleTapItem = NSNotFound;
    self.qmuitbi_doubleTapTouchCount = 0;
}

@end

@implementation UITabBarItem (QMUI)

static char kAssociatedObjectKey_doubleTapBlock;
- (void)setQmui_doubleTapBlock:(void (^)(UITabBarItem * _Nonnull, NSInteger))qmui_doubleTapBlock {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_doubleTapBlock, qmui_doubleTapBlock, OBJC_ASSOCIATION_COPY_NONATOMIC);
    [QMUIHelper executeBlock:^{
        // 用 IS_LIQUID_GLASS 而不是 @available 判断：hook 哪个私有方法取决于 tabBar 实际用的是哪套实现，
        // 而旧实现除了「系统低于 iOS 26」「Base SDK 低于 iOS 26」外，还可能来自业务在运行时切换回旧外观。
        // 若在切换后仍按系统版本去 hook _didSelectButtonForItem:，该方法不会被调用，双击回调会完全失效。
        if (IS_LIQUID_GLASS) {
            // iOS 26 的液态玻璃 tabBar 支持滑动选择 item，它的滑动、点击，均由同一个 gestureRecognizer 实现，所以自行添加到 UITabButton 上的 target-action 事件是不会触发的，只能通过 hook 私有方法实现
#pragma mark - -[UITabBar _didSelectButtonForItem:]
            OverrideImplementation([UITabBar class], NSSelectorFromString([NSString qmui_stringByConcat:@"_", @"didSelectButton", @"ForItem:", nil]), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
                return ^(UITabBar *selfObject, UITabBarItem *tabBarItem) {
                    NSInteger index = [selfObject.items indexOfObject:tabBarItem];
                    [selfObject qmuitbi_handleDoubleTapWithItemIndex:index];
                    
                    // call super
                    void (*originSelectorIMP)(id, SEL, UITabBarItem *);
                    originSelectorIMP = (void (*)(id, SEL, UITabBarItem *))originalIMPProvider();
                    originSelectorIMP(selfObject, originCMD, tabBarItem);
                };
            });
            return;
        }
        
        
#pragma mark - -[UITabBar _buttonUp:]
        // 基于旧版 UITabBar 的实现，对 iOS 26 以下的系统、Xcode 16 编译运行在 iOS 26 下、以及运行时回退了新外观这三种情况有效
        OverrideImplementation([UITabBar class], NSSelectorFromString([NSString qmui_stringByConcat:@"_", @"button", @"Up:", nil]), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UITabBar *selfObject, UIControl *tabBarButton) {
                NSInteger index = [selfObject qmuitbi_indexOfTabBarButton:tabBarButton];
                [selfObject qmuitbi_handleDoubleTapWithItemIndex:index];
                
                // call super
                void (*originSelectorIMP)(id, SEL, UIControl *);
                originSelectorIMP = (void (*)(id, SEL, UIControl *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, tabBarButton);
            };
        });
    } oncePerIdentifier:@"UITabBarItem (QMUI) doubleTapBlock"];
}

- (void (^)(UITabBarItem * _Nonnull, NSInteger))qmui_doubleTapBlock {
    return (void (^)(UITabBarItem * _Nonnull, NSInteger))objc_getAssociatedObject(self, &kAssociatedObjectKey_doubleTapBlock);
}

- (UIImageView *)qmui_imageView {
    return [self.class qmui_imageViewInTabBarButton:self.qmui_view];
}

+ (UIImageView *)qmui_imageViewInTabBarButton:(UIView *)tabBarButton {
    if (!tabBarButton) {
        return nil;
    }
    // 同样以 IS_LIQUID_GLASS 为准：_imageView 是否存在取决于 tabBar 用的是哪套实现，运行时切换回旧外观后仍可通过 _imageView 精确取到
    if (IS_LIQUID_GLASS) {
        // iOS 26 起 UITabBarButton 不再通过 _imageView 暴露图片，改为在视图树内广度优先查找 UIImageView
        NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:tabBarButton];
        while (queue.count > 0) {
            UIView *view = queue.firstObject;
            [queue removeObjectAtIndex:0];
            for (UIView *subview in view.subviews) {
                if ([subview isKindOfClass:UIImageView.class]) {
                    return (UIImageView *)subview;
                }
                [queue addObject:subview];
            }
        }
        return nil;
    }
    return [tabBarButton qmui_valueForKey:@"_imageView"];
}

@end
