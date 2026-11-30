//
//  QMUISheetPresentationNavigationBar.h
//  QMUIKit
//
//  Created by molice on 2024/2/27.
//  Copyright © 2024 QMUI Team. All rights reserved.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// 顶部导航栏，样式由 QMUISheetPresentation 控制。
@interface QMUISheetPresentationNavigationBar : UIView

/// 关联的数据源，会自动将其中的标题、按钮都展示出来。
@property(nonatomic, strong, nullable) UINavigationItem *navigationItem;

/// 顶部向下箭头的抓手，默认不显示
@property(nonatomic, strong, readonly) UIImageView *grabber;
@property(nonatomic, assign) UIEdgeInsets grabberMargins;
@end

NS_ASSUME_NONNULL_END
