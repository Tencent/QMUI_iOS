/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  UIVisualEffectView+QMUI.m
//  QMUIKit
//
//  Created by MoLice on 2020/7/15.
//

#import "UIVisualEffectView+QMUI.h"
#import "QMUICore.h"
#import "CALayer+QMUI.h"

@interface UIView (QMUI_VisualEffectView)

// 为了方便，这个属性声明在 UIView 里，但实际上只有两个私有的 Visual View 会用到
@property(nonatomic, assign) BOOL qmuive_keepHidden;
@end

@interface UIVisualEffectView ()

@property(nonatomic, assign, readonly) BOOL qmuive_showsForegroundLayer;

/// qmui_foregroundColor、qmui_foregroundGradientColors 谁最后被设置，就由谁来决定前景 layer 的最终样式，避免在刷新主题、刷新辅助功能状态时互相覆盖
@property(nonatomic, assign, readonly) BOOL qmuive_hasSetForegroundGradient;

- (void)qmuive_setupForegroundLayerIfNeeded;
- (void)qmuive_updateForegroundLayer;
- (NSArray<UIColor *> *)qmuive_resolvedForegroundGradientColors;
@end

@implementation UIVisualEffectView (QMUI)

@dynamic qmui_foregroundLayer;
QMUISynthesizeIdStrongProperty(qmui_foregroundLayer, setQmui_foregroundLayer)

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        OverrideImplementation([UIVisualEffectView class], @selector(didAddSubview:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UIVisualEffectView *selfObject, UIView *firstArgv) {
                
                // call super
                void (*originSelectorIMP)(id, SEL, UIView *);
                originSelectorIMP = (void (*)(id, SEL, UIView *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, firstArgv);
                
                [selfObject qmuive_updateSubviews];
            };
        });
        
        ExtendImplementationOfVoidMethodWithoutArguments([UIVisualEffectView class], @selector(layoutSubviews), ^(UIVisualEffectView *selfObject) {
            if (selfObject.qmuive_showsForegroundLayer) {
                selfObject.qmui_foregroundLayer.frame = selfObject.bounds;
            }
        });
    });
}

- (void)qmuive_setupForegroundLayerIfNeeded {
    if (self.qmui_foregroundLayer) return;
    
    // 用 CAGradientLayer 而不是 CALayer，是为了兼顾纯色和渐变两种前景。colors 为 nil 时 CAGradientLayer 不会绘制任何渐变，行为与普通 CALayer 等价，所以纯色路径不受影响
    CAGradientLayer *foregroundLayer = [CAGradientLayer layer];
    [foregroundLayer qmui_removeDefaultAnimations];
    self.qmui_foregroundLayer = foregroundLayer;
    [self.layer addSublayer:foregroundLayer];
    
    [[NSNotificationCenter defaultCenter] removeObserver:self name:UIAccessibilityReduceTransparencyStatusDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(handleReduceTransparencyStatusDidChangeNotification:) name:UIAccessibilityReduceTransparencyStatusDidChangeNotification object:nil];
}

- (BOOL)qmuive_hasSetForegroundGradient {
    // colors 是渐变的唯一开关，locations、startPoint、endPoint 只是渐变的参数，单独设置它们不应该凭空产生一个渐变
    return self.qmui_foregroundGradientColors.count > 0;
}

- (NSArray<UIColor *> *)qmuive_resolvedForegroundGradientColors {
    NSArray<UIColor *> *colors = self.qmui_foregroundGradientColors;
    if (!colors.count) return nil;
    
    // 与纯色的处理保持一致：开启“降低透明度”时强制不透明，从而屏蔽磨砂
    if (UIAccessibilityIsReduceTransparencyEnabled()) {
        NSMutableArray<UIColor *> *opaqueColors = [NSMutableArray arrayWithCapacity:colors.count];
        [colors enumerateObjectsUsingBlock:^(UIColor * _Nonnull color, NSUInteger idx, BOOL * _Nonnull stop) {
            [opaqueColors addObject:[color colorWithAlphaComponent:1]];
        }];
        return opaqueColors;
    }
    return colors;
}

- (void)qmuive_updateForegroundLayer {
    if (!self.qmui_foregroundLayer) return;
    
    BOOL hasSetGradient = self.qmuive_hasSetForegroundGradient;
    UIColor *foregroundColor = self.qmui_foregroundColor;
    
    if (hasSetGradient) {
        // 渐变优先，把纯色清掉，否则 backgroundColor 会盖住渐变
        self.qmui_foregroundLayer.backgroundColor = nil;
        NSArray<UIColor *> *resolvedColors = [self qmuive_resolvedForegroundGradientColors];
        NSMutableArray *cgColors = [NSMutableArray arrayWithCapacity:resolvedColors.count];
        [resolvedColors enumerateObjectsUsingBlock:^(UIColor * _Nonnull color, NSUInteger idx, BOOL * _Nonnull stop) {
            [cgColors addObject:(id)color.CGColor];
        }];
        self.qmui_foregroundLayer.colors = cgColors;
        self.qmui_foregroundLayer.locations = self.qmui_foregroundGradientLocations;
        self.qmui_foregroundLayer.startPoint = self.qmui_foregroundGradientStartPoint;
        self.qmui_foregroundLayer.endPoint = self.qmui_foregroundGradientEndPoint;
    } else {
        self.qmui_foregroundLayer.colors = nil;
        self.qmui_foregroundLayer.locations = nil;
        if (UIAccessibilityIsReduceTransparencyEnabled()) {
            foregroundColor = [foregroundColor colorWithAlphaComponent:1];
        }
        self.qmui_foregroundLayer.backgroundColor = foregroundColor.CGColor;
    }
    
    self.qmui_foregroundLayer.hidden = !hasSetGradient && !foregroundColor;
    [self qmuive_updateSubviews];
    [self setNeedsLayout];
}

static char kAssociatedObjectKey_foregroundColor;
- (void)setQmui_foregroundColor:(UIColor *)qmui_foregroundColor {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_foregroundColor, qmui_foregroundColor, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (qmui_foregroundColor && !self.qmui_foregroundLayer) {
        [self qmuive_setupForegroundLayerIfNeeded];
    }
    if (self.qmui_foregroundLayer) {
        // 纯色与渐变互斥，后设置的生效，所以只要设置了纯色（包括设置为 nil 表示清除纯色）就把渐变也清掉
        [self setQmui_foregroundGradientColors:nil];
        [self qmuive_updateForegroundLayer];
    }
}

- (UIColor *)qmui_foregroundColor {
    return (UIColor *)objc_getAssociatedObject(self, &kAssociatedObjectKey_foregroundColor);
}

static char kAssociatedObjectKey_foregroundGradientColors;
- (void)setQmui_foregroundGradientColors:(NSArray<UIColor *> *)qmui_foregroundGradientColors {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_foregroundGradientColors, qmui_foregroundGradientColors, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (qmui_foregroundGradientColors.count && !self.qmui_foregroundLayer) {
        [self qmuive_setupForegroundLayerIfNeeded];
    }
    if (self.qmui_foregroundLayer) {
        // 纯色与渐变互斥，后设置的生效，所以只要设置了渐变就把纯色也清掉（隐含把 layer.backgroundColor 置 nil）
        if (qmui_foregroundGradientColors.count) {
            objc_setAssociatedObject(self, &kAssociatedObjectKey_foregroundColor, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        [self qmuive_updateForegroundLayer];
    }
}

- (NSArray<UIColor *> *)qmui_foregroundGradientColors {
    return (NSArray<UIColor *> *)objc_getAssociatedObject(self, &kAssociatedObjectKey_foregroundGradientColors);
}

static char kAssociatedObjectKey_foregroundGradientLocations;
- (void)setQmui_foregroundGradientLocations:(NSArray<NSNumber *> *)qmui_foregroundGradientLocations {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_foregroundGradientLocations, qmui_foregroundGradientLocations, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (self.qmui_foregroundLayer) {
        [self qmuive_updateForegroundLayer];
    }
}

- (NSArray<NSNumber *> *)qmui_foregroundGradientLocations {
    return (NSArray<NSNumber *> *)objc_getAssociatedObject(self, &kAssociatedObjectKey_foregroundGradientLocations);
}

static char kAssociatedObjectKey_foregroundGradientStartPoint;
- (void)setQmui_foregroundGradientStartPoint:(CGPoint)qmui_foregroundGradientStartPoint {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_foregroundGradientStartPoint, [NSValue valueWithCGPoint:qmui_foregroundGradientStartPoint], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (self.qmui_foregroundLayer) {
        [self qmuive_updateForegroundLayer];
    }
}

- (CGPoint)qmui_foregroundGradientStartPoint {
    NSValue *value = (NSValue *)objc_getAssociatedObject(self, &kAssociatedObjectKey_foregroundGradientStartPoint);
    // 默认从顶部开始
    return value ? value.CGPointValue : CGPointMake(0.5, 0);
}

static char kAssociatedObjectKey_foregroundGradientEndPoint;
- (void)setQmui_foregroundGradientEndPoint:(CGPoint)qmui_foregroundGradientEndPoint {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_foregroundGradientEndPoint, [NSValue valueWithCGPoint:qmui_foregroundGradientEndPoint], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (self.qmui_foregroundLayer) {
        [self qmuive_updateForegroundLayer];
    }
}

- (CGPoint)qmui_foregroundGradientEndPoint {
    NSValue *value = (NSValue *)objc_getAssociatedObject(self, &kAssociatedObjectKey_foregroundGradientEndPoint);
    // 默认到底部结束，与 startPoint 一起构成垂直渐变
    return value ? value.CGPointValue : CGPointMake(0.5, 1);
}

- (BOOL)qmuive_showsForegroundLayer {
    return self.qmui_foregroundLayer && !self.qmui_foregroundLayer.hidden;
}

- (void)qmuive_updateSubviews {
    if (self.qmui_foregroundLayer) {
        
        // 先放在最背后，然后在遇到磨砂的 backdropLayer 时再放到它前面，因为有些情况下可能不存在 backdropLayer（例如 effect = nil 或者 effect 为 UIVibrancyEffect）
        [self.layer qmui_sendSublayerToBack:self.qmui_foregroundLayer];
        for (NSInteger i = 0; i < self.layer.sublayers.count; i++) {
            CALayer *sublayer = self.layer.sublayers[i];
            if ([NSStringFromClass(sublayer.class) isEqualToString:@"UICABackdropLayer"]) {
                [self.layer insertSublayer:self.qmui_foregroundLayer above:sublayer];
                break;
            }
        }
        
        [self.subviews enumerateObjectsUsingBlock:^(__kindof UIView * _Nonnull subview, NSUInteger idx, BOOL * _Nonnull stop) {
            NSString *className = NSStringFromClass(subview.class);
            if ([className isEqualToString:@"_UIVisualEffectSubview"] || [className isEqualToString:@"_UIVisualEffectFilterView"]) {
                subview.qmuive_keepHidden = !self.qmui_foregroundLayer.hidden;
            }
        }];
    }
}

- (void)handleReduceTransparencyStatusDidChangeNotification:(NSNotification *)notification {
    // 纯色、渐变都要重设一遍，因为两者的透明度都需要根据辅助功能状态重新计算
    [self qmuive_updateForegroundLayer];
}

@end

@implementation UIView (QMUI_VisualEffectView)

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        OverrideImplementation(NSClassFromString(@"_UIVisualEffectSubview"), @selector(setHidden:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UIView *selfObject, BOOL firstArgv) {
                
                if (selfObject.qmuive_keepHidden) {
                    firstArgv = YES;
                }
                
                // call super
                void (*originSelectorIMP)(id, SEL, BOOL);
                originSelectorIMP = (void (*)(id, SEL, BOOL))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, firstArgv);
            };
        });
    });
}

static char kAssociatedObjectKey_keepHidden;
- (void)setQmuive_keepHidden:(BOOL)qmuive_keepHidden {
    objc_setAssociatedObject(self, &kAssociatedObjectKey_keepHidden, @(qmuive_keepHidden), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    // 从语义来看，当 keepHidden = NO 时，并不意味着 hidden 就一定要为 NO，但为了方便添加了 foregroundColor 后再去除 foregroundColor 时做一些恢复性质的操作，这里就实现成 keepHidden = NO 时 hidden = NO
    self.hidden = qmuive_keepHidden;
}

- (BOOL)qmuive_keepHidden {
    return [((NSNumber *)objc_getAssociatedObject(self, &kAssociatedObjectKey_keepHidden)) boolValue];
}

@end
