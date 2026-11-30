/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  QMUILayouterBuilder.h
//  QMUIKit
//
//  Created by QMUI Team on 2024/1/2.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "QMUILayouterLinearHorizontal.h"
#import "QMUILayouterLinearVertical.h"

NS_ASSUME_NONNULL_BEGIN

@class QMUILayouterItemBuilder;
@class QMUILayouterLinearHorizontalBuilder;
@class QMUILayouterLinearVerticalBuilder;

#pragma mark - QMUILayouterItemBuilder

/**
 链式调用的 Item 构建器，继承自 NSObject，通过 build() 方法返回 QMUILayouterItem。
 */
@interface QMUILayouterItemBuilder : NSObject

/// 内部持有的 item 实例
@property(nonatomic, strong, readonly) QMUILayouterItem *item;

/// 创建一个关联 view 的 builder
+ (instancetype)builderWithView:(__kindof UIView * _Nullable)view;

#pragma mark - Margin

/// 设置外边距 (top, left, bottom, right)
- (QMUILayouterItemBuilder *(^)(CGFloat top, CGFloat left, CGFloat bottom, CGFloat right))margin;

/// 设置四边相同的外边距
- (QMUILayouterItemBuilder *(^)(CGFloat all))marginAll;

#pragma mark - Grow / Shrink

/// 设置拉伸权重，使用 QMUILayouterGrowNever/QMUILayouterGrowMost 或自定义值
- (QMUILayouterItemBuilder *(^)(CGFloat grow))grow;

/// 设置收缩权重，使用 QMUILayouterShrinkNever/QMUILayouterShrinkDefault/QMUILayouterShrinkMost 或自定义值
- (QMUILayouterItemBuilder *(^)(CGFloat shrink))shrink;

#pragma mark - Size

/// 设置固定尺寸 (width, height)
- (QMUILayouterItemBuilder *(^)(CGFloat width, CGFloat height))size;

/// 设置最小尺寸 (width, height)
- (QMUILayouterItemBuilder *(^)(CGFloat width, CGFloat height))minSize;

/// 设置最大尺寸 (width, height)
- (QMUILayouterItemBuilder *(^)(CGFloat width, CGFloat height))maxSize;

#pragma mark - Visibility

/// 自定义可见性判断逻辑，block 参数为当前构建的 item。
/// @note 通常无需调用：实体 item 默认 visible = (view.superview && !view.hidden)，直接设置 view.hidden 即可自动隐藏收拢。
///   仅当可见性取决于业务状态而非 view.hidden 时才需要。形如 `return !view.hidden` 的 block 与默认逻辑等价，属冗余。（详见 QMUILayouterItem.visible 注释）
- (QMUILayouterItemBuilder *(^)(BOOL(^)(QMUILayouterItem *item)))visibleWhen;

/// 当 view 内容为空时自动隐藏（支持 UILabel 判 text、UIImageView 判 image）。本质是 visibleWhen 的内置便捷封装。
/// 适用于「文本/图片为空即隐藏」的常见场景，优先于手写 setHidden: + visibleWhen。
- (QMUILayouterItemBuilder *(^)(void))hiddenWhenEmpty;

#pragma mark - SizeThatFits

/// 自定义尺寸计算逻辑，block 参数为当前 item 和限制尺寸
- (QMUILayouterItemBuilder *(^)(CGSize(^)(QMUILayouterItem *item, CGSize limitSize)))sizeThatFits;

#pragma mark - Debug

/// 设置调试标识符
- (QMUILayouterItemBuilder *(^)(NSString *identifier))identifier;

#pragma mark - Build

/// 构建并返回 QMUILayouterItem
- (QMUILayouterItem *)build;

@end

#pragma mark - QMUILayouterLinearHorizontalBuilder

/**
 链式调用的水平容器构建器，继承自 NSObject，通过 build() 方法返回 QMUILayouterLinearHorizontal。
 */
@interface QMUILayouterLinearHorizontalBuilder : NSObject

/// 内部持有的 item 实例
@property(nonatomic, strong, readonly) QMUILayouterLinearHorizontal *item;

#pragma mark - Children

/// 设置子元素数组，支持混合传入 Builder 和 QMUILayouterItem
- (QMUILayouterLinearHorizontalBuilder *(^)(NSArray *items))children;

#pragma mark - Gap

/// 设置子元素之间的间距
- (QMUILayouterLinearHorizontalBuilder *(^)(CGFloat gap))gap;

#pragma mark - Alignment

/// 设置子元素水平方向的对齐方式
- (QMUILayouterLinearHorizontalBuilder *(^)(QMUILayouterAlignment align))horizontalAlign;

/// 设置子元素垂直方向的对齐方式
- (QMUILayouterLinearHorizontalBuilder *(^)(QMUILayouterAlignment align))verticalAlign;

#pragma mark - Margin

/// 设置外边距 (top, left, bottom, right)
- (QMUILayouterLinearHorizontalBuilder *(^)(CGFloat top, CGFloat left, CGFloat bottom, CGFloat right))margin;

/// 设置四边相同的外边距
- (QMUILayouterLinearHorizontalBuilder *(^)(CGFloat all))marginAll;

#pragma mark - Grow / Shrink

/// 设置拉伸权重
- (QMUILayouterLinearHorizontalBuilder *(^)(CGFloat grow))grow;

/// 设置收缩权重
- (QMUILayouterLinearHorizontalBuilder *(^)(CGFloat shrink))shrink;

#pragma mark - Size

/// 设置最小尺寸 (width, height)
- (QMUILayouterLinearHorizontalBuilder *(^)(CGFloat width, CGFloat height))minSize;

/// 设置最大尺寸 (width, height)
- (QMUILayouterLinearHorizontalBuilder *(^)(CGFloat width, CGFloat height))maxSize;

#pragma mark - Visibility

/// 自定义可见性判断逻辑，block 参数为当前构建的 item。
/// @note 通常无需调用：容器 item 默认 visible = (visibleChildItems.count > 0)，其所有子元素都不可视时容器自动隐藏收拢。
///   形如 `return !(childA.hidden && childB.hidden)` 的 block 与默认逻辑等价，属冗余。（详见 QMUILayouterItem.visible 注释）
- (QMUILayouterLinearHorizontalBuilder *(^)(BOOL(^)(QMUILayouterLinearHorizontal *item)))visibleWhen;

#pragma mark - Debug

/// 设置调试标识符
- (QMUILayouterLinearHorizontalBuilder *(^)(NSString *identifier))identifier;

#pragma mark - Build

/// 构建并返回 QMUILayouterLinearHorizontal
- (QMUILayouterLinearHorizontal *)build;

@end

#pragma mark - QMUILayouterLinearVerticalBuilder

/**
 链式调用的垂直容器构建器，继承自 NSObject，通过 build() 方法返回 QMUILayouterLinearVertical。
 */
@interface QMUILayouterLinearVerticalBuilder : NSObject

/// 内部持有的 item 实例
@property(nonatomic, strong, readonly) QMUILayouterLinearVertical *item;

#pragma mark - Children

/// 设置子元素数组，支持混合传入 Builder 和 QMUILayouterItem
- (QMUILayouterLinearVerticalBuilder *(^)(NSArray *items))children;

#pragma mark - Gap

/// 设置子元素之间的间距
- (QMUILayouterLinearVerticalBuilder *(^)(CGFloat gap))gap;

#pragma mark - Alignment

/// 设置子元素水平方向的对齐方式
- (QMUILayouterLinearVerticalBuilder *(^)(QMUILayouterAlignment align))horizontalAlign;

/// 设置子元素垂直方向的对齐方式
- (QMUILayouterLinearVerticalBuilder *(^)(QMUILayouterAlignment align))verticalAlign;

#pragma mark - Margin

/// 设置外边距 (top, left, bottom, right)
- (QMUILayouterLinearVerticalBuilder *(^)(CGFloat top, CGFloat left, CGFloat bottom, CGFloat right))margin;

/// 设置四边相同的外边距
- (QMUILayouterLinearVerticalBuilder *(^)(CGFloat all))marginAll;

#pragma mark - Grow / Shrink

/// 设置拉伸权重
- (QMUILayouterLinearVerticalBuilder *(^)(CGFloat grow))grow;

/// 设置收缩权重
- (QMUILayouterLinearVerticalBuilder *(^)(CGFloat shrink))shrink;

#pragma mark - Size

/// 设置最小尺寸 (width, height)
- (QMUILayouterLinearVerticalBuilder *(^)(CGFloat width, CGFloat height))minSize;

/// 设置最大尺寸 (width, height)
- (QMUILayouterLinearVerticalBuilder *(^)(CGFloat width, CGFloat height))maxSize;

#pragma mark - Visibility

/// 自定义可见性判断逻辑，block 参数为当前构建的 item。
/// @note 通常无需调用：容器 item 默认 visible = (visibleChildItems.count > 0)，其所有子元素都不可视时容器自动隐藏收拢。
///   形如 `return !(childA.hidden && childB.hidden)` 的 block 与默认逻辑等价，属冗余。（详见 QMUILayouterItem.visible 注释）
- (QMUILayouterLinearVerticalBuilder *(^)(BOOL(^)(QMUILayouterLinearVertical *item)))visibleWhen;

#pragma mark - Debug

/// 设置调试标识符
- (QMUILayouterLinearVerticalBuilder *(^)(NSString *identifier))identifier;

#pragma mark - Build

/// 构建并返回 QMUILayouterLinearVertical
- (QMUILayouterLinearVertical *)build;

@end

#pragma mark - Quick Entry Functions

/// 创建一个关联 view 的 item builder
FOUNDATION_EXPORT QMUILayouterItemBuilder *QMUILayoutItem(__kindof UIView * _Nullable view);

/// 创建一个固定尺寸的空白占位 item builder
FOUNDATION_EXPORT QMUILayouterItemBuilder *QMUILayoutSpacer(CGFloat size);

/// 创建一个水平容器 builder
FOUNDATION_EXPORT QMUILayouterLinearHorizontalBuilder *QMUILayoutHorizontal(void);

/// 创建一个垂直容器 builder
FOUNDATION_EXPORT QMUILayouterLinearVerticalBuilder *QMUILayoutVertical(void);

NS_ASSUME_NONNULL_END
