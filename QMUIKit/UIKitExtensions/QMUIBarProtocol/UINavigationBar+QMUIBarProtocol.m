/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */
//
//  UINavigationBar+QMUIBarProtocol.m
//  QMUIKit
//
//  Created by molice on 2022/5/18.
//

#import "UINavigationBar+QMUIBarProtocol.h"
#import "QMUIBarProtocolPrivate.h"
#import "QMUICore.h"
#import "UIVisualEffectView+QMUI.h"
#import "NSArray+QMUI.h"

@interface UINavigationBar ()<QMUIBarProtocolPrivate>
@end

@implementation UINavigationBar (QMUIBarProtocol)

QMUISynthesizeBOOLProperty(qmuibar_hasSetEffect, setQmuibar_hasSetEffect)
QMUISynthesizeBOOLProperty(qmuibar_hasSetEffectForegroundColor, setQmuibar_hasSetEffectForegroundColor)
QMUISynthesizeBOOLProperty(qmuibar_hasSetEffectForegroundGradient, setQmuibar_hasSetEffectForegroundGradient)

BeginIgnoreClangWarning(-Wobjc-protocol-method-implementation)
- (void)qmuibar_updateEffect {
    [self.qmui_effectViews enumerateObjectsUsingBlock:^(UIVisualEffectView * _Nonnull effectView, NSUInteger idx, BOOL * _Nonnull stop) {
        if (self.qmuibar_hasSetEffect) {
            // 这里对 iOS 13 不使用 UITabBarAppearance.backgroundEffect 来修改，是因为反正不管 iOS 10 还是 13，最终都是 setBackgroundEffects: 在起作用，而且不用 UITabBarAppearance 还可以规避与 UIAppearance 机制的冲突
            NSArray<UIVisualEffect *> *effects = self.qmuibar_backgroundEffects;
            [effectView qmui_performSelector:NSSelectorFromString(@"setBackgroundEffects:") withArguments:&effects, nil];
        }
        if (self.qmuibar_hasSetEffectForegroundColor) {
            effectView.qmui_foregroundColor = self.qmui_effectForegroundColor;
        }
        if (self.qmuibar_hasSetEffectForegroundGradient) {
            // 注意顺序：渐变需要在纯色之后设置，因为 qmui_foregroundColor 的 setter 会清空渐变，而渐变的 setter 只有在 colors 非空时才会反向清空纯色
            effectView.qmui_foregroundGradientLocations = self.qmui_effectForegroundGradientLocations;
            effectView.qmui_foregroundGradientStartPoint = self.qmui_effectForegroundGradientStartPoint;
            effectView.qmui_foregroundGradientEndPoint = self.qmui_effectForegroundGradientEndPoint;
            effectView.qmui_foregroundGradientColors = self.qmui_effectForegroundGradientColors;
        }
    }];
}
EndIgnoreClangWarning

// UITabBar、UIVisualEffectView  都有一个私有的方法 backgroundEffects，当 UIVisualEffectView 应用于 UITabBar 场景时，磨砂的效果实际上被放在 backgroundEffects 内，而不是公开接口的 effect 属性里，这里为了方便，将 UITabBar (QMUI).effect 转成可用于 backgroundEffects 的数组
- (NSArray<UIVisualEffect *> *)qmuibar_backgroundEffects {
    if (self.qmuibar_hasSetEffect) {
        return self.qmui_effect ? @[self.qmui_effect] : nil;
    }
    return nil;
}

#pragma mark - <QMUIBarProtocol>

- (UIView *)qmui_backgroundView {
    return [self qmui_valueForKey:@"_backgroundView"];
}

- (UIImageView *)qmui_shadowImageView {
    // bar 在 init 完就可以获取到 backgroundView 和 shadowView，无需关心调用时机的问题
    return [self.qmui_backgroundView qmui_valueForKey:@"_shadowView1"];
}

- (UIVisualEffectView *)qmui_effectView {
    NSArray<UIVisualEffectView *> *visibleEffectViews = [self.qmui_effectViews qmui_filterWithBlock:^BOOL(UIVisualEffectView * _Nonnull item) {
        return !item.hidden && item.alpha > 0.01 && item.superview;
    }];
    return visibleEffectViews.lastObject;
}

- (NSArray<UIVisualEffectView *> *)qmui_effectViews {
    UIView *backgroundView = self.qmui_backgroundView;
    NSMutableArray<UIVisualEffectView *> *result = NSMutableArray.new;
    UIVisualEffectView *backgroundEffectView1 = [backgroundView valueForKey:@"_effectView1"];
    UIVisualEffectView *backgroundEffectView2 = [backgroundView valueForKey:@"_effectView2"];
    if (backgroundEffectView1) {
        [result addObject:backgroundEffectView1];
    }
    if (backgroundEffectView2) {
        [result addObject:backgroundEffectView2];
    }
    return result.count > 0 ? result : nil;
}

static char kAssociatedObjectKey_effect;
- (void)setQmui_effect:(UIBlurEffect *)qmui_effect {
    if (qmui_effect) {
        [QMUIBarProtocolPrivate swizzleBarBackgroundViewIfNeeded];
    }
    
    BOOL valueChanged = self.qmui_effect != qmui_effect;
    objc_setAssociatedObject(self, &kAssociatedObjectKey_effect, qmui_effect, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (valueChanged) {
        self.qmuibar_hasSetEffect = YES;// QMUITheme 切换时会重新赋值，所以可能出现本来就是 nil，还给它又赋值了 nil，这种场景不应该导致 hasSet 标志位改变，所以要把标志位的设置放在 if (valueChanged) 里
        [self qmuibar_updateEffect];
    }
}

- (UIBlurEffect *)qmui_effect {
    return (UIBlurEffect *)objc_getAssociatedObject(self, &kAssociatedObjectKey_effect);
}

static char kAssociatedObjectKey_effectForegroundColor;
static char kAssociatedObjectKey_effectForegroundGradientColors;
- (void)setQmui_effectForegroundColor:(UIColor *)qmui_effectForegroundColor {
    if (qmui_effectForegroundColor) {
        [QMUIBarProtocolPrivate swizzleBarBackgroundViewIfNeeded];
    }
    BOOL valueChanged = ![self.qmui_effectForegroundColor isEqual:qmui_effectForegroundColor];
    objc_setAssociatedObject(self, &kAssociatedObjectKey_effectForegroundColor, qmui_effectForegroundColor, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (valueChanged) {
        self.qmuibar_hasSetEffectForegroundColor = YES;// QMUITheme 切换时会重新赋值，所以可能出现本来就是 nil，还给它又赋值了 nil，这种场景不应该导致 hasSet 标志位改变，所以要把标志位的设置放在 if (valueChanged) 里
        // 渐变与纯色互斥，后设置的生效，所以只要设置了纯色就把渐变数据源也清掉
        objc_setAssociatedObject(self, &kAssociatedObjectKey_effectForegroundGradientColors, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [self qmuibar_updateEffect];
    }
}

- (UIColor *)qmui_effectForegroundColor {
    return (UIColor *)objc_getAssociatedObject(self, &kAssociatedObjectKey_effectForegroundColor);
}

- (void)setQmui_effectForegroundGradientColors:(NSArray<UIColor *> *)qmui_effectForegroundGradientColors {
    if (qmui_effectForegroundGradientColors.count) {
        [QMUIBarProtocolPrivate swizzleBarBackgroundViewIfNeeded];
    }
    BOOL valueChanged = ![self.qmui_effectForegroundGradientColors isEqual:qmui_effectForegroundGradientColors];
    objc_setAssociatedObject(self, &kAssociatedObjectKey_effectForegroundGradientColors, qmui_effectForegroundGradientColors, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (valueChanged) {
        self.qmuibar_hasSetEffectForegroundGradient = YES;// QMUITheme 切换时会重新赋值，所以可能出现本来就是 nil，还给它又赋值了 nil，这种场景不应该导致 hasSet 标志位改变，所以要把标志位的设置放在 if (valueChanged) 里
        // 渐变与纯色互斥，后设置的生效，这里只清数据源，effectView 上的互斥由 UIVisualEffectView(QMUI) 内部处理
        if (qmui_effectForegroundGradientColors.count) {
            objc_setAssociatedObject(self, &kAssociatedObjectKey_effectForegroundColor, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        [self qmuibar_updateEffect];
    }
}

- (NSArray<UIColor *> *)qmui_effectForegroundGradientColors {
    return (NSArray<UIColor *> *)objc_getAssociatedObject(self, &kAssociatedObjectKey_effectForegroundGradientColors);
}

static char kAssociatedObjectKey_effectForegroundGradientLocations;
- (void)setQmui_effectForegroundGradientLocations:(NSArray<NSNumber *> *)qmui_effectForegroundGradientLocations {
    BOOL valueChanged = ![self.qmui_effectForegroundGradientLocations isEqual:qmui_effectForegroundGradientLocations];
    objc_setAssociatedObject(self, &kAssociatedObjectKey_effectForegroundGradientLocations, qmui_effectForegroundGradientLocations, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (valueChanged) {
        self.qmuibar_hasSetEffectForegroundGradient = YES;
        [self qmuibar_updateEffect];
    }
}

- (NSArray<NSNumber *> *)qmui_effectForegroundGradientLocations {
    return (NSArray<NSNumber *> *)objc_getAssociatedObject(self, &kAssociatedObjectKey_effectForegroundGradientLocations);
}

static char kAssociatedObjectKey_effectForegroundGradientStartPoint;
- (void)setQmui_effectForegroundGradientStartPoint:(CGPoint)qmui_effectForegroundGradientStartPoint {
    BOOL valueChanged = !CGPointEqualToPoint(self.qmui_effectForegroundGradientStartPoint, qmui_effectForegroundGradientStartPoint);
    objc_setAssociatedObject(self, &kAssociatedObjectKey_effectForegroundGradientStartPoint, [NSValue valueWithCGPoint:qmui_effectForegroundGradientStartPoint], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (valueChanged) {
        self.qmuibar_hasSetEffectForegroundGradient = YES;
        [self qmuibar_updateEffect];
    }
}

- (CGPoint)qmui_effectForegroundGradientStartPoint {
    NSValue *value = (NSValue *)objc_getAssociatedObject(self, &kAssociatedObjectKey_effectForegroundGradientStartPoint);
    return value ? value.CGPointValue : CGPointMake(0.5, 0);
}

static char kAssociatedObjectKey_effectForegroundGradientEndPoint;
- (void)setQmui_effectForegroundGradientEndPoint:(CGPoint)qmui_effectForegroundGradientEndPoint {
    BOOL valueChanged = !CGPointEqualToPoint(self.qmui_effectForegroundGradientEndPoint, qmui_effectForegroundGradientEndPoint);
    objc_setAssociatedObject(self, &kAssociatedObjectKey_effectForegroundGradientEndPoint, [NSValue valueWithCGPoint:qmui_effectForegroundGradientEndPoint], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (valueChanged) {
        self.qmuibar_hasSetEffectForegroundGradient = YES;
        [self qmuibar_updateEffect];
    }
}

- (CGPoint)qmui_effectForegroundGradientEndPoint {
    NSValue *value = (NSValue *)objc_getAssociatedObject(self, &kAssociatedObjectKey_effectForegroundGradientEndPoint);
    return value ? value.CGPointValue : CGPointMake(0.5, 1);
}

@end
