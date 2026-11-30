/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  QMUIConfiguration.m
//  qmui
//
//  Created by QMUI Team on 15/3/29.
//

#import "QMUIConfiguration.h"
#import "QMUICore.h"
#import "UIImage+QMUI.h"
#import "NSString+QMUI.h"
#import "UIViewController+QMUI.h"
#import "QMUIKit.h"// 为了引入其中定义的 QMUI_VERSION

@interface UINavigationItem (QMUIConfiguration_Private)

/// 实现在 UINavigationItem+QMUI.m，只给配置表的 shouldFixNavigationBarCollapsingToZeroHeightBug 使用，不对业务暴露
+ (void)qmui_fixCollapsingToZeroHeightBugIfNeeded;
@end

@interface UINavigationBar (QMUIConfiguration_Private)

/// 实现在 UINavigationBar+QMUI.m，只给配置表的 navBarButtonSpacing 使用，不对业务暴露
+ (void)qmui_applyBarButtonSpacingIfNeeded;

/// 实现在 UINavigationBar+QMUI.m，只给配置表的 navBarButtonSpacing 使用，不对业务暴露
- (void)qmui_updateBarButtonSpacing;
@end

@interface UINavigationController (QMUIConfiguration_Private)

/// 实现在 UINavigationController+QMUI.m，只给配置表的 shouldFixNavigationBarCoveringViewBug 使用，不对业务暴露
+ (void)qmui_fixNavigationBarCoveringViewBugIfNeeded;
@end

@interface UINavigationBar (QMUIConfiguration_Private)

/// 实现在 UINavigationBar+QMUI.m，只给配置表的 shouldFixNavigationBarTitleViewDetachedBug 使用，不对业务暴露
+ (void)qmui_fixTitleViewDetachedBugIfNeeded;
@end

@interface UIScrollView (QMUIConfiguration_Private)

#ifdef IOS26_SDK_ALLOWED
/// 实现在 UIScrollView+QMUI.m，只给配置表的 shouldHideScrollEdgeEffect 使用，不对业务暴露
+ (void)qmui_hideScrollEdgeEffectIfNeeded API_AVAILABLE(ios(26.0));
#endif
@end

/**
 *  把业务自定义的返回箭头补白后喂给系统 UINavigationBar.backIndicatorImage 时所用的「对齐画布」尺寸，
 *  由 sizeNavBarBackIndicatorImageAutomatically 控制是否启用，补白实现见 setNavBarBackIndicatorImage:。
 *
 *  这个值最初是在 iOS 8 - 11 上实测得到的系统返回箭头图片尺寸（当年系统用的是普通 bitmap 资源，
 *  箭头基本填满画布，因此「画布尺寸一致」与「视觉位置对齐」是同一件事）。
 *  Originally measured on iOS 8 - 11.
 *
 *  iOS 13 之后系统改用 SF Symbol（chevron.backward），两个目标就分离了，但这个值仍然接近最优，故沿用：
 *
 *  iOS 18.6 / iPhone 16 Pro 实测，系统会把该 imageView 底部对齐到一个固定框（bottom 恒为 89.00），
 *  所以画布高度 H 直接决定箭头的视觉垂直位置，且由于 QMUI 是上下对称补白，箭头必然落在画布几何中心，
 *  即 视觉中心 y = 89 - H / 2。而系统 chevron.backward 的箭头视觉中心实测为 78.17
 *  （注意它的 imageView 画布是 16.33 x 23，几何中心为 77.50，箭头在自己画布里偏下 0.67，
 *   这是 SF Symbol 画布含 baseline/descender 留白所致），反解得最优 H ≈ 21.67：
 *      H = 21 -> 78.50，误差 +0.33（当前取值）
 *      H = 22 -> 78.00，误差 -0.17
 *      H = 23 -> 77.50，误差 -0.67
 *  可见「补白到和系统画布一样的 23」反而更差，因为对称补白无法复现 chevron 自身偏下 0.67 的偏置。
 *  22 虽然略优于 21，但差异不足一个物理像素（@3x 下 PixelOne ≈ 0.333），不值得改动已有业务的箭头位置。
 *
 *  宽度方向：iOS 18.6 下该图是左对齐的（实测各场景 imageView x 恒为 8.00），所以宽度取 13 还是系统的
 *  16.33 都不影响位置；补白时多出来的宽度全部加在右侧即可。
 *
 *  @warning 以上实测仅覆盖 iPhone 16 Pro / iOS 18.6 这一个点，其他机型与系统版本未覆盖；
 *  iOS 26+ 的液态玻璃下该图改为水平+垂直居中，上述推导不适用。
 *
 *  @warning 不要和 QMUINavigationButton.m 里的 kQMUISelfDrawnBackIndicatorImageSize（13 x 23）混淆，
 *  那个是 QMUI 自绘箭头的视觉尺寸，走的是按钮内垂直居中的路径，画布高度不参与对齐计算。
 */
const CGSize kUINavigationBarBackIndicatorImageSize = {13, 21};

@interface QMUIConfiguration ()

@property(nonatomic, strong) UINavigationBarAppearance *navigationBarAppearance;
@property(nonatomic, strong) UIToolbarAppearance *toolBarAppearance;
@property(nonatomic, strong) UITabBarAppearance *tabBarAppearance;
@end

@implementation UIViewController (QMUIConfiguration)

- (NSArray <UIViewController *>*)qmui_existingViewControllersOfClasses:(NSArray<Class<UIAppearanceContainer>> *)classes {
    NSMutableSet *viewControllers = [NSMutableSet set];
    if (self.presentedViewController) {
        [viewControllers addObjectsFromArray:[self.presentedViewController qmui_existingViewControllersOfClasses:classes]];
    }
    if ([self isKindOfClass:UINavigationController.class]) {
        [viewControllers addObjectsFromArray:[((UINavigationController *)self).visibleViewController qmui_existingViewControllersOfClasses:classes]];
    } else if ([self isKindOfClass:UITabBarController.class]) {
        [viewControllers addObjectsFromArray:[((UITabBarController *)self).selectedViewController qmui_existingViewControllersOfClasses:classes]];
    } else {
        // 如果不是常见的 container viewController，则直接获取所有 childViewController
        for (UIViewController *child in self.childViewControllers) {
            [viewControllers addObjectsFromArray:[child qmui_existingViewControllersOfClasses:classes]];
        }
    }
    
    for (Class class in classes) {
        if ([self isKindOfClass:class]) {
            [viewControllers addObject:self];
            break;
        }
    }
    return viewControllers.allObjects;
}

@end

@implementation QMUIConfiguration

+ (instancetype)sharedInstance {
    static dispatch_once_t pred;
    static QMUIConfiguration *sharedInstance;
    dispatch_once(&pred, ^{
        sharedInstance = [[QMUIConfiguration alloc] init];
    });
    return sharedInstance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [self initDefaultConfiguration];
    }
    return self;
}

static BOOL QMUI_hasAppliedInitialTemplate;
- (void)applyInitialTemplate {
    // XCTest 无法加载配置表，因此没有寻找 classes 的必要
    // https://github.com/Tencent/QMUI_iOS/issues/1312
    if (QMUI_hasAppliedInitialTemplate || IS_XCTEST) {
        return;
    }
    
    // 自动寻找并应用模板
    // Automatically look for templates and apply them
    // @see https://github.com/Tencent/QMUI_iOS/issues/264
    Protocol *protocol = @protocol(QMUIConfigurationTemplateProtocol);
    classref_t *classesref = nil;
    Class *classes = nil;
    int numberOfClasses = qmui_getProjectClassList(&classesref);
    if (numberOfClasses <= 0) {
        numberOfClasses = objc_getClassList(NULL, 0);
        classes = (__unsafe_unretained Class *)malloc(sizeof(Class) * numberOfClasses);
        objc_getClassList(classes, numberOfClasses);
        NSAssert(NO, @"如果你看到这条提示，建议到 GitHub 上提 issue，让我们联系你查看项目的配置表使用情况，否则请注释掉这一行。");
    }
    for (NSInteger i = 0; i < numberOfClasses; i++) {
        Class class = classesref ? (__bridge Class)classesref[i] : classes[i];
        // 这里用 containsString 是考虑到 Swift 里 className 由“项目前缀+class 名”组成，如果用 hasPrefix 就无法判断了
        // Use `containsString` instead of `hasPrefix` because class names in Swift have project prefix prepended
        if ([NSStringFromClass(class) containsString:@"QMUIConfigurationTemplate"] && [class conformsToProtocol:protocol]) {
            if ([class instancesRespondToSelector:@selector(shouldApplyTemplateAutomatically)]) {
                id<QMUIConfigurationTemplateProtocol> template = [[class alloc] init];
                if ([template shouldApplyTemplateAutomatically]) {
                    QMUI_hasAppliedInitialTemplate = YES;
                    _active = YES;// 标志配置表已生效
                    [template applyConfigurationTemplate];
                    // 只应用第一个 shouldApplyTemplateAutomatically 的主题
                    // Only apply the first template returned
                    break;
                }
            }
        }
    }
    
    if (classes) free(classes);
    
    QMUI_hasAppliedInitialTemplate = YES;
}

#pragma mark - Initialize default values

- (void)initDefaultConfiguration {
    
    #pragma mark - Global Color
    
    self.clearColor = UIColorMakeWithRGBA(255, 255, 255, 0);
    self.whiteColor = UIColorMake(255, 255, 255);
    self.blackColor = UIColorMake(0, 0, 0);
    self.grayColor = UIColorMake(179, 179, 179);
    self.grayDarkenColor = UIColorMake(163, 163, 163);
    self.grayLightenColor = UIColorMake(198, 198, 198);
    self.redColor = UIColorMake(250, 58, 58);
    self.greenColor = UIColorMake(159, 214, 97);
    self.blueColor = UIColorMake(49, 189, 243);
    self.yellowColor = UIColorMake(255, 207, 71);

    self.linkColor = UIColorMake(56, 116, 171);
    self.disabledColor = self.grayColor;
    self.maskDarkColor = UIColorMakeWithRGBA(0, 0, 0, .35f);
    self.maskLightColor = UIColorMakeWithRGBA(255, 255, 255, .5f);
    self.separatorColor = UIColorMake(222, 224, 226);
    self.separatorDashedColor = UIColorMake(17, 17, 17);
    self.placeholderColor = UIColorMake(196, 200, 208);
    
    self.testColorRed = UIColorMakeWithRGBA(255, 0, 0, .3);
    self.testColorGreen = UIColorMakeWithRGBA(0, 255, 0, .3);
    self.testColorBlue = UIColorMakeWithRGBA(0, 0, 255, .3);
    
    #pragma mark - UIControl
    
    self.controlHighlightedAlpha = 0.5f;
    self.controlDisabledAlpha = 0.5f;
    
    #pragma mark - UIButton
    
    self.buttonHighlightedAlpha = self.controlHighlightedAlpha;
    self.buttonDisabledAlpha = self.controlDisabledAlpha;
    self.buttonTintColor = self.blueColor;
    
    #pragma mark - UITextField & UITextView
    
    self.textFieldTextInsets = UIEdgeInsetsMake(0, 7, 0, 7);
    
    #pragma mark - NavigationBar
    
    self.navBarHighlightedAlpha = 0.2f;
    self.navBarDisabledAlpha = 0.2f;
    self.sizeNavBarBackIndicatorImageAutomatically = YES;
    // 这里必须直接写 ivar 而不是走 setter：setter 会遍历已存在的 navigationController 去刷新界面，
    // 而该遍历会访问 UIApplication.connectedScenes，此时我们正处在 sharedInstance 的 dispatch_once 内部，
    // 一旦遍历过程中有任何代码读配置表（QMUICMI 宏会再次调用 sharedInstance）就会死锁。
    // 同类问题见下方 IS_XCTEST 的处理以及 https://github.com/Tencent/QMUI_iOS/issues/1479
    // 默认值阶段也没有刷新的必要：此时既没有界面，也不需要安装 hook（-1 表示不干预）。
    _navBarButtonSpacing = -1;// -1 表示保持系统默认间距，详见 QMUIConfiguration.h 里的注释
    self.navBarLoadingMarginRight = 3;
    self.navBarAccessoryViewMarginLeft = 5;
    self.navBarActivityIndicatorViewStyle = UIActivityIndicatorViewStyleMedium;
    
    // XCTest 会在 dispatch_once 里访问 UIScreen 引发死锁，所以屏蔽掉
    // https://github.com/Tencent/QMUI_iOS/issues/1479
    if (!IS_XCTEST) {
        self.navBarCloseButtonImage = [UIImage qmui_imageWithShape:QMUIImageShapeNavClose size:CGSizeMake(16, 16) tintColor:self.navBarTintColor];
        self.navBarAccessoryViewTypeDisclosureIndicatorImage = [[UIImage qmui_imageWithShape:QMUIImageShapeTriangle size:CGSizeMake(8, 5) tintColor:self.navBarTitleColor] qmui_imageWithOrientation:UIImageOrientationDown];
    }
    
    
    #pragma mark - Toolbar
    
    self.toolBarHighlightedAlpha = 0.4f;
    self.toolBarDisabledAlpha = 0.4f;
    
    #pragma mark - SearchBar
    
    self.searchBarPlaceholderColor = self.placeholderColor;
    self.searchBarTextFieldCornerRadius = 2.0;
    
    #pragma mark - TableView / TableViewCell
    
    self.tableViewEstimatedHeightEnabled = YES;
    
    self.tableViewSeparatorColor = self.separatorColor;
    
    self.tableViewCellNormalHeight = UITableViewAutomaticDimension;
    self.tableViewCellSelectedBackgroundColor = UIColorMake(238, 239, 241);
    self.tableViewCellWarningBackgroundColor = self.yellowColor;
    self.tableViewCellSpacingBetweenDetailButtonAndDisclosureIndicator = 12;
    
    self.tableViewSectionHeaderBackgroundColor = UIColorMake(244, 244, 244);
    self.tableViewSectionFooterBackgroundColor = UIColorMake(244, 244, 244);
    self.tableViewSectionHeaderFont = UIFontBoldMake(12);
    self.tableViewSectionFooterFont = UIFontBoldMake(12);
    self.tableViewSectionHeaderTextColor = self.grayDarkenColor;
    self.tableViewSectionFooterTextColor = self.grayColor;
    self.tableViewSectionHeaderAccessoryMargins = UIEdgeInsetsMake(0, 15, 0, 0);
    self.tableViewSectionFooterAccessoryMargins = UIEdgeInsetsMake(0, 15, 0, 0);
    self.tableViewSectionHeaderContentInset = UIEdgeInsetsMake(4, 15, 4, 15);
    self.tableViewSectionFooterContentInset = UIEdgeInsetsMake(4, 15, 4, 15);
    self.tableViewSectionHeaderTopPadding = UITableViewAutomaticDimension;

    
    self.tableViewGroupedSeparatorColor = self.tableViewSeparatorColor;
    self.tableViewGroupedSectionHeaderFont = UIFontMake(12);
    self.tableViewGroupedSectionFooterFont = UIFontMake(12);
    self.tableViewGroupedSectionHeaderTextColor = self.grayDarkenColor;
    self.tableViewGroupedSectionFooterTextColor = self.grayColor;
    self.tableViewGroupedSectionHeaderAccessoryMargins = UIEdgeInsetsMake(0, 15, 0, 0);
    self.tableViewGroupedSectionFooterAccessoryMargins = UIEdgeInsetsMake(0, 15, 0, 0);
    self.tableViewGroupedSectionHeaderDefaultHeight = UITableViewAutomaticDimension;
    self.tableViewGroupedSectionFooterDefaultHeight = UITableViewAutomaticDimension;
    self.tableViewGroupedSectionHeaderContentInset = UIEdgeInsetsMake(16, 15, 8, 15);
    self.tableViewGroupedSectionFooterContentInset = UIEdgeInsetsMake(8, 15, 2, 15);
    self.tableViewInsetGroupedSectionHeaderTopPadding = UITableViewAutomaticDimension;
    
    self.tableViewInsetGroupedCornerRadius = 10;
    self.tableViewInsetGroupedHorizontalInset = PreferredValueForVisualDevice(20, 15);
    self.tableViewInsetGroupedSeparatorColor = self.tableViewSeparatorColor;
    self.tableViewInsetGroupedSectionHeaderFont = self.tableViewGroupedSectionHeaderFont;
    self.tableViewInsetGroupedSectionFooterFont = self.tableViewGroupedSectionFooterFont;
    self.tableViewInsetGroupedSectionHeaderTextColor = self.tableViewSectionHeaderTextColor;
    self.tableViewInsetGroupedSectionFooterTextColor = self.tableViewGroupedSectionFooterTextColor;
    self.tableViewInsetGroupedSectionHeaderAccessoryMargins = self.tableViewGroupedSectionHeaderAccessoryMargins;
    self.tableViewInsetGroupedSectionFooterAccessoryMargins = self.tableViewGroupedSectionFooterAccessoryMargins;
    self.tableViewInsetGroupedSectionHeaderDefaultHeight = self.tableViewGroupedSectionHeaderDefaultHeight;
    self.tableViewInsetGroupedSectionFooterDefaultHeight = self.tableViewGroupedSectionFooterDefaultHeight;
    self.tableViewInsetGroupedSectionHeaderContentInset = self.tableViewGroupedSectionHeaderContentInset;
    self.tableViewInsetGroupedSectionFooterContentInset = self.tableViewGroupedSectionFooterContentInset;
    self.tableViewInsetGroupedSectionHeaderTopPadding = UITableViewAutomaticDimension;
    
    #pragma mark - UIWindowLevel
    self.windowLevelQMUIAlertView = UIWindowLevelAlert - 4.0;
    self.windowLevelQMUIConsole = 1;
    
    #pragma mark - QMUILog
    self.shouldPrintDefaultLog = YES;
    self.shouldPrintInfoLog = YES;
    self.shouldPrintWarnLog = YES;
    self.shouldPrintQMUIWarnLogToConsole = IS_DEBUG && !IS_XCTEST;
    
    #pragma mark - QMUIBadge
    self.badgeOffset = CGPointMake(-9, 11);
    self.badgeOffsetLandscape = CGPointMake(-9, 6);
    self.updatesIndicatorSize = CGSizeMake(7, 7);
    self.updatesIndicatorOffset = CGPointMake(4, self.updatesIndicatorSize.height);
    self.updatesIndicatorOffsetLandscape = self.updatesIndicatorOffset;
    
    #pragma mark - Others
    
    self.supportedOrientationMask = UIInterfaceOrientationMaskAll;
    self.needsBackBarButtonItemTitle = YES;
    self.preventConcurrentNavigationControllerTransitions = YES;
    self.shouldFixTabBarSafeAreaInsetsBug = YES;
}

#pragma mark - Switch Setter

/// 对 UIAppearance 设置一次 image 属性，在升起第三方键盘时就会执行一次 -[UIImage initWithCoder:]，不管每次设置的是否是相同的对象，因此这里做一次值是否有变化的判断，尽量减少 UIAppearance 的设置。
/// 注意，由于 QMUIConfiguration 里的 property setter 不仅是 retain 值，还起到刷新界面的作用，因此只有 QMUIThemeImage、QMUIThemeColor 等会“在 theme 变化时自动刷新”的对象才能用这个方法，其他类型的数据请自行检查 setter 里的逻辑是否需要在每次都调用。
/// https://github.com/Tencent/QMUI_iOS/issues/1281
+ (void)performAction:(void (NS_NOESCAPE ^)(void))action ifValueChanged:(id)oldValue newValue:(id)newValue {
    if (!action) return;
    BOOL valueChanged = newValue != oldValue;
    if ([newValue isKindOfClass:NSValue.class]
        || [newValue isKindOfClass:UIFont.class]
        || ([newValue isKindOfClass:UIColor.class] && !((UIColor *)newValue).qmui_isQMUIDynamicColor)) {
        valueChanged = ![newValue isEqual:oldValue];
    }
    if (valueChanged) {
        action();
    }
}

- (void)setSwitchOnTintColor:(UIColor *)switchOnTintColor {
    [QMUIConfiguration performAction:^{
        _switchOnTintColor = switchOnTintColor;
        if (QMUIHelper.canUpdateAppearance) {
            [UISwitch appearance].onTintColor = switchOnTintColor;
        }
    } ifValueChanged:_switchOnTintColor newValue:switchOnTintColor];
}

- (void)setSwitchThumbTintColor:(UIColor *)switchThumbTintColor {
    [QMUIConfiguration performAction:^{
        _switchThumbTintColor = switchThumbTintColor;
        if (QMUIHelper.canUpdateAppearance) {
            [UISwitch appearance].thumbTintColor = switchThumbTintColor;
        }
    } ifValueChanged:_switchThumbTintColor newValue:switchThumbTintColor];
}

#pragma mark - NavigationBar Setter

- (UINavigationBarAppearance *)navigationBarAppearance {
    if (!_navigationBarAppearance) {
        _navigationBarAppearance = [[UINavigationBarAppearance alloc] init];
        [_navigationBarAppearance configureWithDefaultBackground];
    }
    return _navigationBarAppearance;
}

- (void)updateNavigationBarBarAppearance {
    if (QMUIHelper.canUpdateAppearance) {
        UINavigationBar.qmui_appearanceConfigured.standardAppearance = self.navigationBarAppearance;
        if (QMUICMIActivated && NavBarUsesStandardAppearanceOnly) {
            UINavigationBar.qmui_appearanceConfigured.scrollEdgeAppearance = self.navigationBarAppearance;
        }
    }
}

- (void)setNavBarButtonFont:(UIFont *)navBarButtonFont {
    [QMUIConfiguration performAction:^{
        _navBarButtonFont = navBarButtonFont;
        NSMutableDictionary<NSAttributedStringKey, id> *titleTextAttributes = self.navigationBarAppearance.buttonAppearance.normal.titleTextAttributes.mutableCopy;
        titleTextAttributes[NSFontAttributeName] = navBarButtonFont;
        self.navigationBarAppearance.buttonAppearance.normal.titleTextAttributes = titleTextAttributes;
        [self updateNavigationBarBarAppearance];
    } ifValueChanged:_navBarButtonFont newValue:navBarButtonFont];
}

- (void)setNavBarButtonFontBold:(UIFont *)navBarButtonFontBold {
    [QMUIConfiguration performAction:^{
        _navBarButtonFontBold = navBarButtonFontBold;
        NSMutableDictionary<NSAttributedStringKey, id> *titleTextAttributes = self.navigationBarAppearance.doneButtonAppearance.normal.titleTextAttributes.mutableCopy;
        titleTextAttributes[NSFontAttributeName] = navBarButtonFontBold;
        self.navigationBarAppearance.doneButtonAppearance.normal.titleTextAttributes = titleTextAttributes;
        [self updateNavigationBarBarAppearance];
    } ifValueChanged:_navBarButtonFontBold newValue:navBarButtonFontBold];
}

- (void)setNavBarTintColor:(UIColor *)navBarTintColor {
    _navBarTintColor = navBarTintColor;
    // tintColor 并没有声明 UI_APPEARANCE_SELECTOR，所以暂不使用 appearance 的方式去修改（虽然 appearance 方式实测是生效的）
    [self.appearanceUpdatingNavigationControllers enumerateObjectsUsingBlock:^(UINavigationController * _Nonnull navigationController,NSUInteger idx, BOOL * _Nonnull stop) {
        if (![navigationController.topViewController respondsToSelector:@selector(qmui_navigationBarTintColor)]) {
            navigationController.navigationBar.tintColor = _navBarTintColor;
        }
    }];
}

- (void)setNavBarBarTintColor:(UIColor *)navBarBarTintColor {
    [QMUIConfiguration performAction:^{
        _navBarBarTintColor = navBarBarTintColor;
        
        // 虽然样式统一通过 UIBarAppearance 设置，但 QMUI 里会从 appearance 的旧 API 取值作为默认值，所以这里依然要设置旧 API。
        if (QMUIHelper.canUpdateAppearance) {
            UINavigationBar.qmui_appearanceConfigured.barTintColor = navBarBarTintColor;
        }
        
        self.navigationBarAppearance.backgroundColor = navBarBarTintColor;
        [self updateNavigationBarBarAppearance];
        
        [self.appearanceUpdatingNavigationControllers enumerateObjectsUsingBlock:^(UINavigationController * _Nonnull navigationController,NSUInteger idx, BOOL * _Nonnull stop) {
            if (![navigationController.topViewController respondsToSelector:@selector(qmui_navigationBarBarTintColor)]) {
                navigationController.navigationBar.barTintColor = navBarBarTintColor;
            }
        }];
    } ifValueChanged:_navBarBarTintColor newValue:navBarBarTintColor];
}

- (void)setNavBarShadowImage:(UIImage *)navBarShadowImage {
    [QMUIConfiguration performAction:^{
        _navBarShadowImage = navBarShadowImage;
        
        self.navigationBarAppearance.shadowImage = navBarShadowImage;
        [self updateNavigationBarBarAppearance];
        
        // 虽然样式统一通过 UIBarAppearance 设置，但 QMUI 里会从 appearance 的旧 API 取值作为默认值，所以这里依然要设置旧 API。
        [self configureNavBarShadowImage];
        
    } ifValueChanged:_navBarShadowImage newValue:!navBarShadowImage ? _navBarShadowImage : navBarShadowImage];// NavBarShadowImage 特殊一点，因为它在 NavBarShadowImageColor 里又会被赋值，所以这里对常见的组合“image = nil && imageColor = xxx”做特殊处理，避免误以为 valueChanged
}

- (void)setNavBarShadowImageColor:(UIColor *)navBarShadowImageColor {
    [QMUIConfiguration performAction:^{
        _navBarShadowImageColor = navBarShadowImageColor;
        
        self.navigationBarAppearance.shadowColor = navBarShadowImageColor;
        [self updateNavigationBarBarAppearance];
        
        // 虽然样式统一通过 UIBarAppearance 设置，但 QMUI 里会从 appearance 的旧 API 取值作为默认值，所以这里依然要设置旧 API。
        [self configureNavBarShadowImage];
        
    } ifValueChanged:_navBarShadowImageColor newValue:navBarShadowImageColor];
}

- (void)configureNavBarShadowImage {
    UIImage *shadowImage = self.navBarShadowImage;
    if (shadowImage || self.navBarShadowImageColor) {
        if (shadowImage) {
            if (self.navBarShadowImageColor && shadowImage.renderingMode != UIImageRenderingModeAlwaysOriginal) {
                shadowImage = [shadowImage qmui_imageWithTintColor:self.navBarShadowImageColor];
            }
        } else {
            shadowImage = [UIImage qmui_imageWithColor:self.navBarShadowImageColor size:CGSizeMake(4, PixelOne) cornerRadius:0];
        }
        
        // 反向更新 NavBarShadowImage，以保证业务代码直接使用 NavBarShadowImage 宏能得到正确的图片
        _navBarShadowImage = shadowImage;
    }
    
    if (QMUIHelper.canUpdateAppearance) {
        UINavigationBar.qmui_appearanceConfigured.shadowImage = shadowImage;
    }
    
    [self.appearanceUpdatingNavigationControllers enumerateObjectsUsingBlock:^(UINavigationController * _Nonnull navigationController,NSUInteger idx, BOOL * _Nonnull stop) {
        if (![navigationController.topViewController respondsToSelector:@selector(qmui_navigationBarShadowImage)]) {
            navigationController.navigationBar.shadowImage = shadowImage;
        }
    }];
}

- (void)setNavBarStyle:(UIBarStyle)navBarStyle {
    [QMUIConfiguration performAction:^{
        _navBarStyle = navBarStyle;
        
        // 虽然样式统一通过 UIBarAppearance 设置，但 QMUI 里会从 appearance 的旧 API 取值作为默认值，所以这里依然要设置旧 API。
        if (QMUIHelper.canUpdateAppearance) {
            UINavigationBar.qmui_appearanceConfigured.barStyle = navBarStyle;
        }
        
        self.navigationBarAppearance.backgroundEffect = [UIBlurEffect effectWithStyle:navBarStyle == UIBarStyleDefault ? UIBlurEffectStyleSystemChromeMaterialLight : UIBlurEffectStyleSystemChromeMaterialDark];
        [self updateNavigationBarBarAppearance];
        
        [self.appearanceUpdatingNavigationControllers enumerateObjectsUsingBlock:^(UINavigationController * _Nonnull navigationController,NSUInteger idx, BOOL * _Nonnull stop) {
            if (![navigationController.topViewController respondsToSelector:@selector(qmui_navigationBarStyle)]) {
                navigationController.navigationBar.barStyle = navBarStyle;
            }
        }];
    } ifValueChanged:@(_navBarStyle) newValue:@(navBarStyle)];
}

- (void)setNavBarBackgroundImage:(UIImage *)navBarBackgroundImage {
    [QMUIConfiguration performAction:^{
        _navBarBackgroundImage = navBarBackgroundImage;
        
        // 虽然样式统一通过 UIBarAppearance 设置，但 QMUI 里会从 appearance 的旧 API 取值作为默认值，所以这里依然要设置旧 API。
        if (QMUIHelper.canUpdateAppearance) {
            [UINavigationBar.qmui_appearanceConfigured setBackgroundImage:navBarBackgroundImage forBarMetrics:UIBarMetricsDefault];
        }
        
        self.navigationBarAppearance.backgroundImage = navBarBackgroundImage;
        [self updateNavigationBarBarAppearance];
        
        [self.appearanceUpdatingNavigationControllers enumerateObjectsUsingBlock:^(UINavigationController * _Nonnull navigationController,NSUInteger idx, BOOL * _Nonnull stop) {
            if (![navigationController.topViewController respondsToSelector:@selector(qmui_navigationBarBackgroundImage)]) {
                [navigationController.navigationBar setBackgroundImage:navBarBackgroundImage forBarMetrics:UIBarMetricsDefault];
            }
        }];
    } ifValueChanged:_navBarBackgroundImage newValue:navBarBackgroundImage];
}

- (void)setNavBarTitleFont:(UIFont *)navBarTitleFont {
    [QMUIConfiguration performAction:^{
        _navBarTitleFont = navBarTitleFont;
        
        NSMutableDictionary<NSAttributedStringKey, id> *titleTextAttributes = self.navigationBarAppearance.titleTextAttributes.mutableCopy;
        titleTextAttributes[NSFontAttributeName] = navBarTitleFont;
        self.navigationBarAppearance.titleTextAttributes = titleTextAttributes;
        [self updateNavigationBarBarAppearance];
        
        // 虽然样式统一通过 UIBarAppearance 设置，但 QMUI 里会从 appearance 的旧 API 取值作为默认值，所以这里依然要设置旧 API。
        [self updateNavigationBarTitleAttributesIfNeeded];
    } ifValueChanged:_navBarTitleFont newValue:navBarTitleFont];
}

- (void)setNavBarTitleColor:(UIColor *)navBarTitleColor {
    [QMUIConfiguration performAction:^{
        _navBarTitleColor = navBarTitleColor;
        
        NSMutableDictionary<NSAttributedStringKey, id> *titleTextAttributes = self.navigationBarAppearance.titleTextAttributes.mutableCopy;
        titleTextAttributes[NSForegroundColorAttributeName] = navBarTitleColor;
        self.navigationBarAppearance.titleTextAttributes = titleTextAttributes;
        [self updateNavigationBarBarAppearance];
        
        // 虽然样式统一通过 UIBarAppearance 设置，但 QMUI 里会从 appearance 的旧 API 取值作为默认值，所以这里依然要设置旧 API。
        [self updateNavigationBarTitleAttributesIfNeeded];
    } ifValueChanged:_navBarTitleColor newValue:navBarTitleColor];
}

- (void)updateNavigationBarTitleAttributesIfNeeded {
    NSMutableDictionary<NSAttributedStringKey, id> *titleTextAttributes = UINavigationBar.qmui_appearanceConfigured.titleTextAttributes.mutableCopy;
    if (!titleTextAttributes) {
        titleTextAttributes = [[NSMutableDictionary alloc] init];
    }
    if (self.navBarTitleFont) {
        titleTextAttributes[NSFontAttributeName] = self.navBarTitleFont;
    }
    if (self.navBarTitleColor) {
        titleTextAttributes[NSForegroundColorAttributeName] = self.navBarTitleColor;
    }
    if (QMUIHelper.canUpdateAppearance) {
        UINavigationBar.qmui_appearanceConfigured.titleTextAttributes = titleTextAttributes;
    }
}

- (void)setNavBarLargeTitleFont:(UIFont *)navBarLargeTitleFont {
    [QMUIConfiguration performAction:^{
        _navBarLargeTitleFont = navBarLargeTitleFont;
        
        // 虽然样式统一通过 UIBarAppearance 设置，但 QMUI 里会从 appearance 的旧 API 取值作为默认值，所以这里依然要设置旧 API。
        [self updateNavigationBarLargeTitleTextAttributesIfNeeded];
        
        NSMutableDictionary<NSAttributedStringKey, id> *largeTitleTextAttributes = self.navigationBarAppearance.largeTitleTextAttributes.mutableCopy;
        largeTitleTextAttributes[NSFontAttributeName] = navBarLargeTitleFont;
        self.navigationBarAppearance.largeTitleTextAttributes = largeTitleTextAttributes;
        [self updateNavigationBarBarAppearance];
    } ifValueChanged:_navBarLargeTitleFont newValue:navBarLargeTitleFont];
}

- (void)setNavBarLargeTitleColor:(UIColor *)navBarLargeTitleColor {
    [QMUIConfiguration performAction:^{
        _navBarLargeTitleColor = navBarLargeTitleColor;
        
        // 虽然样式统一通过 UIBarAppearance 设置，但 QMUI 里会从 appearance 的旧 API 取值作为默认值，所以这里依然要设置旧 API。
        [self updateNavigationBarLargeTitleTextAttributesIfNeeded];
        
        NSMutableDictionary<NSAttributedStringKey, id> *largeTitleTextAttributes = self.navigationBarAppearance.largeTitleTextAttributes.mutableCopy;
        largeTitleTextAttributes[NSForegroundColorAttributeName] = navBarLargeTitleColor;
        self.navigationBarAppearance.largeTitleTextAttributes = largeTitleTextAttributes;
        [self updateNavigationBarBarAppearance];
    } ifValueChanged:_navBarLargeTitleColor newValue:navBarLargeTitleColor];
}

- (void)updateNavigationBarLargeTitleTextAttributesIfNeeded {
    NSMutableDictionary<NSString *, id> *largeTitleTextAttributes = [[NSMutableDictionary alloc] init];
    if (self.navBarLargeTitleFont) {
        largeTitleTextAttributes[NSFontAttributeName] = self.navBarLargeTitleFont;
    }
    if (self.navBarLargeTitleColor) {
        largeTitleTextAttributes[NSForegroundColorAttributeName] = self.navBarLargeTitleColor;
    }
    if (QMUIHelper.canUpdateAppearance) {
        UINavigationBar.qmui_appearanceConfigured.largeTitleTextAttributes = largeTitleTextAttributes;
    }
}

- (void)setSizeNavBarBackIndicatorImageAutomatically:(BOOL)sizeNavBarBackIndicatorImageAutomatically {
    _sizeNavBarBackIndicatorImageAutomatically = sizeNavBarBackIndicatorImageAutomatically;
    if (sizeNavBarBackIndicatorImageAutomatically && self.navBarBackIndicatorImage && !CGSizeEqualToSize(self.navBarBackIndicatorImage.size, kUINavigationBarBackIndicatorImageSize)) {
        self.navBarBackIndicatorImage = self.navBarBackIndicatorImage;// 重新设置一次，以触发自动调整大小
    }
}

- (void)setNavBarBackIndicatorImage:(UIImage *)navBarBackIndicatorImage {
    [QMUIConfiguration performAction:^{
        _navBarBackIndicatorImage = navBarBackIndicatorImage;
        
        // 返回按钮的图片frame是和系统默认的返回图片的大小一致的（13, 21），所以用自定义返回箭头时要保证图片大小与系统的箭头大小一样，否则无法对齐
        // Make sure custom back button image is the same size as the system's back button image, i.e. (13, 21), due to the same frame size they share.
        if (navBarBackIndicatorImage && self.sizeNavBarBackIndicatorImageAutomatically) {
            CGSize systemBackIndicatorImageSize = kUINavigationBarBackIndicatorImageSize;
            CGSize customBackIndicatorImageSize = _navBarBackIndicatorImage.size;
            if (!CGSizeEqualToSize(customBackIndicatorImageSize, systemBackIndicatorImageSize)) {
                CGFloat imageExtensionVerticalFloat = CGFloatGetCenter(systemBackIndicatorImageSize.height, customBackIndicatorImageSize.height);
                _navBarBackIndicatorImage = [[_navBarBackIndicatorImage qmui_imageWithSpacingExtensionInsets:UIEdgeInsetsMake(imageExtensionVerticalFloat,
                                                                                                                              0,
                                                                                                                              imageExtensionVerticalFloat,
                                                                                                                              systemBackIndicatorImageSize.width - customBackIndicatorImageSize.width)] imageWithRenderingMode:_navBarBackIndicatorImage.renderingMode];
            }
        }
    
        // 虽然样式统一通过 UIBarAppearance 设置，但 QMUI 里会从 appearance 的旧 API 取值作为默认值，所以这里依然要设置旧 API。
        if (QMUIHelper.canUpdateAppearance) {
            UINavigationBar *navBarAppearance = UINavigationBar.qmui_appearanceConfigured;
            navBarAppearance.backIndicatorImage = _navBarBackIndicatorImage;
            navBarAppearance.backIndicatorTransitionMaskImage = _navBarBackIndicatorImage;
        }
        
        [self.navigationBarAppearance setBackIndicatorImage:_navBarBackIndicatorImage transitionMaskImage:_navBarBackIndicatorImage];
        [self updateNavigationBarBarAppearance];
        
        [self.appearanceUpdatingNavigationControllers enumerateObjectsUsingBlock:^(UINavigationController * _Nonnull navigationController,NSUInteger idx, BOOL * _Nonnull stop) {
            navigationController.navigationBar.backIndicatorImage = _navBarBackIndicatorImage;
            navigationController.navigationBar.backIndicatorTransitionMaskImage = _navBarBackIndicatorImage;
        }];
    } ifValueChanged:_navBarBackIndicatorImage newValue:navBarBackIndicatorImage];
}

- (void)setNavBarBackButtonTitlePositionAdjustment:(UIOffset)navBarBackButtonTitlePositionAdjustment {
    [QMUIConfiguration performAction:^{
        _navBarBackButtonTitlePositionAdjustment = navBarBackButtonTitlePositionAdjustment;
        
        // 虽然样式统一通过 UIBarAppearance 设置，但 QMUI 里会从 appearance 的旧 API 取值作为默认值，所以这里依然要设置旧 API。
        if (QMUIHelper.canUpdateAppearance) {
            UIBarButtonItem *backBarButtonItem = [UIBarButtonItem appearance];
            [backBarButtonItem setBackButtonTitlePositionAdjustment:_navBarBackButtonTitlePositionAdjustment forBarMetrics:UIBarMetricsDefault];
        }
        
        self.navigationBarAppearance.backButtonAppearance.normal.titlePositionAdjustment = navBarBackButtonTitlePositionAdjustment;
        [self updateNavigationBarBarAppearance];
    } ifValueChanged:[NSValue valueWithUIOffset:_navBarBackButtonTitlePositionAdjustment] newValue:[NSValue valueWithUIOffset:navBarBackButtonTitlePositionAdjustment]];
}

- (void)setNavBarButtonSpacing:(CGFloat)navBarButtonSpacing {
    if (navBarButtonSpacing == _navBarButtonSpacing) return;// 值没变就没必要遍历界面刷新
    _navBarButtonSpacing = navBarButtonSpacing;
    if (navBarButtonSpacing >= 0) {
        // 该功能需要 hook 系统方法，所以只在业务真正设置了间距时才安装，避免不需要的项目也被 hook
        [UINavigationBar qmui_applyBarButtonSpacingIfNeeded];
    }
    // 系统只在创建 buttonBar 时读取一次间距值，之后即便重设 items 也不会重新读取（实测），所以已存在的界面需要主动刷新
    [self.appearanceUpdatingNavigationControllers enumerateObjectsUsingBlock:^(UINavigationController * _Nonnull navigationController, NSUInteger idx, BOOL * _Nonnull stop) {
        [navigationController.navigationBar qmui_updateBarButtonSpacing];
    }];
}

#pragma mark - ToolBar Setter

- (UIToolbarAppearance *)toolBarAppearance {
    if (!_toolBarAppearance) {
        _toolBarAppearance = [[UIToolbarAppearance alloc] init];
        [_toolBarAppearance configureWithDefaultBackground];
    }
    return _toolBarAppearance;
}

- (void)updateToolBarBarAppearance {
    if (QMUIHelper.canUpdateAppearance) {
        UIToolbar.qmui_appearanceConfigured.standardAppearance = self.toolBarAppearance;
        if (QMUICMIActivated && ToolBarUsesStandardAppearanceOnly) {
            UIToolbar.qmui_appearanceConfigured.scrollEdgeAppearance = self.toolBarAppearance;
        }
    }
    [self.appearanceUpdatingToolbarControllers enumerateObjectsUsingBlock:^(UINavigationController * _Nonnull navigationController, NSUInteger idx, BOOL * _Nonnull stop) {
        navigationController.toolbar.standardAppearance = self.toolBarAppearance;
        if (QMUICMIActivated && ToolBarUsesStandardAppearanceOnly) {
            navigationController.toolbar.scrollEdgeAppearance = self.toolBarAppearance;
        }
    }];
}

- (void)setToolBarTintColor:(UIColor *)toolBarTintColor {
    _toolBarTintColor = toolBarTintColor;
    // tintColor 并没有声明 UI_APPEARANCE_SELECTOR，所以暂不使用 appearance 的方式去修改（虽然 appearance 方式实测是生效的）
    [self.appearanceUpdatingNavigationControllers enumerateObjectsUsingBlock:^(UINavigationController * _Nonnull navigationController, NSUInteger idx, BOOL * _Nonnull stop) {
        navigationController.toolbar.tintColor = _toolBarTintColor;
    }];
}

- (void)setToolBarStyle:(UIBarStyle)toolBarStyle {
    [QMUIConfiguration performAction:^{
        _toolBarStyle = toolBarStyle;
        if (QMUIHelper.canUpdateAppearance) {
            UIToolbar.qmui_appearanceConfigured.barStyle = toolBarStyle;
        }
        
        self.toolBarAppearance.backgroundEffect = [UIBlurEffect effectWithStyle:toolBarStyle == UIBarStyleDefault ? UIBlurEffectStyleSystemChromeMaterialLight : UIBlurEffectStyleSystemChromeMaterialDark];
        [self updateToolBarBarAppearance];
    } ifValueChanged:@(_toolBarStyle) newValue:@(toolBarStyle)];
}

- (void)setToolBarBarTintColor:(UIColor *)toolBarBarTintColor {
    [QMUIConfiguration performAction:^{
        _toolBarBarTintColor = toolBarBarTintColor;
        if (QMUIHelper.canUpdateAppearance) {
            UIToolbar.qmui_appearanceConfigured.barTintColor = _toolBarBarTintColor;
        }
        
        self.toolBarAppearance.backgroundColor = toolBarBarTintColor;
        [self updateToolBarBarAppearance];
    } ifValueChanged:_toolBarBarTintColor newValue:toolBarBarTintColor];
}

- (void)setToolBarBackgroundImage:(UIImage *)toolBarBackgroundImage {
    [QMUIConfiguration performAction:^{
        _toolBarBackgroundImage = toolBarBackgroundImage;
        if (QMUIHelper.canUpdateAppearance) {
            [UIToolbar.qmui_appearanceConfigured setBackgroundImage:_toolBarBackgroundImage forToolbarPosition:UIBarPositionAny barMetrics:UIBarMetricsDefault];
        }
        
        self.toolBarAppearance.backgroundImage = toolBarBackgroundImage;
        [self updateToolBarBarAppearance];
    } ifValueChanged:_toolBarBackgroundImage newValue:toolBarBackgroundImage];
}

- (void)setToolBarShadowImageColor:(UIColor *)toolBarShadowImageColor {
    [QMUIConfiguration performAction:^{
        _toolBarShadowImageColor = toolBarShadowImageColor;
        UIImage *shadowImage = toolBarShadowImageColor ? [UIImage qmui_imageWithColor:_toolBarShadowImageColor size:CGSizeMake(1, PixelOne) cornerRadius:0] : nil;
        if (QMUIHelper.canUpdateAppearance) {
            [UIToolbar.qmui_appearanceConfigured setShadowImage:shadowImage forToolbarPosition:UIBarPositionAny];
        }
        
        self.toolBarAppearance.shadowColor = toolBarShadowImageColor;
        [self updateToolBarBarAppearance];
    } ifValueChanged:_toolBarShadowImageColor newValue:toolBarShadowImageColor];
}

#pragma mark - TabBar Setter

- (UITabBarAppearance *)tabBarAppearance {
    if (!_tabBarAppearance) {
        _tabBarAppearance = [[UITabBarAppearance alloc] init];
        [_tabBarAppearance configureWithDefaultBackground];
    }
    return _tabBarAppearance;
}

- (void)updateTabBarAppearance {
    if (QMUIHelper.canUpdateAppearance) {
        UITabBar.qmui_appearanceConfigured.standardAppearance = self.tabBarAppearance;
        if (QMUICMIActivated && TabBarUsesStandardAppearanceOnly) {
            UITabBar.qmui_appearanceConfigured.scrollEdgeAppearance = self.tabBarAppearance;
        }
    }
    [self.appearanceUpdatingTabBarControllers enumerateObjectsUsingBlock:^(UITabBarController * _Nonnull tabBarController, NSUInteger idx, BOOL * _Nonnull stop) {
        tabBarController.tabBar.standardAppearance = self.tabBarAppearance;
        if (QMUICMIActivated && TabBarUsesStandardAppearanceOnly) {
            tabBarController.tabBar.scrollEdgeAppearance = self.tabBarAppearance;
        }
        [tabBarController.tabBar setNeedsLayout];// theme 不跟随系统的情况下切换 Light/Dark，tabBarAppearance.backgroundEffect 虽然值被更新了，但样式被刷新，这里手动触发一下
    }];
}

- (void)setTabBarBarTintColor:(UIColor *)tabBarBarTintColor {
    [QMUIConfiguration performAction:^{
        _tabBarBarTintColor = tabBarBarTintColor;
        self.tabBarAppearance.backgroundColor = tabBarBarTintColor;
        [self updateTabBarAppearance];
    } ifValueChanged:_tabBarBarTintColor newValue:tabBarBarTintColor];
}

- (void)setTabBarStyle:(UIBarStyle)tabBarStyle {
    [QMUIConfiguration performAction:^{
        _tabBarStyle = tabBarStyle;
        self.tabBarAppearance.backgroundEffect = [UIBlurEffect effectWithStyle:tabBarStyle == UIBarStyleDefault ? UIBlurEffectStyleSystemChromeMaterialLight : UIBlurEffectStyleSystemChromeMaterialDark];
        [self updateTabBarAppearance];
    } ifValueChanged:@(_tabBarStyle) newValue:@(tabBarStyle)];
}

- (void)setTabBarBackgroundImage:(UIImage *)tabBarBackgroundImage {
    [QMUIConfiguration performAction:^{
        _tabBarBackgroundImage = tabBarBackgroundImage;
        self.tabBarAppearance.backgroundImage = tabBarBackgroundImage;
        [self updateTabBarAppearance];
    } ifValueChanged:_tabBarBackgroundImage newValue:tabBarBackgroundImage];
}

- (void)setTabBarShadowImageColor:(UIColor *)tabBarShadowImageColor {
    [QMUIConfiguration performAction:^{
        _tabBarShadowImageColor = tabBarShadowImageColor;
        self.tabBarAppearance.shadowColor = tabBarShadowImageColor;
        [self updateTabBarAppearance];
    } ifValueChanged:_tabBarShadowImageColor newValue:tabBarShadowImageColor];
}

- (void)setTabBarItemTitleFont:(UIFont *)tabBarItemTitleFont {
    [QMUIConfiguration performAction:^{
        _tabBarItemTitleFont = tabBarItemTitleFont;
        [self.tabBarAppearance qmui_applyItemAppearanceWithBlock:^(UITabBarItemAppearance * _Nonnull itemAppearance) {
            NSMutableDictionary<NSAttributedStringKey, id> *attributes = itemAppearance.normal.titleTextAttributes.mutableCopy;
            attributes[NSFontAttributeName] = tabBarItemTitleFont;
            itemAppearance.normal.titleTextAttributes = attributes.copy;
        }];
        [self updateTabBarAppearance];
    } ifValueChanged:_tabBarItemTitleFont newValue:tabBarItemTitleFont];
}

- (void)setTabBarItemTitleFontSelected:(UIFont *)tabBarItemTitleFontSelected {
    [QMUIConfiguration performAction:^{
        _tabBarItemTitleFontSelected = tabBarItemTitleFontSelected;
        [self.tabBarAppearance qmui_applyItemAppearanceWithBlock:^(UITabBarItemAppearance * _Nonnull itemAppearance) {
            NSMutableDictionary<NSAttributedStringKey, id> *attributes = itemAppearance.selected.titleTextAttributes.mutableCopy;
            attributes[NSFontAttributeName] = tabBarItemTitleFontSelected;
            itemAppearance.selected.titleTextAttributes = attributes.copy;
        }];
        [self updateTabBarAppearance];
    } ifValueChanged:_tabBarItemTitleFontSelected newValue:tabBarItemTitleFontSelected];
}

- (void)setTabBarItemTitleColor:(UIColor *)tabBarItemTitleColor {
    [QMUIConfiguration performAction:^{
        _tabBarItemTitleColor = tabBarItemTitleColor;
        [self.tabBarAppearance qmui_applyItemAppearanceWithBlock:^(UITabBarItemAppearance * _Nonnull itemAppearance) {
            NSMutableDictionary<NSAttributedStringKey, id> *attributes = itemAppearance.normal.titleTextAttributes.mutableCopy;
            attributes[NSForegroundColorAttributeName] = tabBarItemTitleColor;
            itemAppearance.normal.titleTextAttributes = attributes.copy;
        }];
        [self updateTabBarAppearance];
    } ifValueChanged:_tabBarItemTitleColor newValue:tabBarItemTitleColor];
}

- (void)setTabBarItemTitleColorSelected:(UIColor *)tabBarItemTitleColorSelected {
    [QMUIConfiguration performAction:^{
        _tabBarItemTitleColorSelected = tabBarItemTitleColorSelected;
        [self.tabBarAppearance qmui_applyItemAppearanceWithBlock:^(UITabBarItemAppearance * _Nonnull itemAppearance) {
            NSMutableDictionary<NSAttributedStringKey, id> *attributes = itemAppearance.selected.titleTextAttributes.mutableCopy;
            attributes[NSForegroundColorAttributeName] = tabBarItemTitleColorSelected;
            itemAppearance.selected.titleTextAttributes = attributes.copy;
        }];
        [self updateTabBarAppearance];
    } ifValueChanged:_tabBarItemTitleColorSelected newValue:tabBarItemTitleColorSelected];
}

- (void)setTabBarItemImageColor:(UIColor *)tabBarItemImageColor {
    [QMUIConfiguration performAction:^{
        _tabBarItemImageColor = tabBarItemImageColor;
        [self.tabBarAppearance qmui_applyItemAppearanceWithBlock:^(UITabBarItemAppearance * _Nonnull itemAppearance) {
            itemAppearance.normal.iconColor = tabBarItemImageColor;
        }];
        [self updateTabBarAppearance];
    } ifValueChanged:_tabBarItemImageColor newValue:tabBarItemImageColor];
}

- (void)setTabBarItemImageColorSelected:(UIColor *)tabBarItemImageColorSelected {
    [QMUIConfiguration performAction:^{
        _tabBarItemImageColorSelected = tabBarItemImageColorSelected;
        [self.tabBarAppearance qmui_applyItemAppearanceWithBlock:^(UITabBarItemAppearance * _Nonnull itemAppearance) {
            itemAppearance.selected.iconColor = tabBarItemImageColorSelected;
        }];
        [self updateTabBarAppearance];
    } ifValueChanged:_tabBarItemImageColorSelected newValue:tabBarItemImageColorSelected];
}

- (void)setDefaultStatusBarStyle:(UIStatusBarStyle)defaultStatusBarStyle {
    _defaultStatusBarStyle = defaultStatusBarStyle;
    [[QMUIHelper visibleViewController] setNeedsStatusBarAppearanceUpdate];
}

- (void)setShouldFixNavigationBarCollapsingToZeroHeightBug:(BOOL)shouldFixNavigationBarCollapsingToZeroHeightBug {
    _shouldFixNavigationBarCollapsingToZeroHeightBug = shouldFixNavigationBarCollapsingToZeroHeightBug;
    if (shouldFixNavigationBarCollapsingToZeroHeightBug) {
        // 该修复需要 hook 系统方法，所以只在开关打开时才安装，避免不需要的项目也被 hook
        [UINavigationItem qmui_fixCollapsingToZeroHeightBugIfNeeded];
    }
}

- (void)setShouldFixNavigationBarCoveringViewBug:(BOOL)shouldFixNavigationBarCoveringViewBug {
    _shouldFixNavigationBarCoveringViewBug = shouldFixNavigationBarCoveringViewBug;
    if (shouldFixNavigationBarCoveringViewBug) {
        // 该修复需要 hook 系统方法，所以只在开关打开时才安装，避免不需要的项目也被 hook
        [UINavigationController qmui_fixNavigationBarCoveringViewBugIfNeeded];
    }
}

- (void)setShouldFixNavigationBarTitleViewDetachedBug:(BOOL)shouldFixNavigationBarTitleViewDetachedBug {
    _shouldFixNavigationBarTitleViewDetachedBug = shouldFixNavigationBarTitleViewDetachedBug;
    if (shouldFixNavigationBarTitleViewDetachedBug) {
        // 该修复需要 hook 系统方法，所以只在开关打开时才安装，避免不需要的项目也被 hook
        [UINavigationBar qmui_fixTitleViewDetachedBugIfNeeded];
    }
}

- (void)setShouldDisableNavigationBarBackButtonMenu:(BOOL)shouldDisableNavigationBarBackButtonMenu {
    _shouldDisableNavigationBarBackButtonMenu = shouldDisableNavigationBarBackButtonMenu;
    // 长按返回按钮的菜单由 UIKit 偏好 NavigationBarBackButtonShowsContextMenu（com.apple.UIKit 域）控制（iOS 27.2 逆向 + 实测确认）。
    // UIKit 在第一次生成返回按钮菜单时用 dispatch_once 读取一次并缓存，所以必须在首个返回按钮出现前设置，之后再改都不生效。
    // 这里用 registerDefaults 写入进程内共享的 registration domain，UIKit 的 suite 也能读到，且不会持久化到磁盘。
    static BOOL hasRegistered = NO;
    NSString *key = [NSString qmui_stringByConcat:@"NavigationBar", @"BackButton", @"ShowsContextMenu", nil];
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if (shouldDisableNavigationBarBackButtonMenu) {
        [defaults registerDefaults:@{key: @NO}];
        hasRegistered = YES;
    } else if (hasRegistered) {
        // 撤销之前注册的值，让 UIKit 回到系统默认行为，而不是写入 YES（写 YES 可能改变低版本 SDK 编译的 App 的默认行为）
        NSMutableDictionary<NSString *, id> *registration = [[defaults volatileDomainForName:NSRegistrationDomain] mutableCopy];
        [registration removeObjectForKey:key];
        [defaults setVolatileDomain:registration forName:NSRegistrationDomain];
        hasRegistered = NO;
    }
}

- (void)setShouldHideScrollEdgeEffect:(BOOL)shouldHideScrollEdgeEffect {
    _shouldHideScrollEdgeEffect = shouldHideScrollEdgeEffect;
#ifdef IOS26_SDK_ALLOWED
    // scroll edge effect 是 iOS 26 才引入的，低于该版本不存在可隐藏的东西，所以把版本判断放在最前面，
    // 保证低版本系统下连 hook 都不会被安装
    if (@available(iOS 26.0, *)) {
        if (shouldHideScrollEdgeEffect) {
            // 需要 hook 系统方法，所以只在开关打开时才安装，避免不需要的项目也被 hook
            [UIScrollView qmui_hideScrollEdgeEffectIfNeeded];
        }
    }
#endif
}

#pragma mark - Appearance Updating Views

// 解决某些场景下更新配置表无法覆盖样式的问题 https://github.com/Tencent/QMUI_iOS/issues/700

- (NSArray <UITabBarController *>*)appearanceUpdatingTabBarControllers {
    NSArray<Class<UIAppearanceContainer>> *classes = nil;
    if (self.tabBarContainerClasses.count > 0) {
        classes = self.tabBarContainerClasses;
    } else {
        classes = @[UITabBarController.class];
    }
    // tabBarContainerClasses 里可能会设置非 UITabBarController 的 class，由于这里只需要关注 UITabBarController 的，所以做一次过滤
    classes = [classes qmui_filterWithBlock:^BOOL(Class<UIAppearanceContainer>  _Nonnull item) {
        return [item.class isSubclassOfClass:UITabBarController.class];
    }];
    return (NSArray <UITabBarController *>*)[self appearanceUpdatingViewControllersOfClasses:classes];
}

- (NSArray <UINavigationController *>*)appearanceUpdatingNavigationControllers {
    NSArray<Class<UIAppearanceContainer>> *classes = nil;
    if (self.navBarContainerClasses.count > 0) {
        classes = self.navBarContainerClasses;
    } else {
        classes = @[UINavigationController.class];
    }
    // navBarContainerClasses 里可能会设置非 UINavigationController 的 class，由于这里只需要关注 UINavigationController 的，所以做一次过滤
    classes = [classes qmui_filterWithBlock:^BOOL(Class<UIAppearanceContainer>  _Nonnull item) {
        return [item.class isSubclassOfClass:UINavigationController.class];
    }];
    return (NSArray <UINavigationController *>*)[self appearanceUpdatingViewControllersOfClasses:classes];
}

- (NSArray <UINavigationController *>*)appearanceUpdatingToolbarControllers {
    NSArray<Class<UIAppearanceContainer>> *classes = nil;
    if (self.toolBarContainerClasses.count > 0) {
        classes = self.toolBarContainerClasses;
    } else {
        classes = @[UINavigationController.class];
    }
    // toolBarContainerClasses 里可能会设置非 UINavigationController 的 class，由于这里只需要关注 UINavigationController 的，所以做一次过滤
    classes = [classes qmui_filterWithBlock:^BOOL(Class<UIAppearanceContainer>  _Nonnull item) {
        return [item.class isSubclassOfClass:UINavigationController.class];
    }];
    return (NSArray <UINavigationController *>*)[self appearanceUpdatingViewControllersOfClasses:classes];
}

- (NSArray <UIViewController *>*)appearanceUpdatingViewControllersOfClasses:(NSArray<Class<UIAppearanceContainer>> *)classes {
    if (!classes.count) return nil;
    NSMutableArray *viewControllers = [NSMutableArray array];
    [QMUIHelper.qmui_allWindows enumerateObjectsUsingBlock:^(__kindof UIWindow * _Nonnull window, NSUInteger idx, BOOL * _Nonnull stop) {
        if (window.rootViewController) {
            [viewControllers addObjectsFromArray:[window.rootViewController qmui_existingViewControllersOfClasses:classes]];
        }
    }];
    return viewControllers;
}

@end

@implementation UINavigationBar (QMUIConfiguration)

+ (instancetype)qmui_appearanceConfigured {
    if (QMUICMIActivated && NavBarContainerClasses) {
        return [self appearanceWhenContainedInInstancesOfClasses:NavBarContainerClasses];
    }
    return [self appearance];
}

@end

@implementation UITabBar (QMUIConfiguration)

+ (instancetype)qmui_appearanceConfigured {
    if (QMUICMIActivated && TabBarContainerClasses) {
        return [self appearanceWhenContainedInInstancesOfClasses:TabBarContainerClasses];
    }
    return [self appearance];
}

@end

@implementation UIToolbar (QMUIConfiguration)

+ (instancetype)qmui_appearanceConfigured {
    if (QMUICMIActivated && ToolBarContainerClasses) {
        return [self appearanceWhenContainedInInstancesOfClasses:ToolBarContainerClasses];
    }
    return [self appearance];
}

@end

@implementation UITabBarItem (QMUIConfiguration)

+ (instancetype)qmui_appearanceConfigured {
    if (QMUICMIActivated && TabBarContainerClasses) {
        return [self appearanceWhenContainedInInstancesOfClasses:TabBarContainerClasses];
    }
    return [self appearance];
}

@end
