/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */
//
//  QMUIBarProtocolPrivate.h
//  QMUIKit
//
//  Created by molice on 2022/5/18.
//

#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@protocol QMUIBarProtocolPrivate <NSObject>

@required
@property(nonatomic, assign) BOOL qmuibar_hasSetEffect;
@property(nonatomic, assign) BOOL qmuibar_hasSetEffectForegroundColor;
@property(nonatomic, assign) BOOL qmuibar_hasSetEffectForegroundGradient;
@property(nonatomic, strong, readonly, nullable) NSArray<UIVisualEffect *> *qmuibar_backgroundEffects;
- (void)qmuibar_updateEffect;
@end

@interface QMUIBarProtocolPrivate : NSObject

+ (void)swizzleBarBackgroundViewIfNeeded;
@end

NS_ASSUME_NONNULL_END
