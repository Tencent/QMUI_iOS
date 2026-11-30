//
//  QMUISheetPresentationNavigationBar.m
//  QMUIKit
//
//  Created by molice on 2024/2/27.
//  Copyright © 2024 QMUI Team. All rights reserved.
//

#import "QMUISheetPresentationNavigationBar.h"
#import "QMUICore.h"
#import "QMUIButton.h"
#import "QMUINavigationButton.h"
#import "UIImage+QMUI.h"
#import "QMUILayouter.h"
#import "NSArray+QMUI.h"
#import "UIView+QMUI.h"

@interface QMUISheetPresentationNavigationBar ()
@property(nonatomic, strong) UILabel *titleLabel;
@property(nonatomic, strong) __kindof UIView *titleView;
@property(nonatomic, strong) NSMutableArray<UIView *>*leftButtons;
@property(nonatomic, strong) NSMutableArray<UIView *>*rightButtons;
@end

@implementation QMUISheetPresentationNavigationBar

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.leftButtons = [NSMutableArray array];
        self.rightButtons = [NSMutableArray array];
        self.titleLabel = [[UILabel alloc] init];
        
        _grabber = [[UIImageView alloc] initWithImage:[[QMUIHelper imageWithName:@"QMUI_sheet_grabber"] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate]];
        _grabber.alpha = 0.2;
        _grabber.hidden = YES;
        [self addSubview:self.grabber];
        
        if (QMUICMIActivated) {
            self.titleLabel.font = NavBarTitleFont;
            self.titleLabel.textColor = NavBarTitleColor;
        }
    }
    return self;
}

- (void)updateButtons:(NSMutableArray<UIView *> *)buttons withBarButtonItems:(NSArray<UIBarButtonItem *> *)items {
    [buttons makeObjectsPerformSelector:@selector(removeFromSuperview)];
    [buttons removeAllObjects];
    for (UIBarButtonItem *item in items) {
        if (item.customView) {
            [buttons addObject:item.customView];
        } else if (item.image) {
            QMUIButton *button = [[QMUIButton alloc] init];
            button.titleLabel.font = NavBarButtonFont;
            [button setImage:item.image forState:UIControlStateNormal];
            [button addTarget:item.target action:item.action forControlEvents:UIControlEventTouchUpInside];
            [buttons addObject:button];
        } else if (item.title) {
            QMUIButton *button = [[QMUIButton alloc] init];
            button.titleLabel.font = NavBarButtonFont;
            [button setTitle:item.title forState:UIControlStateNormal];
            [button addTarget:item.target action:item.action forControlEvents:UIControlEventTouchUpInside];
            [buttons addObject:button];
        }
    }
    [buttons enumerateObjectsUsingBlock:^(UIView * _Nonnull obj, NSUInteger idx, BOOL * _Nonnull stop) {
        [self addSubview:obj];
    }];
}

- (void)updateButtonColor:(UIColor *)color forButtons:(NSArray<UIView *> *)buttons {
    [buttons enumerateObjectsUsingBlock:^(UIView * _Nonnull obj, NSUInteger idx, BOOL * _Nonnull stop) {
        if ([obj isKindOfClass:QMUIButton.class]) {
            ((QMUIButton *)obj).tintColorAdjustsTitleAndImage = color;
        } else if ([obj isKindOfClass:UILabel.class]) {
            [self updateTextColor:color forLabel:(UILabel *)obj];
        } else {
            obj.tintColor = color;
        }
    }];
}

- (void)updateTextColor:(UIColor *)textColor forLabel:(UILabel *)label {
    if (!textColor || !label) return;
    NSAttributedString *attributedText = label.attributedText;
    if (attributedText.length) {
        NSRange range;
        [label.attributedText attribute:NSForegroundColorAttributeName atIndex:0 effectiveRange:&range];
        if (range.length == attributedText.length) {
            // 整段文本都是相同颜色的才能修改
            label.textColor = textColor;
        }
    }
}

- (void)setNavigationItem:(UINavigationItem *)navigationItem {
    _navigationItem = navigationItem;
    
    BOOL isGrabberOnly = self.isGrabberOnly;

    // 确定新的 titleView
    UIView *newTitleView = nil;
    if (navigationItem.titleView) {
        newTitleView = navigationItem.titleView;
    } else if (navigationItem.title.length) {
        self.titleLabel.text = navigationItem.title;
        newTitleView = self.titleLabel;
    }
    
    // 仅在 titleView 发生变化时才操作视图层级
    if (self.titleView != newTitleView) {
        [self.titleView removeFromSuperview];
        self.titleView = newTitleView;
        if (newTitleView) {
            [self addSubview:newTitleView];
        }
    } else if (newTitleView.superview != self) {
        // 系统可能会把 titleView 移到别的 view 上，这里每次都给它重新加回来
        [self addSubview:newTitleView];
    }
    
    [self updateButtons:self.leftButtons withBarButtonItems:navigationItem.leftBarButtonItems];
    [self updateButtons:self.rightButtons withBarButtonItems:navigationItem.rightBarButtonItems];
    
    BOOL grabberOnlyChanged = isGrabberOnly != self.isGrabberOnly;

    [self tintColorDidChange];
    [self setNeedsLayout];

    // 可能导致高度变化，这里让父容器重新计算导航栏的高度
    if (grabberOnlyChanged) {
        [self.qmui_viewController.view setNeedsLayout];
    }
}

- (void)tintColorDidChange {
    [super tintColorDidChange];
    UIColor *tintColor = self.tintColor;
    
    if ([self.titleView isKindOfClass:UILabel.class]) {
        [self updateTextColor:tintColor forLabel:(UILabel *)self.titleView];
    } else {
        self.titleView.tintColor = tintColor;
    }
    
    [self updateButtonColor:tintColor forButtons:self.leftButtons];
    [self updateButtonColor:tintColor forButtons:self.rightButtons];
}

- (BOOL)isGrabberOnly {
    return !self.grabber.hidden && self.subviews.count == 1 && self.subviews.firstObject == self.grabber;
}

- (CGSize)sizeThatFits:(CGSize)size {
    // 只有 grabber 时高度动态计算，存在其他元素时按固定高度对待
    if (self.isGrabberOnly) {
        CGFloat height = [self.grabber sizeThatFits:CGSizeMax].height;
        height += UIEdgeInsetsGetVerticalValue(self.grabberMargins);
        return CGSizeMake(size.width, height);
    }
    return CGSizeMake(size.width, 56);
}

- (QMUILayouterItem *)generateLayoutWithButtons:(NSArray<UIView *> *)buttons {
    if (buttons.count) {
        return QMUILayoutHorizontal().verticalAlign(QMUILayouterAlignmentCenter).gap(6).children([buttons qmui_mapWithBlock:^id _Nonnull(UIView * _Nonnull item, NSInteger index) {
            return QMUILayoutItem(item).minSize(44, 36);
        }]).build;
    }
    return QMUILayoutSpacer(0).build;
}

- (void)safeAreaInsetsDidChange {
    [super safeAreaInsetsDidChange];
    // 安全区变化不等于尺寸变化（Duo 竖栏出现/消失时 bounds 可能不变），
    // layoutSubviews 读了 safeAreaInsets，必须在这里触发重算，否则标题与按钮停留在旧安全区
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    // 背景铺满 bar 全宽，前景（抓手、标题、左右按钮）避开左右安全区（竖栏/刘海等，左右可能不对称，分别扣减）。
    // 面板未贴到窗口边缘时（如 iPad 上 568 封顶居中）横向安全区自然为 0，几何与改动前逐像素一致。
    UIEdgeInsets safeAreaInsets = self.safeAreaInsets;
    CGFloat contentMinX = safeAreaInsets.left;
    CGFloat contentWidth = MAX(CGRectGetWidth(self.bounds) - UIEdgeInsetsGetHorizontalValue(safeAreaInsets), 0);
    CGFloat contentMaxX = contentMinX + contentWidth;

    UIEdgeInsets padding = UIEdgeInsetsMake(0, 8 + safeAreaInsets.left, 0, 8 + safeAreaInsets.right);
    if (!self.grabber.hidden) {
        [self.grabber sizeToFit];
        self.grabber.frame = CGRectSetXY(self.grabber.frame, contentMinX + CGFloatGetCenter(contentWidth, CGRectGetWidth(self.grabber.frame)) + self.grabberMargins.left - self.grabberMargins.right, self.grabberMargins.top);
        self.grabber.qmui_outsideEdge = UIEdgeInsetsMake(-self.grabberMargins.top, -(CGRectGetMinX(self.grabber.frame)), -self.grabberMargins.bottom, -(CGRectGetWidth(self.bounds) - CGRectGetMaxX(self.grabber.frame)));// grabber 所在的一整行都响应点击
        padding.top = CGRectGetMaxY(self.grabber.frame);
    }
    CGFloat gap = 6;
    QMUILayouterItem *container = QMUILayoutHorizontal().verticalAlign(QMUILayouterAlignmentCenter).gap(gap).children(@[
        [self generateLayoutWithButtons:self.leftButtons],
        QMUILayoutSpacer(0).grow(1).shrink(1),
        [self generateLayoutWithButtons:self.rightButtons],
    ]).build;
    container.frame = CGRectInsetEdges(self.bounds, padding);
    [container layoutIfNeeded];
    
    // 如果标题比较短，则在导航栏里绝对居中；如果标题比较长，则在摆放完左右按钮后剩余的空间里水平居中。
    // 居中基准是前景可用区间而非 bar 全宽：竖栏只出现在一侧，左右避让量不对称，按全宽居中会让标题偏向竖栏侧。
    CGFloat leftButtonsMaxX = self.leftButtons.count ? CGRectGetMaxX(self.leftButtons.lastObject.frame) + gap : padding.left;
    CGFloat rightButtonsMinX = self.rightButtons.count ? CGRectGetMinX(self.rightButtons.firstObject.frame) - gap : CGRectGetWidth(self.bounds) - padding.right;
    CGFloat titleMaxWidth = rightButtonsMinX - leftButtonsMaxX;
    CGFloat titleHorizontalMarginWhenCenter = MAX(leftButtonsMaxX - contentMinX, contentMaxX - rightButtonsMinX);
    CGFloat titleMaxWidthWhenCenter = contentWidth - titleHorizontalMarginWhenCenter * 2;
    CGSize titleSize = [self.titleView sizeThatFits:CGSizeMax];
    titleSize.height = MIN(titleSize.height, CGRectGetHeight(self.bounds));
    if (titleSize.width <= titleMaxWidthWhenCenter) {
        self.titleView.frame = CGRectMake(contentMinX + CGFloatGetCenter(contentWidth, titleSize.width), padding.top + CGFloatGetCenter(CGRectGetHeight(container.frame), titleSize.height), titleSize.width, titleSize.height);
    } else {
        self.titleView.frame = CGRectMake(leftButtonsMaxX, padding.top + CGFloatGetCenter(CGRectGetHeight(container.frame), titleSize.height), titleMaxWidth, titleSize.height);
    }
}

@end
