/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  QMUIPopupMenuGlassPresenter.h
//  qmui
//
//  Created by QMUI Team on 2026/11/17.
//

#import <UIKit/UIKit.h>
#import "QMUIPopupMenuView.h"

NS_ASSUME_NONNULL_BEGIN

/**
 QMUIPopupMenuView 液态玻璃模式（@c usesLiquidGlass）的内部桥接器，属于私有实现，不对外暴露。

 原理是让系统菜单（UIMenu）只包含一个 UICustomViewMenuElement 元素，于是系统菜单退化成一个「壳」，
 内容则由 QMUIPopupMenuView 自己的 contentView（tableView、itemView、bottomAccessoryView…）提供，
 从而同时获得系统的液态玻璃材质、系统的弹出 / 收起动画，以及 QMUI 原有的全部内容级能力。

 浮层的弹出 / 收起则通过一个透明的锚点 UIControl 桥接：
 · showWithCompletion:   → -[UIControl performPrimaryAction]
 · hideWithCompletion:   → -[UIContextMenuInteraction dismissMenu]
 · sourceRect 定位        → 锚点的 frame + menuAttachmentPointForConfiguration:
 · willShowBlock         → contextMenuInteraction:willDisplayMenuForConfiguration:animator:
 · willHideBlock         → contextMenuInteraction:willEndForConfiguration:animator:
 · didHideBlock          → 上述回调里 animator 的 completion
 */
@interface QMUIPopupMenuGlassPresenter : NSObject

/// 当前环境是否支持液态玻璃模式，综合了系统版本与私有 API 的可用性。为 NO 时调用方应该回退到自绘实现。
+ (BOOL)isSupported;

- (instancetype)initWithMenuView:(QMUIPopupMenuView *)menuView NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;

@property(nonatomic, weak, readonly, nullable) QMUIPopupMenuView *menuView;

/// 系统菜单当前是否正在显示，由 willDisplayMenu 置为 YES、willEnd 的 completion 置为 NO
@property(nonatomic, assign, readonly) BOOL isShowing;

/// 开始展示，返回 NO 表示当前无法以玻璃模式展示（例如找不到承载菜单的 window），调用方应该回退到自绘实现
- (BOOL)showWithCompletion:(nullable void (^)(BOOL finished))completion;

/// 主动收起系统菜单，若当前并未在显示则直接回调 completion
- (void)hideWithCompletion:(nullable void (^)(BOOL finished))completion;

/// 展示过程中内容发生变化（例如 reload、增删 bottomAccessoryView）时，重新计算面板高度。
/// 宽度在系统菜单构建完成后无法再改变，所以这里只更新高度。
- (void)updatePanelSize;

@end

/// 玻璃模式下 contentView 会被搬进系统菜单里，因此需要 menuView 暴露内容布局、以及展示失败的处理入口给 presenter。
/// 这些方法在 QMUIPopupMenuView.m 内实现，只供 presenter 调用。
@interface QMUIPopupMenuView (QMUIPopupMenuGlassPresenter)

/// 布局 contentView 内的 subviews（tableView、bottomAccessoryView）。
/// 自绘模式下由 layoutSubviews 调用，玻璃模式下由 presenter 的宿主容器调用。
- (void)layoutSubviewsInContentView;

/// 玻璃模式展示失败（系统最终没有把菜单显示出来）时由 presenter 回调，menuView 借此把自己恢复为自绘模式的状态
- (void)handleGlassPresentationFailure;

@end

NS_ASSUME_NONNULL_END
