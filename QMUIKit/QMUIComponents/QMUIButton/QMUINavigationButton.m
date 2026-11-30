/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  QMUINavigationButton.m
//  QMUIKit
//
//  Created by QMUI Team on 2018/4/9.
//

#import "QMUINavigationButton.h"
#import "QMUICore.h"
#import "UIImage+QMUI.h"
#import "UIColor+QMUI.h"
#import "UIViewController+QMUI.h"
#import "QMUINavigationController.h"
#import "UIControl+QMUI.h"
#import "UIView+QMUI.h"
#import "NSString+QMUI.h"
#import "NSObject+QMUI.h"
#import "UINavigationController+QMUI.h"
#import "UINavigationItem+QMUI.h"
#import "UINavigationBar+QMUI.h"
#import "NSArray+QMUI.h"

/**
 *  系统返回按钮里，箭头图片右边缘到文字左边缘的间距。
 *
 *  iOS 18.6 / iPhone 16 Pro 实测（原生 UINavigationController，返回按钮文字为 "Back"）：
 *  图片所在的 _UIModernBarButton frame = (8, 10.33, 16.33, 23)，右边缘 24.33；
 *  文字所在的 _UIModernBarButton frame = (30.33, 10.67, 37.67, 21.33)，左边缘 30.33。
 *  30.33 - 24.33 = 6.0，即此值。
 *
 *  QMUI 用 titleEdgeInsets 把文字往右推这个距离，从而让自定义返回按钮的图文间距与系统一致。
 */
static const CGFloat kSystemBackButtonImageTitleSpacing = 6;

/**
 *  系统返回按钮相对普通 bar item 额外的左缩进。
 *
 *  iOS 18.6 / iPhone 16 Pro 实测：_UINavigationBarContentView.directionalLayoutMargins.leading = 16，
 *  而系统返回按钮的箭头图片左边缘落在 bar 坐标 x = 8，说明系统对返回按钮做了额外 8pt 的左缩进。
 *
 *  QMUI 的自定义返回按钮是作为普通 leftBarButtonItem 布局的（会落在 16），所以在使用自定义返回按钮时
 *  需要把 contentView 的 leading margin 减去这个值，才能让图片左边缘同样落在 8。
 *  具体实现见本文件 UINavigationBar (QMUINavigationButton) 的 +load。
 */
static const CGFloat kSystemBackButtonExtraLeadingIndent = 8;

/**
 *  系统返回按钮箭头在垂直方向的定位参数，用于把 QMUINavigationButtonTypeBack 的箭头对齐到系统的位置。
 *
 *  系统并不是把箭头垂直居中，而是以容器底部为基准锚定的。iOS 18.6 的
 *  -[_UIButtonBarButtonVisualProviderIOS _addVerticalConstraintsForBackIndicatorWithTitleOffset:bottomOffset:useBaselineAlignment:]
 *  建立的约束为：
 *
 *      indicator.bottomAnchor == container.layoutMarginsGuide.bottomAnchor + bottomOffset
 *      // 图片带 baseline 时，左边换成 indicator.lastBaselineAnchor
 *
 *  其中 container 是系统的 _UIButtonBarButton，它的 layoutMargins 来自
 *  -[_UIButtonBarButtonVisualProviderIOS _insetsForCompact:]，上下均为 compact ? 11 : 16；
 *  bottomOffset 来自 -[_UIButtonBarButtonVisualProviderIOS _defaultBackIndicatorBaselineInsetCompact:]，
 *  为 compact ? 3 : (displayScale > 0 ? 5 - 1/displayScale : 4)，再加上图片自身的 alignmentRectInsets.bottom；
 *  图片带 baseline 时 bottomOffset 固定为 0，改为对齐 baseline。
 *
 *  iPhone 16 Pro / iOS 18.6 / @3x 竖屏实测可完整复现：容器高 44，44 - 16 + (5 - 1/3) = 32.6667，
 *  正是系统箭头 imageView 的底边（frame = (8, 12.6667, 12, 20)）。横屏（874 x 402）同样实测通过。
 *
 *  @warning 上述「底边锚定」只在图片高度不超过「容器顶 → 锚定线」的可用高度（此处约 32.6667）时成立。
 *  同机型实测：图高 21/23/30 时系统 imageView 底边恒为 32.6667，而图高 44/60 时系统改为把 imageView
 *  顶边钉在 0、高度夹到 32.6667 并 AspectFit 缩放，不再锚底。本文件的修正逻辑已对此兼容，
 *  详见 backTypeBackIndicatorVerticalOffset 的注释。
 *
 *  而 QMUINavigationButton 的内容是靠 contentVerticalAlignment = Center 居中的，箭头中心必然落在栏的
 *  几何中心 22，比系统的 22.6667 偏上 0.6667（@3x 下 2 个物理像素），所以需要按上述公式修正。
 *
 *  下面四个常量均已通过运行时直接调用上述两个系统方法验证：
 *  _insetsForCompact: 返回 11（compact）/ 16，_defaultBackIndicatorBaselineInsetCompact: 返回 3 / 4.666667。
 *
 *  @warning compact 的两个取值虽已验证，但「compact metrics 下的完整布局」未做端到端实测 —— iPhone 16 Pro
 *  横屏时 compactMetrics 仍为 NO，需要更小屏的 iPhone 横屏才会进入该姿态。
 */
static const CGFloat kSystemBackButtonContainerMargin = 16;
static const CGFloat kSystemBackButtonContainerMarginCompact = 11;
static const CGFloat kSystemBackButtonBaselineInsetBase = 5;
static const CGFloat kSystemBackButtonBaselineInsetCompact = 3;
static const CGFloat kSystemBackButtonBaselineInsetFallback = 4;// displayScale 取不到时系统用的兜底值

/**
 *  QMUI 自绘返回箭头的尺寸与线宽，仅在配置表没有设置 NavBarBackIndicatorImage 时作为兜底使用。
 *
 *  高度 23 对标系统 chevron.backward 的画布高度（iOS 18.6 实测 imageView 为 16.33 x 23）。
 *
 *  @warning 不要把这个尺寸和 kUINavigationBarBackIndicatorImageSize（13 x 21）混为一谈，两者用途不同：
 *  - kUINavigationBarBackIndicatorImageSize 是「补白画布」尺寸，用于把业务图补白后喂给系统的
 *    UINavigationBar.backIndicatorImage。系统会把那张图底部对齐到一个固定框，所以画布高度会直接
 *    影响箭头的视觉垂直位置，必须取一个能让对称补白后的箭头落到系统箭头位置的值（实测最优约 21.67）。
 *  - 这里的尺寸只是「画多大的箭头」。该图放在 QMUINavigationButton 内部，由 UIButton 以
 *    contentVerticalAlignment = Center 垂直居中，画布高度不参与任何对齐计算，因此直接取系统画布高 23。
 */
static const CGSize kQMUISelfDrawnBackIndicatorImageSize = {13, 23};
static const CGFloat kQMUISelfDrawnBackIndicatorLineWidth = 3;

typedef NS_ENUM(NSInteger, QMUINavigationButtonPosition) {
    QMUINavigationButtonPositionNone = -1,  // 不处于navigationBar最左（右）边的按钮，则使用None。用None则不会在alignmentRectInsets里调整位置
    QMUINavigationButtonPositionLeft,       // 用于leftBarButtonItem，如果用于leftBarButtonItems，则只对最左边的item使用，其他item使用QMUINavigationButtonPositionNone
    QMUINavigationButtonPositionRight,      // 用于rightBarButtonItem，如果用于rightBarButtonItems，则只对最右边的item使用，其他item使用QMUINavigationButtonPositionNone
};

@interface QMUINavigationButton()

@property(nonatomic, assign) QMUINavigationButtonPosition buttonPosition;
@property(nonatomic, strong) UIImage *defaultHighlightedImage;// 在 set normal image 时自动拿 normal image 加 alpha 作为 highlighted image
@property(nonatomic, strong) UIImage *defaultDisabledImage;// 在 set normal image 时自动拿 normal image 加 alpha 作为 disabled image
@end


@implementation QMUINavigationButton

- (instancetype)init {
    return [self initWithType:QMUINavigationButtonTypeNormal];
}

- (instancetype)initWithType:(QMUINavigationButtonType)type {
    return [self initWithType:type title:nil];
}

- (instancetype)initWithType:(QMUINavigationButtonType)type title:(NSString *)title {
    if (self = [super initWithFrame:CGRectZero]) {
        _type = type;
        self.buttonPosition = QMUINavigationButtonPositionNone;
        [self setTitle:title forState:UIControlStateNormal];
        [self renderButtonStyle];
        [self sizeToFit];
    }
    return self;
}

- (instancetype)initWithImage:(UIImage *)image {
    if (self = [self initWithType:QMUINavigationButtonTypeImage]) {
        [self setImage:image forState:UIControlStateNormal];
        [self sizeToFit];
    }
    return self;
}

- (void)renderButtonStyle {
    UIFont *font = NavBarButtonFont;
    if (font) {
        self.titleLabel.font = font;
    }
    self.titleLabel.backgroundColor = UIColorClear;
    self.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    self.contentHorizontalAlignment = UIControlContentHorizontalAlignmentCenter;
    self.contentVerticalAlignment = UIControlContentVerticalAlignmentCenter;
    self.qmui_automaticallyAdjustTouchHighlightedInScrollView = YES;
    
    // UIBarButtonItem 默认都是跟随 tintColor 的，所以这里让图片也是用 alwaysTemplate 模式
    self.adjustsImageTintColorAutomatically = YES;
    
    if (self.type == QMUINavigationButtonTypeImage) {
        // 让 iOS 11 及以后也能走到 alignmentRectInsets，iOS 10 及以前的系统就算不置为 NO 也可以走到 alignmentRectInsets，从而保证 image 类型的按钮的布局、间距与系统的保持一致
        self.translatesAutoresizingMaskIntoConstraints = NO;
    }
    
    // 系统默认对 highlighted 和 disabled 的图片的表现是变身色，但 UIBarButtonItem 是 alpha，为了与 UIBarButtonItem  表现一致，这里禁用了 UIButton 默认的行为，然后通过重写 setImage:forState:，自动将 normal image 处理为对应的 highlighted image 和 disabled image
    self.adjustsImageWhenHighlighted = NO;
    self.adjustsImageWhenDisabled = NO;
    
    switch (self.type) {
        case QMUINavigationButtonTypeNormal:
            break;
        case QMUINavigationButtonTypeImage:
            // 拓展宽度，以保证用 leftBarButtonItems/rightBarButtonItems 时，按钮与按钮之间间距与系统的保持一致。
            // 这个 11 与 alignmentRectInsets 里的 11 是一对：contentEdgeInsets 把按钮撑宽 22，
            // alignmentRectInsets 再把最外侧那一边缩回 11，从而让图片正好落在栏的 margin 上。
            //
            // 液态玻璃下两者都要跳过：此时系统会给每个 bar item 包一层独立的玻璃背景，而该背景是按
            // customView 的 bounds 绘制的，如果继续保留左右各 11 的 padding，背景会被撑成宽胶囊而不是
            // 预期的圆形；按钮间距与边缘距离也已由系统统一处理，不需要再自行拓展宽度。
            if (!IS_LIQUID_GLASS) {
                self.contentEdgeInsets = UIEdgeInsetsMake(0, 11, 0, 11);
            }
            break;
        case QMUINavigationButtonTypeBold: {
            font = NavBarButtonFontBold;
            if (font) {
                self.titleLabel.font = font;
            }
        }
            break;
        case QMUINavigationButtonTypeBack: {
            // 仅用于扩大点击热区，数值不要求精确，比系统的 _UIButtonBarButton 响应区（iOS 18.6 实测 44pt 高）大一些即可。
            // 实际生效处是本文件 UINavigationBar (QMUINavigationButton) 里对 hitTest:withEvent: 的 hook，
            // 且那里有 hitNothing 前置判断（系统已命中真实子 view 时直接返回），所以这里给大一点不会误吞相邻按钮的点击。
            self.qmui_outsideEdge = UIEdgeInsetsMake(-12, -12, -24, -24);
            UIImage *backIndicatorImage = UINavigationBar.qmui_appearanceConfigured.backIndicatorImage;
            if (!backIndicatorImage) {
                // 配置表没有自定义的图片，则按照系统的返回按钮图片样式创建一张，颜色按照 tintColor 来。
                // 注意：默认情况下（adjustsImageTintColorAutomatically = YES）这里的 tintColor 会被下面
                // setImage:forState: 里的 AlwaysTemplate 渲染模式覆盖，只有 alpha 会保留；
                // 但业务可以把 adjustsImageTintColorAutomatically 置为 NO，此时图片会被改回 AlwaysOriginal，
                // 这个 tintColor 就会显现出来，所以不能省掉。
                UIColor *tintColor = QMUICMIActivated ? NavBarTintColor : UIColor.qmui_systemTintColor;
                backIndicatorImage = [UIImage qmui_imageWithShape:QMUIImageShapeNavBack size:kQMUISelfDrawnBackIndicatorImageSize lineWidth:kQMUISelfDrawnBackIndicatorLineWidth tintColor:tintColor];
            }
            [self setImage:backIndicatorImage forState:UIControlStateNormal];
            [self setImage:[backIndicatorImage qmui_imageWithAlpha:NavBarHighlightedAlpha] forState:UIControlStateHighlighted];
            [self setImage:[backIndicatorImage qmui_imageWithAlpha:NavBarDisabledAlpha] forState:UIControlStateDisabled];
            
            self.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
            
            [self updateBackTypeContentInsets];
        }
            break;
            
        default:
            break;
    }
}

/**
 *  计算 QMUINavigationButtonTypeBack 下图片与文字的间距，以及为该间距补回的按钮宽度。
 *
 *  用 titleEdgeInsets 的 left/right 互为相反数，把文字往右推 spacing 而不改变文字自身宽度；
 *  再用 contentEdgeInsets.right 把按钮的 intrinsicContentSize 补回同样的宽度，避免文字被裁剪。
 *  iOS 18.6 实测验证：按钮宽 68 = 图片 24 + 文字 38 + spacing 6。
 *  配置表里设置的 NavBarBarBackButtonTitlePositionAdjustment 是在这个基础上再做的额外调整。
 *
 *  液态玻璃下如果没有可见文字，则不做上述处理，原因见方法内注释。
 */
- (void)updateBackTypeContentInsets {
    if (self.type != QMUINavigationButtonTypeBack) return;
    
    // 配置表 NeedsBackBarButtonItemTitle 为 NO 时，QMUI 会用一个空格作为返回按钮的占位文字（见
    // qmui_backItemWithTarget:action:），业务也可能自行传入空白文字，此时按钮并没有可见内容的文字，
    // 但 titleEdgeInsets + contentEdgeInsets 仍会为「文字 + 图文间距」预留宽度，而按钮内容是左对齐的，
    // 于是按钮的 bounds 会比可见内容（图片）宽出一截。
    //
    // 液态玻璃下系统会按 bounds 给每个 bar item 画一层玻璃背景，这截多余宽度就会被可视化，表现为箭头
    // 在玻璃背景里明显偏左。iPhone 18 Pro / iOS 27.2 实测：按钮宽 35.33 = 图片 24 + 空格文字 5 +
    // contentEdgeInsets.right 6，图片中心 12.0 而 bounds 中心 17.67，箭头偏左 5.67。
    //
    // 所以此时把占位文字一并清掉（只跳过 insets 不够，空格自身还占 5pt 宽），让按钮宽度等于图片宽度。
    // 非液态玻璃下不改动：那时按钮没有背景，且箭头由 kSystemBackButtonExtraLeadingIndent 定位，
    // 多余宽度不可见，保持原行为以免影响既有业务的布局。
    BOOL hasVisibleTitle = [self titleForState:UIControlStateNormal].qmui_trim.length > 0;
    if (IS_LIQUID_GLASS && !hasVisibleTitle) {
        if ([self titleForState:UIControlStateNormal].length) {
            // 直接调 super，避免与重写的 setTitle:forState: 互相递归
            [super setTitle:nil forState:UIControlStateNormal];
        }
        self.titleEdgeInsets = UIEdgeInsetsZero;
        self.contentEdgeInsets = UIEdgeInsetsZero;
        return;
    }
    
    UIOffset systemSpacing = UIOffsetMake(kSystemBackButtonImageTitleSpacing, 0);
    UIOffset configurationOffset = NavBarBarBackButtonTitlePositionAdjustment;
    self.titleEdgeInsets = UIEdgeInsetsMake(systemSpacing.vertical + configurationOffset.vertical, systemSpacing.horizontal + configurationOffset.horizontal, -systemSpacing.vertical - configurationOffset.vertical, -systemSpacing.horizontal - configurationOffset.horizontal);
    self.contentEdgeInsets = UIEdgeInsetsMake(0,
                                              0,
                                              0,
                                              self.titleEdgeInsets.left);
}

- (void)setTitle:(NSString *)title forState:(UIControlState)state {
    [super setTitle:title forState:state];
    
    // Back 类型的图文间距取决于是否有可见文字，所以文字变化后要重新计算一次。
    // 这里只处理 normal 状态，其他 state 的文字不影响按钮尺寸。
    if (state == UIControlStateNormal) {
        [self updateBackTypeContentInsets];
    }
}

- (void)layoutSubviews {
    [super layoutSubviews];
    
    // 系统返回按钮的箭头是以容器底部为基准锚定的，而 UIButton 只能把内容整体垂直居中，所以这里在
    // 布局完成后把箭头单独挪到系统的位置上，详见 kSystemBackButtonContainerMargin 的注释。
    //
    // 放在 super 之后是必须的：一方面要等 super 按 contentVerticalAlignment 算出 imageView 的 frame
    // 才能知道当前位置，另一方面 super 每次布局都会重算该 frame，所以这里的偏移不会在多次布局中累积。
    //
    // 只挪图片、不挪文字：系统的箭头与文字是各自独立锚定的（箭头锚定容器底部，文字锚定 baseline），
    // iOS 18.6 实测系统返回按钮在有文字和无文字时箭头位置完全一致（均为 (8, 12.6667, 12, 20)），
    // 可见箭头的垂直位置与文字无关；而 QMUI 文字的 baseline 本就已落在系统的锚定线附近，无需调整。
    CGFloat offset = [self backTypeBackIndicatorVerticalOffset];
    if (offset != 0) {
        self.imageView.frame = CGRectOffset(self.imageView.frame, 0, offset);
    }
}

/**
 *  计算 QMUINavigationButtonTypeBack 的箭头需要在垂直方向移动多少，才能与系统返回按钮的箭头对齐。
 *  返回 0 表示无需修正，也即遇到了不适用该对齐规则的场景。
 *
 *  @warning 这套「底边锚定」只适用于图片高度不超过「容器顶 → 系统锚定线」的可用高度
 *  （非 compact / @3x / 44 高栏下约为 32.6667）。iPhone 16 Pro / iOS 18.6 竖屏实测：
 *  图高 21/23/30 时系统 imageView 底边恒为 32.6667，与本修正逐点一致；图高 44/60 时系统改为把
 *  imageView 顶边钉在 0、高度夹到 32.6667 并 AspectFit 缩放。业务若直接给一张 44pt 高的返回图，
 *  继续锚底会算出 -11.3333 的偏移，把图片顶边推进状态栏。
 *
 *  因此这里在算出偏移后再约束「修正后的顶边」不低于容器顶：21/23/30pt 的图不受影响，
 *  33~43pt 的图贴顶显示，44pt 的图居中时顶边已是 0、偏移归零（即 y=0）；图片本身比容器还高时
 *  任何偏移都放不下，直接返回 0 保持居中。
 */
- (CGFloat)backTypeBackIndicatorVerticalOffset {
    if (self.type != QMUINavigationButtonTypeBack) return 0;
    
    // 液态玻璃下系统会给每个 bar item 包一层玻璃背景，返回按钮的位置由系统按该背景重新处理，
    // 这套对齐规则不再适用，理由与 alignmentRectInsets 里跳过的一致。
    if (IS_LIQUID_GLASS) return 0;
    
    UIImageView *imageView = self.imageView;
    UIImage *image = imageView.image;
    if (!image || imageView.hidden || CGRectIsEmpty(imageView.frame)) return 0;
    
    // 找到按钮所在的 _UINavigationBarContentView，也即系统用来算 layoutMarginsGuide 的那一层容器。
    // 它的特征是 superview 为 UINavigationBar，这里用遍历而不是 UINavigationBar.qmui_contentView，
    // 以确保取到的就是本按钮实际所处的容器。
    UIView *container = self;
    while (container.superview && ![container.superview isKindOfClass:UINavigationBar.class]) {
        container = container.superview;
    }
    if (![container.superview isKindOfClass:UINavigationBar.class]) return 0;// 不在导航栏里，不处理
    
    CGFloat containerHeight = CGRectGetHeight(container.bounds);
    if (containerHeight <= 0) return 0;
    
    // -[_UINavigationBarContentView compactMetrics]，正是系统传给下面两个取值逻辑的 compact 参数。
    // 直接问容器而不是自己用 trait 推断，才能保证和系统取到同一个值。
    BOOL compact = NO;
    SEL compactMetricsSelector = NSSelectorFromString([NSString qmui_stringByConcat:@"compact", @"Metrics", nil]);
    if ([container respondsToSelector:compactMetricsSelector]) {
        [container qmui_performSelector:compactMetricsSelector withPrimitiveReturnValue:&compact];
    } else {
        // 兜底：用 verticalSizeClass 近似。注意这只是取不到 compactMetrics 时的退路，两者并不等价：
        // iPhone 16 Pro / iOS 18.6 横屏实测 verticalSizeClass 已是 Compact，但 compactMetrics 仍为 NO
        // （导航栏高度仍是 44、layoutMargins 仍是 16），此时若按 compact 取值反而会算错。
        compact = self.traitCollection.verticalSizeClass == UIUserInterfaceSizeClassCompact;
    }
    
    CGFloat bottomOffset = 0;
    if (image.hasBaseline) {
        // 图片自带 baseline 时系统改为对齐 baseline，等价于把底边放在 guide 下方 baselineOffsetFromBottom 处
        bottomOffset = image.baselineOffsetFromBottom;
    } else {
        CGFloat scale = self.traitCollection.displayScale;
        CGFloat baselineInset = kSystemBackButtonBaselineInsetFallback;
        if (compact) {
            baselineInset = kSystemBackButtonBaselineInsetCompact;
        } else if (scale > 0) {
            baselineInset = kSystemBackButtonBaselineInsetBase - 1.0 / scale;
        }
        bottomOffset = image.alignmentRectInsets.bottom + baselineInset;
    }
    
    CGFloat margin = compact ? kSystemBackButtonContainerMarginCompact : kSystemBackButtonContainerMargin;
    CGFloat targetBottomInContainer = containerHeight - margin + bottomOffset;
    CGFloat currentBottomInContainer = [self convertPoint:CGPointMake(0, CGRectGetMaxY(imageView.frame)) toView:container].y;
    CGFloat offset = targetBottomInContainer - currentBottomInContainer;
    
    // 图片比容器还高时，无论怎么挪都会有部分内容落在栏外，保持 UIButton 的居中结果即可。
    CGFloat imageHeight = CGRectGetHeight(imageView.frame);
    if (imageHeight >= containerHeight) return 0;
    
    // 系统对大图也不再锚底（理由见方法头注释）。这里只把「修正后的顶边」夹回容器顶：
    // 21/23/30pt 的图修正后顶边仍为正，保持原有的精确对齐；44pt 的图居中时顶边已是 0，
    // 于是 offset 归零，图片完整留在导航栏内。
    CGFloat currentTopInContainer = [self convertPoint:CGPointMake(0, CGRectGetMinY(imageView.frame)) toView:container].y;
    if (currentTopInContainer + offset < 0) {
        offset = -currentTopInContainer;
    }
    
    return offset;
}

- (void)setImage:(UIImage *)image forState:(UIControlState)state {
    if (image && self.adjustsImageTintColorAutomatically) {
        image = [image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    }
    
    if (image && [self imageForState:state] != image) {
        if (state == UIControlStateNormal) {
            // 将 normal image 处理成对应的 highlighted image 和 disabled image
            self.defaultHighlightedImage = [[image qmui_imageWithAlpha:NavBarHighlightedAlpha] imageWithRenderingMode:image.renderingMode];
            [self setImage:self.defaultHighlightedImage forState:UIControlStateHighlighted];
            
            self.defaultDisabledImage = [[image qmui_imageWithAlpha:NavBarDisabledAlpha] imageWithRenderingMode:image.renderingMode];
            [self setImage:self.defaultDisabledImage forState:UIControlStateDisabled];
        } else {
            // 如果业务主动设置了非 normal 状态的 image，则把之前 QMUI 自动加上的两个 image 去掉，相当于认为业务希望完全控制这个按钮在所有 state 下的图片
            if (image != self.defaultHighlightedImage && image != self.defaultDisabledImage) {
                if ([self imageForState:UIControlStateHighlighted] == self.defaultHighlightedImage && state != UIControlStateHighlighted) {
                    [self setImage:nil forState:UIControlStateHighlighted];
                }
                if ([self imageForState:UIControlStateDisabled] == self.defaultDisabledImage && state != UIControlStateDisabled) {
                    [self setImage:nil forState:UIControlStateDisabled];
                }
            }
        }
    }
    
    [super setImage:image forState:state];
}

- (void)setAdjustsImageTintColorAutomatically:(BOOL)adjustsImageTintColorAutomatically {
    BOOL valueDifference = _adjustsImageTintColorAutomatically != adjustsImageTintColorAutomatically;
    _adjustsImageTintColorAutomatically = adjustsImageTintColorAutomatically;
    
    if (valueDifference) {
        [self updateImageRenderingModeIfNeeded];
    }
}

- (void)updateImageRenderingModeIfNeeded {
    if (self.currentImage) {
        NSArray<NSNumber *> *states = @[@(UIControlStateNormal), @(UIControlStateHighlighted), @(UIControlStateSelected), @(UIControlStateSelected|UIControlStateHighlighted), @(UIControlStateDisabled)];
        
        for (NSNumber *number in states) {
            UIImage *image = [self imageForState:number.unsignedIntegerValue];
            if (!image) {
                return;
            }
            
            if (self.adjustsImageTintColorAutomatically) {
                // 这里的 setImage: 操作不需要使用 renderingMode 对 image 重新处理，而是放到重写的 setImage:forState 里去做就行了
                [self setImage:image forState:[number unsignedIntegerValue]];
            } else {
                // 如果不需要用 template 的模式渲染，并且之前是使用 template 的，则把 renderingMode 改回 original
                [self setImage:[image imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal] forState:[number unsignedIntegerValue]];
            }
        }
    }
}

// 自定义nav按钮，需要根据这个来修改title的三态颜色。
- (void)tintColorDidChange {
    [super tintColorDidChange];
    [self setTitleColor:self.tintColor forState:UIControlStateNormal];
    [self setTitleColor:[self.tintColor colorWithAlphaComponent:NavBarHighlightedAlpha] forState:UIControlStateHighlighted];
    [self setTitleColor:[self.tintColor colorWithAlphaComponent:NavBarDisabledAlpha] forState:UIControlStateDisabled];
}

/**
 *  对按钮内容添加偏移，让 UIBarButtonItem 适配最新设备的系统行为，统一位置。
 *
 *  @warning 只有 QMUINavigationButtonTypeImage 才会走进来。alignmentRectInsets 要生效的前提是该 view
 *  参与 Auto Layout 布局，也即 translatesAutoresizingMaskIntoConstraints 必须为 NO，而本类只对 image
 *  类型做了这个设置（见 renderButtonStyle）。其他类型的按钮 translatesAutoresizingMaskIntoConstraints
 *  保持默认的 YES，系统会根据 frame 自动生成约束，alignmentRectInsets 在这个过程中会被抵消掉，不产生任何效果。
 *
 *  iOS 18.6 / iPhone 16 Pro 实测反证（QMUINavigationButtonTypeBack，44pt 高的 navigationBar）：
 *  此前这里为 back 类型返回过 insets.top = PixelOne(0.333)，若生效则按钮 frame.y 应为 9.833，
 *  但实测 frame 为 (8, 10, 68, 24)，10 + 24 + 10 = 44 为精确居中，说明该值完全没有被使用。
 *  因此已删除 back 与 normal/bold 分支的处理，避免误以为这里做过亚像素级的精调。
 *
 *  另外在液态玻璃下整个方法都不再需要，原因见方法内注释。
 */
- (UIEdgeInsets)alignmentRectInsets {
    
    UIEdgeInsets insets = [super alignmentRectInsets];
    
    // 液态玻璃下，每个 bar item 都被系统包在独立的圆形/胶囊玻璃背景里，按钮内容只要在该背景内自然居中
    // 即可，按钮之间的间距以及与栏边缘的距离都由系统统一处理，不再需要这里的偏移来对齐系统的表现。
    // 与之配对的 renderButtonStyle 里 image 类型的 contentEdgeInsets 也做了同样的跳过，两处必须一致，
    // 否则按钮会被撑宽 22 却没有相应地缩回 alignment rect，导致最外侧按钮的图片向内偏移 11。
    //
    // 注意判断条件要用 IS_LIQUID_GLASS 而不是系统版本或设备形态：是否启用液态玻璃取决于外观设计而非硬件，
    // iOS 26.x 可通过 Info.plist 的 UIDesignRequiresCompatibility 整体回退旧设计，业务也可以通过
    // QMUIHelper.qmui_liquidGlassEnabledProvider 自行注入判定，这些都不是按设备形态能推断出来的。
    if (IS_LIQUID_GLASS) {
        return insets;
    }
    
    if (self.type == QMUINavigationButtonTypeImage) {
        // 图片类型的按钮，分别对最左、最右那个按钮调整 inset（这里与 UINavigationItem(QMUINavigationButton) 里的 position 赋值配合使用）
        if (self.buttonPosition == QMUINavigationButtonPositionLeft) {
            insets.left = 11;
        } else if (self.buttonPosition == QMUINavigationButtonPositionRight) {
            insets.right = 11;
        }
        
        insets.top = 1;
    }
    
    return insets;
}

@end

@implementation UIBarButtonItem (QMUINavigationButton)

+ (instancetype)qmui_itemWithButton:(QMUINavigationButton *)button target:(nullable id)target action:(nullable SEL)action {
    if (!button) return nil;
    [button addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    UIBarButtonItem *item = [[self alloc] initWithCustomView:button];
    
    // customView 经 SwiftUI 工具栏托管后拿不到 UINavigationBar.tintColor，会回退成系统的 tintColor 蓝色，这里显式指定为动态色（Light 黑 / Dark 白），图标保持 template 渲染并随之变色。
    if (@available(iOS 26.0, *)) {
        if (IS_LIQUID_GLASS && !item.hidesSharedBackground) {
            item.customView.tintColor = UIColor.labelColor;
        }
    }
    
    /**
     *  让 item 在存在竖栏（iOS 27.1 起，例如 iPhone Duo 展开后横屏）时优先显示在竖栏里。
     *
     *  背景：系统自己的按钮会自动在顶部栏与竖栏之间切换，但用 customView 构造的 UIBarButtonItem
     *  在 UIBarButtonItemAxisBehaviorAutomatic 下只会留在顶部导航栏，需要显式声明 VerticalPreferred
     *  才会跟随系统按钮进入竖栏。
     *
     *  iPhone Duo / iOS 27.2 展开横屏（window 951x669）实测：
     *  QMUI 返回按钮的 customView 在 axisBehavior 为 Automatic 时挂在顶部栏的 NavigationBarPlatterContent 上，
     *  改为 VerticalPreferred 后挂到了竖栏的 _UIFloatingBarContainerView 上（左右两侧的 item 都验证过）。
     *
     *  @warning 必须在 item 被装进 navigationItem 之前设置。实测对已经显示出来的 item 单独修改 axisBehavior
     *           不会触发重新布局（即使再调用 setNeedsUpdateOfVerticalBarConfiguration 也不会），只有 item
     *           列表本身发生变化时才会重新决定落位。
     *
     *  @warning 只对返回按钮、纯图片按钮启用。竖栏里每个 item 的槽位是 48x48，带文字的按钮宽度会超出槽位，
     *           所以 qmui_itemWithTitle:、qmui_itemWithBoldTitle:、qmui_itemWithButton: 不主动开启，
     *           业务如有需要可自行设置 axisBehavior。
     */
    if (button.currentImage && !button.currentAttributedTitle.string.qmui_trim.length) {
#ifdef IOS27_1_SDK_ALLOWED
    if (@available(iOS 27.1, *)) {
        item.axisBehavior = UIBarButtonItemAxisBehaviorVerticalPreferred;
    }
#endif
    }
    return item;
}

+ (instancetype)qmui_itemWithImage:(UIImage *)image target:(nullable id)target action:(nullable SEL)action {
    if (!image) return nil;
    
    /**
     *  当 image 的 renderingMode 为 Automatic 时，强制改为 AlwaysTemplate。
     *
     *  背景：纯图片的 UIBarButtonItem 直接显示在 bar 上时，系统总是按 template 渲染（iOS 18 跟随
     *  tintColor，iOS 26+ 还会再叠一层单色化），所以 Automatic 的彩色图在 bar 上本来就是单色的。
     *  但 bar 空间不足时，系统会把 item 收进「…」溢出菜单——这是 iOS 27 所有栏的通用行为，不是
     *  iPhone Duo 独有的，普通 iPhone 的顶部导航栏、UIToolbar 都一样，只是 Duo 的竖栏可容纳的项更少、
     *  更容易触发。溢出菜单走的是 -[UIBarButtonItem _effectiveMenuRepresentation]，
     *  它只是把 item.image 原样交给 UIAction，不做任何 template 转换，于是同一张图在 bar 上是单色、
     *  在菜单里却是原始彩色，且深色模式下不会跟着变白，与菜单里其他系统项格格不入。
     *
     *  统一成 AlwaysTemplate 后两边都按 template 渲染，菜单里的图标会跟随 label 色（浅色黑 / 深色白）。
     *
     *  iOS 27.2 实测（品红实心圆，iPhone 18 Pro 顶部栏 / iPhone Duo 展开态顶部栏，UIToolbar 同理）：
     *      renderingMode   bar 上      溢出菜单里
     *      Automatic       #0E0E0E     品红 ← 不一致
     *      AlwaysOriginal  品红        品红
     *      AlwaysTemplate  #0E0E0E     黑（深色模式为白）
     *  iOS 18.6（iPhone 16 Pro）bar 上 Automatic 与 AlwaysTemplate 均为 #007AFF，且没有溢出菜单，
     *  所以这个修改在旧系统上无任何视觉变化。
     *
     *  @note 只处理 Automatic。业务显式传 AlwaysOriginal 表示就是要保留原图颜色（bar 上也会是彩色），
     *        这种意图不能被覆盖。SF Symbol 本身就是单色的，不受影响。
     */
    if (image.renderingMode == UIImageRenderingModeAutomatic) {
        image = [image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    }
    return [[self alloc] initWithImage:image style:UIBarButtonItemStylePlain target:target action:action];
}

+ (instancetype)qmui_itemWithTitle:(NSString *)title target:(nullable id)target action:(nullable SEL)action {
    if (!title) return nil;
    return [[self alloc] initWithTitle:title style:UIBarButtonItemStylePlain target:target action:action];
}

+ (instancetype)qmui_itemWithBoldTitle:(NSString *)title target:(nullable id)target action:(nullable SEL)action {
    if (!title) return nil;
    return [[self alloc] initWithTitle:title style:UIBarButtonItemStyleDone target:target action:action];
}

+ (instancetype)qmui_backItemWithTitle:(nullable NSString *)title target:(nullable id)target action:(nullable SEL)action {
    QMUINavigationButton *button = [[QMUINavigationButton alloc] initWithType:QMUINavigationButtonTypeBack title:title];
    return [self qmui_itemWithButton:button target:target action:action];
}

+ (instancetype)qmui_backItemWithTarget:(nullable id)target action:(nullable SEL)action {
    NSString *backTitle = nil;
    if (NeedsBackBarButtonItemTitle) {
        backTitle = @"返回"; // 默认文字用返回
        if ([target isKindOfClass:[UIViewController class]]) {
            UIViewController *viewController = (UIViewController *)target;
            UIViewController *previousViewController = viewController.qmui_previousViewController;
            
            // 下面取文字的优先级与系统的 -[UINavigationItem _backButtonTitleAllowingGenericTitles:allowingDefaultTitles:] 保持一致。
            // 注意 backBarButtonItem、backButtonTitle、backButtonDisplayMode 这几个属性系统都是从「前一个界面」的 navigationItem 上读的，
            // 而不是从当前这个即将显示返回按钮的界面上读。
            UINavigationItem *previousNavigationItem = previousViewController.navigationItem;
            UINavigationItemBackButtonDisplayMode displayMode = previousNavigationItem.backButtonDisplayMode;
            
            if (previousNavigationItem.backBarButtonItem) {
                // 如果前一个界面有主动设置返回按钮的 item，则取这个文字。
                // 系统也是以 backBarButtonItem 优先级最高（见 UINavigationItem.h 对 backButtonTitle 的说明：
                // "backBarButtonItem takes precedence if both are specified"），并且它不受 backButtonDisplayMode 影响，所以放在最前面判断。
                backTitle = previousNavigationItem.backBarButtonItem.title;
            } else if (displayMode == UINavigationItemBackButtonDisplayModeMinimal) {
                // Minimal 表示只显示返回图标、不显示文字，用空格占位，与配置表 NeedsBackBarButtonItemTitle 为 NO 时的处理保持一致
                backTitle = @" ";
            } else if (displayMode == UINavigationItemBackButtonDisplayModeDefault) {
                if (previousNavigationItem.backButtonTitle) {
                    // 看前一个界面是否通过系统的 backButtonTitle 指定了返回按钮的文字。
                    // 这一级不能漏，否则业务用 backButtonTitle 设置的文字会被忽略，错误地回退到下面的 vc.title。
                    backTitle = previousNavigationItem.backButtonTitle;
                } else if ([viewController respondsToSelector:@selector(qmui_backBarButtonItemTitleWithPreviousViewController:)]) {
                    // 否则看是否有通过 QMUI 提供的接口来设置返回按钮的文字，有就用它的值
                    backTitle = [((UIViewController<QMUINavigationControllerAppearanceDelegate> *)viewController) qmui_backBarButtonItemTitleWithPreviousViewController:previousViewController];
                } else if (previousViewController.title) {
                    // 否则取上一个界面的标题
                    backTitle = previousViewController.title;
                }
            }
            // 剩下 Generic 的情况，系统的行为是忽略 title 和 backButtonTitle，只用通用文字，
            // 也即保持上面 backTitle 的默认值不变，所以这里不需要额外处理。
        }
    } else {
        backTitle = @" ";
    }
    
    // 内部转发到同样已废弃的方法，这里不需要再告警一次
    BeginIgnoreDeprecatedWarning
    return [self qmui_backItemWithTitle:backTitle target:target action:action];
    EndIgnoreDeprecatedWarning
}

+ (instancetype)qmui_closeItemWithTarget:(nullable id)target action:(nullable SEL)action {
    UIBarButtonItem *closeItem = [self qmui_itemWithImage:NavBarCloseButtonImage target:target action:action];
    return closeItem;
}

+ (instancetype)qmui_fixedSpaceItemWithWidth:(CGFloat)width {
    UIBarButtonItem *item = [[self alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFixedSpace target:nil action:NULL];
    item.width = width;
    return item;
}

+ (instancetype)qmui_flexibleSpaceItem {
    return [[self alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:NULL];
}

@end

@interface UIBarButtonItem (QMUINavigationButton_Private)

/// 判断当前的 UIBarButtonItem 是否是 QMUINavigationButton
@property(nonatomic, assign, readonly) BOOL qmui_isCustomizedBarButtonItem;

/// 判断当前的 UIBarButtonItem 是否是用 QMUINavigationButton 自定义返回按钮生成的
@property(nonatomic, assign, readonly) BOOL qmui_isCustomizedBackBarButtonItem;

/// 获取内部的 QMUINavigationButton（如果有的话）
@property(nonatomic, strong, readonly) QMUINavigationButton *qmui_navigationButton;
@end

@interface UIViewController (QMUINavigationButton)

@end

@interface UINavigationBar (QMUINavigationButton)

/// 判断当前的 UINavigationBar 的返回按钮是不是自定义的
@property(nonatomic, readonly) BOOL qmui_customizingBackBarButtonItem;
@end

@implementation UIBarButtonItem (QMUINavigationButton_Private)

- (BOOL)qmui_isCustomizedBarButtonItem {
    if (!self.customView) {
        return NO;
    }
    return [self.customView isKindOfClass:[QMUINavigationButton class]];
}

- (BOOL)qmui_isCustomizedBackBarButtonItem {
    return self.qmui_isCustomizedBarButtonItem && ((QMUINavigationButton *)self.customView).type == QMUINavigationButtonTypeBack;
}

- (QMUINavigationButton *)qmui_navigationButton {
    if ([self.customView isKindOfClass:[QMUINavigationButton class]]) {
        return (QMUINavigationButton *)self.customView;
    }
    return nil;
}

@end

@implementation UINavigationItem (QMUINavigationButton)

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        SEL selectors[] = {
            @selector(setLeftBarButtonItem:animated:),
            @selector(setLeftBarButtonItems:animated:),
            @selector(setRightBarButtonItem:animated:),
            @selector(setRightBarButtonItems:animated:),
        };
        for (NSUInteger index = 0; index < sizeof(selectors) / sizeof(SEL); index++) {
            SEL originalSelector = selectors[index];
            SEL swizzledSelector = NSSelectorFromString([@"qmui_" stringByAppendingString:NSStringFromSelector(originalSelector)]);
            ExchangeImplementations([UINavigationItem class], originalSelector, swizzledSelector);
        }
    });
}

- (void)qmui_setLeftBarButtonItem:(UIBarButtonItem *)item animated:(BOOL)animated {
    [self qmui_setLeftBarButtonItem:item animated:animated];
    
    // 自动给 position 赋值
    item.qmui_navigationButton.buttonPosition = QMUINavigationButtonPositionLeft;
}

- (void)qmui_setLeftBarButtonItems:(NSArray<UIBarButtonItem *> *)items animated:(BOOL)animated {
    [self qmui_setLeftBarButtonItems:items animated:animated];
    
    // 自动给 position 赋值
    for (NSInteger i = 0; i < items.count; i++) {
        if (i == 0) {
            items[i].qmui_navigationButton.buttonPosition = QMUINavigationButtonPositionLeft;
        } else {
            items[i].qmui_navigationButton.buttonPosition = QMUINavigationButtonPositionNone;
        }
    }
}

- (void)qmui_setRightBarButtonItem:(UIBarButtonItem *)item animated:(BOOL)animated {
    [self qmui_setRightBarButtonItem:item animated:animated];
    
    // 自动给 position 赋值
    item.qmui_navigationButton.buttonPosition = QMUINavigationButtonPositionRight;
}

- (void)qmui_setRightBarButtonItems:(NSArray<UIBarButtonItem *> *)items animated:(BOOL)animated {
    [self qmui_setRightBarButtonItems:items animated:animated];
    
    // 自动给 position 赋值
    for (NSInteger i = 0; i < items.count; i++) {
        if (i == 0) {
            items[i].qmui_navigationButton.buttonPosition = QMUINavigationButtonPositionRight;
        } else {
            items[i].qmui_navigationButton.buttonPosition = QMUINavigationButtonPositionNone;
        }
    }
}

@end

@implementation UIViewController (QMUINavigationButton)

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        
        // 当使用自定义返回按钮时，无法使用 VoiceOver 或者 iOS 13.4 新增的 Full Keyboard Access 返回
        OverrideImplementation([UIViewController class], @selector(accessibilityPerformEscape), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^BOOL(UIViewController *selfObject) {
                
                if (selfObject.navigationItem.leftBarButtonItem.qmui_isCustomizedBackBarButtonItem
                    && ((QMUINavigationButton *)selfObject.navigationItem.leftBarButtonItem.customView).enabled
                    && selfObject.navigationController.qmui_rootViewController != selfObject
                    && selfObject.navigationController.interactivePopGestureRecognizer.enabled
                    && selfObject.navigationController.view.window.userInteractionEnabled) {// 代替已废弃的 UIApplication.ignoringInteractionEvents
                    [selfObject.navigationController popViewControllerAnimated:YES];
                    return YES;
                }
                
                // call super
                BOOL (*originSelectorIMP)(id, SEL);
                originSelectorIMP = (BOOL (*)(id, SEL))originalIMPProvider();
                BOOL result = originSelectorIMP(selfObject, originCMD);
                return result;
            };
        });
    });
}

@end

@implementation UINavigationBar (QMUINavigationButton)

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        
        // 强制修改 contentView 的 directionalLayoutMargins.leading，在使用自定义返回按钮时减小
        // kSystemBackButtonExtraLeadingIndent，使自定义返回按钮的图片左边缘与系统返回按钮对齐。
        // Xcode11 beta2 修改私有 view 的 directionalLayoutMargins 会 crash，换个方式
        // -[_UINavigationBarContentView directionalLayoutMargins]
        NSString *barContentViewString = [NSString qmui_stringByConcat:@"_", @"UINavigationBar", @"ContentView", nil];
        
        OverrideImplementation(NSClassFromString(barContentViewString), @selector(directionalLayoutMargins), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^NSDirectionalEdgeInsets(UIView *selfObject) {
                
                // call super
                NSDirectionalEdgeInsets (*originSelectorIMP)(id, SEL);
                originSelectorIMP = (NSDirectionalEdgeInsets (*)(id, SEL))originalIMPProvider();
                NSDirectionalEdgeInsets originResult = originSelectorIMP(selfObject, originCMD);
                
                // get navbar
                UINavigationBar *navBar = nil;
                if ([NSStringFromClass([selfObject class]) isEqualToString:barContentViewString] &&
                    [selfObject.superview isKindOfClass:[UINavigationBar class]]) {
                    navBar = (UINavigationBar *)selfObject.superview;
                }
                
                // change insets
                if (navBar) {
                    NSDirectionalEdgeInsets value = originResult;
                    value.leading -= (navBar.qmui_customizingBackBarButtonItem ? kSystemBackButtonExtraLeadingIndent : 0);
                    return value;
                }
                
                return originResult;
            };
        });
        
        // 系统的 UIBarButtonItem 响应区域比较大，如果用 customView 则响应区域只有 customView.frame 的大小，这里专门扩大它
        // 对没用 customView 的不处理
        OverrideImplementation([UINavigationBar class], @selector(hitTest:withEvent:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^UIView *(UINavigationBar *selfObject, CGPoint firstArgv, UIEvent *secondArgv) {
                
                // call super
                UIView * (*originSelectorIMP)(id, SEL, CGPoint, UIEvent *);
                originSelectorIMP = (UIView * (*)(id, SEL, CGPoint, UIEvent *))originalIMPProvider();
                UIView * result = originSelectorIMP(selfObject, originCMD, firstArgv, secondArgv);
                
                // result 有值意味着该事件本应属于 bar 的，这时候才干预。
                // 属于 bar 但又分配给容器而不是精准的某个内容 view，此时才考虑扩大点击范围的识别。
                BOOL hitNothing = result == selfObject.qmui_contentView || [NSStringFromClass(result.class) containsString:@"StackView"];
                if (!hitNothing) return result;
                
                NSMutableArray<UIView *> *customViews = [[NSMutableArray alloc] init];
                if (selfObject.topItem.titleView) {
                    [customViews addObject:selfObject.topItem.titleView];
                }
                [customViews addObjectsFromArray:[selfObject.topItem.leftBarButtonItems qmui_compactMapWithBlock:^id _Nullable(UIBarButtonItem * _Nonnull item) {
                    return item.customView ?: nil;
                }]];
                [customViews addObjectsFromArray:[selfObject.topItem.rightBarButtonItems qmui_compactMapWithBlock:^id _Nullable(UIBarButtonItem * _Nonnull item) {
                    return item.customView ?: nil;
                }]];
                UIView *hitTestingView = [customViews qmui_firstMatchWithBlock:^BOOL(UIView * _Nonnull item) {
                    if (!CGRectIsEmpty(item.frame) && !item.hidden && item.alpha > 0.01 && item.window) {
                        if ([item isKindOfClass:UIControl.class] && !((UIControl *)item).enabled) {
                            return NO;
                        }
                        CGRect rect = [selfObject convertRect:item.bounds fromView:item];
                        rect = CGRectInsetEdges(rect, item.qmui_outsideEdge);
                        if (CGRectContainsPoint(rect, firstArgv)) {
                            return YES;
                        }
                    }
                    return NO;
                }];
                if (hitTestingView) {
                    return hitTestingView;
                }
                return result;
            };
        });
    });
}

- (BOOL)qmui_customizingBackBarButtonItem {
    if (self.topItem.leftBarButtonItem) {
        return self.topItem.leftBarButtonItem.qmui_isCustomizedBackBarButtonItem;
    }
    return NO;
}

@end
