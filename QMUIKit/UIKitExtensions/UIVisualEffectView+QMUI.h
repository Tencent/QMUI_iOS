/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  UIVisualEffectView+QMUI.h
//  QMUIKit
//
//  Created by MoLice on 2020/7/15.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface UIVisualEffectView (QMUI)

/**
 系统的 UIVisualEffectView 会为不同的 effect 生成不同的 subview 并为其设置对应的 backgroundColor、alpha，这些 subview 的样式我们是修改不了的，如果有设计需求希望在磨砂上方盖一层前景色来调整磨砂效果，总是会受自带的 subview 的影响(例如无法有特别明显的磨砂效果，因为自带的 subview alpha 可能很高，透不过去），因此增加这个属性，当设置一个非 nil 的颜色后，会强制把系统自带的 subview 隐藏掉，只显示你自己的 foregroundColor，从而实现精准的调整。
 
 以 UINavigationBar 为例，当我们通过 UINavigationBar.barTintColor 或者 UINavigationBarAppearance.backgroundEffect/backgroundColor 实现磨砂效果时，我们设置上去的 barTintColor 最终会被系统进行一些运算后产生另一个色值，最终显示出来的色值和我们设置的 barTintColor 是相似但不相等的，如果希望有精准的色值调整，就可以自己获取 UINavigationBar 内部的 UIVisualEffectView，再修改它的 qmui_foregroundColor。
 
 @note 注意这个颜色需要是半透明的，才能透出背后的磨砂，如果设置不透明的色值，就失去了磨砂效果了。
 @note 注意如果开启了系统的“降低透明度”辅助功能开关，此时 qmui_foregroundColor 的效果会变得比较怪异，因此默认会监听 UIAccessibilityIsReduceTransparencyEnabled 的变化，当开启时会强制把 qmui_foregroundColor 改为不透明的，从而屏蔽磨砂的效果。
 */
@property(nonatomic, strong, nullable) UIColor *qmui_foregroundColor;

/// 前景色所在的 layer，在设置过 qmui_foregroundColor 或 qmui_foregroundGradientColors 之后才创建。
/// @note 类型为 CAGradientLayer 而不是普通的 CALayer，是为了支持渐变前景。当 colors 为 nil 时，CAGradientLayer 的行为与普通 CALayer 等价（只有 backgroundColor 生效，不会绘制任何渐变），故纯色路径不受影响。
@property(nonatomic, strong, readonly, nullable) CAGradientLayer *qmui_foregroundLayer;

/**
 磨砂的前景渐变颜色，从上到下（默认方向）依次绘制，用法同 CAGradientLayer.colors。默认为 nil。
 
 与 qmui_foregroundColor 互斥，后设置的生效：设置渐变时会清空 qmui_foregroundColor（表现为把 layer.backgroundColor 置 nil，避免纯色盖住渐变），反之设置 qmui_foregroundColor 时会清空渐变。若两者都为空，则前景 layer 隐藏。
 
 @note 渐变里各段的颜色同样需要是半透明的，才能透出背后的磨砂。
 @note 开启系统的“降低透明度”辅助功能时，渐变各段颜色会被强制改为不透明，与 qmui_foregroundColor 的处理保持一致。
 */
@property(nonatomic, strong, nullable) NSArray<UIColor *> *qmui_foregroundGradientColors;

/// 渐变各段颜色的位置，用法同 CAGradientLayer.locations，数量应与 qmui_foregroundGradientColors 一致。默认为 nil（由系统均分）。
@property(nonatomic, strong, nullable) NSArray<NSNumber *> *qmui_foregroundGradientLocations;

/// 渐变的起点，默认为 (0.5, 0)，即从顶部开始。
@property(nonatomic, assign) CGPoint qmui_foregroundGradientStartPoint;

/// 渐变的终点，默认为 (0.5, 1)，即到底部结束，从而形成垂直渐变。
@property(nonatomic, assign) CGPoint qmui_foregroundGradientEndPoint;
@end

NS_ASSUME_NONNULL_END
