/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  QMUILayouterBuilder.m
//  QMUIKit
//
//  Created by QMUI Team on 2024/1/2.
//

#import "QMUILayouterBuilder.h"
#import "QMUICore.h"

#pragma mark - Helper

/// 将 Builder 数组转换为 QMUILayouterItem 数组
static NSArray<QMUILayouterItem *> *QMUILayouterBuildItems(NSArray *items) {
    NSMutableArray<QMUILayouterItem *> *result = [NSMutableArray arrayWithCapacity:items.count];
    for (id obj in items) {
        if ([obj isKindOfClass:QMUILayouterItemBuilder.class]) {
            [result addObject:[(QMUILayouterItemBuilder *)obj build]];
        } else if ([obj isKindOfClass:QMUILayouterLinearHorizontalBuilder.class]) {
            [result addObject:[(QMUILayouterLinearHorizontalBuilder *)obj build]];
        } else if ([obj isKindOfClass:QMUILayouterLinearVerticalBuilder.class]) {
            [result addObject:[(QMUILayouterLinearVerticalBuilder *)obj build]];
        } else if ([obj isKindOfClass:QMUILayouterItem.class]) {
            [result addObject:obj];
        }
    }
    return result;
}

#pragma mark - QMUILayouterItemBuilder

@interface QMUILayouterItemBuilder ()
@property(nonatomic, strong, readwrite) QMUILayouterItem *item;
@end

@implementation QMUILayouterItemBuilder

+ (instancetype)builderWithView:(__kindof UIView *)view {
    QMUILayouterItemBuilder *builder = [[self alloc] init];
    builder.item = [[QMUILayouterItem alloc] init];
    builder.item.view = view;
    return builder;
}

- (instancetype)init {
    if (self = [super init]) {
        _item = [[QMUILayouterItem alloc] init];
    }
    return self;
}

#pragma mark - Margin

- (QMUILayouterItemBuilder *(^)(CGFloat top, CGFloat left, CGFloat bottom, CGFloat right))margin {
    return ^QMUILayouterItemBuilder *(CGFloat top, CGFloat left, CGFloat bottom, CGFloat right) {
        self.item.margin = UIEdgeInsetsMake(top, left, bottom, right);
        return self;
    };
}

- (QMUILayouterItemBuilder *(^)(CGFloat all))marginAll {
    return ^QMUILayouterItemBuilder *(CGFloat all) {
        self.item.margin = UIEdgeInsetsMake(all, all, all, all);
        return self;
    };
}

#pragma mark - Grow / Shrink

- (QMUILayouterItemBuilder *(^)(CGFloat grow))grow {
    return ^QMUILayouterItemBuilder *(CGFloat grow) {
        self.item.grow = grow;
        return self;
    };
}

- (QMUILayouterItemBuilder *(^)(CGFloat shrink))shrink {
    return ^QMUILayouterItemBuilder *(CGFloat shrink) {
        self.item.shrink = shrink;
        return self;
    };
}

#pragma mark - Size

- (QMUILayouterItemBuilder *(^)(CGFloat width, CGFloat height))size {
    return ^QMUILayouterItemBuilder *(CGFloat width, CGFloat height) {
        if (isinf(height)) {
            // 宽度固定，高度按内容自适应（QMUIViewSelfSizingHeight 语义）
            self.item.sizeThatFitsBlock = ^CGSize(QMUILayouterItem *aItem, CGSize limitSize, CGSize superResult) {
                CGFloat fitHeight = flat([aItem.view sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height);
                return CGSizeMake(width, fitHeight);
            };
        } else {
            // 宽高都固定
            CGSize s = CGSizeMake(width, height);
            self.item.sizeThatFitsBlock = ^CGSize(QMUILayouterItem *aItem, CGSize limitSize, CGSize superResult) {
                return s;
            };
        }
        return self;
    };
}

- (QMUILayouterItemBuilder *(^)(CGFloat width, CGFloat height))minSize {
    return ^QMUILayouterItemBuilder *(CGFloat width, CGFloat height) {
        self.item.minimumSize = CGSizeMake(width, height);
        return self;
    };
}

- (QMUILayouterItemBuilder *(^)(CGFloat width, CGFloat height))maxSize {
    return ^QMUILayouterItemBuilder *(CGFloat width, CGFloat height) {
        self.item.maximumSize = CGSizeMake(width, height);
        return self;
    };
}

#pragma mark - Visibility

- (QMUILayouterItemBuilder *(^)(BOOL(^)(QMUILayouterItem *item)))visibleWhen {
    return ^QMUILayouterItemBuilder *(BOOL(^block)(QMUILayouterItem *item)) {
        self.item.visibleBlock = block;
        return self;
    };
}

- (QMUILayouterItemBuilder *(^)(void))hiddenWhenEmpty {
    return ^QMUILayouterItemBuilder *(void) {
        __weak QMUILayouterItem *weakItem = self.item;
        self.item.visibleBlock = ^BOOL(QMUILayouterItem *aItem) {
            UIView *view = weakItem.view;
            if (!view || view.hidden || !view.superview) {
                return NO;
            }
            if ([view isKindOfClass:UILabel.class]) {
                UILabel *label = (UILabel *)view;
                return label.text.length > 0 || label.attributedText.length > 0;
            }
            if ([view isKindOfClass:UIImageView.class]) {
                UIImageView *imageView = (UIImageView *)view;
                return imageView.image != nil;
            }
            return YES;
        };
        return self;
    };
}

#pragma mark - SizeThatFits

- (QMUILayouterItemBuilder *(^)(CGSize(^)(QMUILayouterItem *item, CGSize limitSize)))sizeThatFits {
    return ^QMUILayouterItemBuilder *(CGSize(^block)(QMUILayouterItem *item, CGSize limitSize)) {
        self.item.sizeThatFitsBlock = ^CGSize(QMUILayouterItem *aItem, CGSize limitSize, CGSize superResult) {
            return block(aItem, limitSize);
        };
        return self;
    };
}

#pragma mark - Debug

- (QMUILayouterItemBuilder *(^)(NSString *identifier))identifier {
    return ^QMUILayouterItemBuilder *(NSString *identifier) {
        self.item.identifier = identifier;
        return self;
    };
}

#pragma mark - Build

- (QMUILayouterItem *)build {
    return self.item;
}

@end

#pragma mark - QMUILayouterLinearHorizontalBuilder

@interface QMUILayouterLinearHorizontalBuilder ()
@property(nonatomic, strong, readwrite) QMUILayouterLinearHorizontal *item;
@end

@implementation QMUILayouterLinearHorizontalBuilder

- (instancetype)init {
    if (self = [super init]) {
        _item = [[QMUILayouterLinearHorizontal alloc] init];
    }
    return self;
}

#pragma mark - Children

- (QMUILayouterLinearHorizontalBuilder *(^)(NSArray *items))children {
    return ^QMUILayouterLinearHorizontalBuilder *(NSArray *items) {
        self.item.childItems = QMUILayouterBuildItems(items);
        return self;
    };
}

#pragma mark - Gap

- (QMUILayouterLinearHorizontalBuilder *(^)(CGFloat gap))gap {
    return ^QMUILayouterLinearHorizontalBuilder *(CGFloat gap) {
        self.item.spacingBetweenItems = gap;
        return self;
    };
}

#pragma mark - Alignment

- (QMUILayouterLinearHorizontalBuilder *(^)(QMUILayouterAlignment align))horizontalAlign {
    return ^QMUILayouterLinearHorizontalBuilder *(QMUILayouterAlignment align) {
        self.item.childHorizontalAlignment = align;
        return self;
    };
}

- (QMUILayouterLinearHorizontalBuilder *(^)(QMUILayouterAlignment align))verticalAlign {
    return ^QMUILayouterLinearHorizontalBuilder *(QMUILayouterAlignment align) {
        self.item.childVerticalAlignment = align;
        return self;
    };
}

#pragma mark - Margin

- (QMUILayouterLinearHorizontalBuilder *(^)(CGFloat top, CGFloat left, CGFloat bottom, CGFloat right))margin {
    return ^QMUILayouterLinearHorizontalBuilder *(CGFloat top, CGFloat left, CGFloat bottom, CGFloat right) {
        self.item.margin = UIEdgeInsetsMake(top, left, bottom, right);
        return self;
    };
}

- (QMUILayouterLinearHorizontalBuilder *(^)(CGFloat all))marginAll {
    return ^QMUILayouterLinearHorizontalBuilder *(CGFloat all) {
        self.item.margin = UIEdgeInsetsMake(all, all, all, all);
        return self;
    };
}

#pragma mark - Grow / Shrink

- (QMUILayouterLinearHorizontalBuilder *(^)(CGFloat grow))grow {
    return ^QMUILayouterLinearHorizontalBuilder *(CGFloat grow) {
        self.item.grow = grow;
        return self;
    };
}

- (QMUILayouterLinearHorizontalBuilder *(^)(CGFloat shrink))shrink {
    return ^QMUILayouterLinearHorizontalBuilder *(CGFloat shrink) {
        self.item.shrink = shrink;
        return self;
    };
}

#pragma mark - Size

- (QMUILayouterLinearHorizontalBuilder *(^)(CGFloat width, CGFloat height))minSize {
    return ^QMUILayouterLinearHorizontalBuilder *(CGFloat width, CGFloat height) {
        self.item.minimumSize = CGSizeMake(width, height);
        return self;
    };
}

- (QMUILayouterLinearHorizontalBuilder *(^)(CGFloat width, CGFloat height))maxSize {
    return ^QMUILayouterLinearHorizontalBuilder *(CGFloat width, CGFloat height) {
        self.item.maximumSize = CGSizeMake(width, height);
        return self;
    };
}

#pragma mark - Visibility

- (QMUILayouterLinearHorizontalBuilder *(^)(BOOL(^)(QMUILayouterLinearHorizontal *item)))visibleWhen {
    return ^QMUILayouterLinearHorizontalBuilder *(BOOL(^block)(QMUILayouterLinearHorizontal *item)) {
        self.item.visibleBlock = ^BOOL(QMUILayouterItem *aItem) {
            return block((QMUILayouterLinearHorizontal *)aItem);
        };
        return self;
    };
}

#pragma mark - Debug

- (QMUILayouterLinearHorizontalBuilder *(^)(NSString *identifier))identifier {
    return ^QMUILayouterLinearHorizontalBuilder *(NSString *identifier) {
        self.item.identifier = identifier;
        return self;
    };
}

#pragma mark - Build

- (QMUILayouterLinearHorizontal *)build {
    return self.item;
}

@end

#pragma mark - QMUILayouterLinearVerticalBuilder

@interface QMUILayouterLinearVerticalBuilder ()
@property(nonatomic, strong, readwrite) QMUILayouterLinearVertical *item;
@end

@implementation QMUILayouterLinearVerticalBuilder

- (instancetype)init {
    if (self = [super init]) {
        _item = [[QMUILayouterLinearVertical alloc] init];
    }
    return self;
}

#pragma mark - Children

- (QMUILayouterLinearVerticalBuilder *(^)(NSArray *items))children {
    return ^QMUILayouterLinearVerticalBuilder *(NSArray *items) {
        self.item.childItems = QMUILayouterBuildItems(items);
        return self;
    };
}

#pragma mark - Gap

- (QMUILayouterLinearVerticalBuilder *(^)(CGFloat gap))gap {
    return ^QMUILayouterLinearVerticalBuilder *(CGFloat gap) {
        self.item.spacingBetweenItems = gap;
        return self;
    };
}

#pragma mark - Alignment

- (QMUILayouterLinearVerticalBuilder *(^)(QMUILayouterAlignment align))horizontalAlign {
    return ^QMUILayouterLinearVerticalBuilder *(QMUILayouterAlignment align) {
        self.item.childHorizontalAlignment = align;
        return self;
    };
}

- (QMUILayouterLinearVerticalBuilder *(^)(QMUILayouterAlignment align))verticalAlign {
    return ^QMUILayouterLinearVerticalBuilder *(QMUILayouterAlignment align) {
        self.item.childVerticalAlignment = align;
        return self;
    };
}

#pragma mark - Margin

- (QMUILayouterLinearVerticalBuilder *(^)(CGFloat top, CGFloat left, CGFloat bottom, CGFloat right))margin {
    return ^QMUILayouterLinearVerticalBuilder *(CGFloat top, CGFloat left, CGFloat bottom, CGFloat right) {
        self.item.margin = UIEdgeInsetsMake(top, left, bottom, right);
        return self;
    };
}

- (QMUILayouterLinearVerticalBuilder *(^)(CGFloat all))marginAll {
    return ^QMUILayouterLinearVerticalBuilder *(CGFloat all) {
        self.item.margin = UIEdgeInsetsMake(all, all, all, all);
        return self;
    };
}

#pragma mark - Grow / Shrink

- (QMUILayouterLinearVerticalBuilder *(^)(CGFloat grow))grow {
    return ^QMUILayouterLinearVerticalBuilder *(CGFloat grow) {
        self.item.grow = grow;
        return self;
    };
}

- (QMUILayouterLinearVerticalBuilder *(^)(CGFloat shrink))shrink {
    return ^QMUILayouterLinearVerticalBuilder *(CGFloat shrink) {
        self.item.shrink = shrink;
        return self;
    };
}

#pragma mark - Size

- (QMUILayouterLinearVerticalBuilder *(^)(CGFloat width, CGFloat height))minSize {
    return ^QMUILayouterLinearVerticalBuilder *(CGFloat width, CGFloat height) {
        self.item.minimumSize = CGSizeMake(width, height);
        return self;
    };
}

- (QMUILayouterLinearVerticalBuilder *(^)(CGFloat width, CGFloat height))maxSize {
    return ^QMUILayouterLinearVerticalBuilder *(CGFloat width, CGFloat height) {
        self.item.maximumSize = CGSizeMake(width, height);
        return self;
    };
}

#pragma mark - Visibility

- (QMUILayouterLinearVerticalBuilder *(^)(BOOL(^)(QMUILayouterLinearVertical *item)))visibleWhen {
    return ^QMUILayouterLinearVerticalBuilder *(BOOL(^block)(QMUILayouterLinearVertical *item)) {
        self.item.visibleBlock = ^BOOL(QMUILayouterItem *aItem) {
            return block((QMUILayouterLinearVertical *)aItem);
        };
        return self;
    };
}

#pragma mark - Debug

- (QMUILayouterLinearVerticalBuilder *(^)(NSString *identifier))identifier {
    return ^QMUILayouterLinearVerticalBuilder *(NSString *identifier) {
        self.item.identifier = identifier;
        return self;
    };
}

#pragma mark - Build

- (QMUILayouterLinearVertical *)build {
    return self.item;
}

@end

#pragma mark - Quick Entry Functions

QMUILayouterItemBuilder *QMUILayoutItem(__kindof UIView *view) {
    return [QMUILayouterItemBuilder builderWithView:view];
}

QMUILayouterItemBuilder *QMUILayoutSpacer(CGFloat size) {
    QMUILayouterItemBuilder *builder = [[QMUILayouterItemBuilder alloc] init];
    builder.item.sizeThatFitsBlock = ^CGSize(QMUILayouterItem *aItem, CGSize limitSize, CGSize superResult) {
        return CGSizeMake(size, size);
    };
    builder.item.visibleBlock = ^BOOL(QMUILayouterItem *aItem) {
        return YES;
    };
    return builder;
}

QMUILayouterLinearHorizontalBuilder *QMUILayoutHorizontal(void) {
    return [[QMUILayouterLinearHorizontalBuilder alloc] init];
}

QMUILayouterLinearVerticalBuilder *QMUILayoutVertical(void) {
    return [[QMUILayouterLinearVerticalBuilder alloc] init];
}
