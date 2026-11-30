/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  QMUIHelper.h
//  qmui
//
//  Created by QMUI Team on 14/10/25.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "QMUICommonDefines.h"

NS_ASSUME_NONNULL_BEGIN

@interface QMUIHelper : NSObject

+ (instancetype)sharedInstance;

/**
 用一个 identifier 标记某一段 block，使其对应该 identifier 只会被运行一次
 @param block 要执行的一段逻辑
 @param identifier 唯一的标记，建议在 identifier 里添加当前这段业务的特有名称，例如用于 swizzle 的可以加“swizzled”前缀，以避免与其他业务共用同一个 identifier 引发 bug
 */
+ (BOOL)executeBlock:(void (NS_NOESCAPE ^)(void))block oncePerIdentifier:(NSString *)identifier;

/**
 将 UIViewContentMode 转为对应的 CALayerContentsGravity
 */
+ (CALayerContentsGravity)layerContentsGravityWithContentMode:(UIViewContentMode)contentMode;
@end

@interface QMUIHelper (Bundle)

/// 获取 QMUIKit.framework Images.xcassets 内的图片资源
/// @param name 图片名
+ (nullable UIImage *)imageWithName:(NSString *)name;

@end

@interface QMUIHelper (SystemVersion)
+ (NSInteger)numbericOSVersion;
+ (NSComparisonResult)compareSystemVersion:(nonnull NSString *)currentVersion toVersion:(nonnull NSString *)targetVersion;
+ (BOOL)isCurrentSystemAtLeastVersion:(nonnull NSString *)targetVersion;
+ (BOOL)isCurrentSystemLowerThanVersion:(nonnull NSString *)targetVersion;
@end

@interface QMUIHelper (DynamicType)

/// 返回当前 contentSize 的 level，这个值可以在设置里面的“字体大小”查看，辅助功能里面有个“更大字体”可以设置更大的字体，不过这里我们这个接口将更大字体都做了统一，都返回“字体大小”里面最大值。
/// Returns the level of contentSize
/// The value can be set in Settings - Display & Brightness - Text Size as well as in General - Accessibility - Larger Text
/// This method returns the value set by user or the maximum value in Text Size, whichever is smaller
+ (nonnull NSNumber *)preferredContentSizeLevel;

/// 设置当前 cell 的高度，heights 是有七个数值的数组，对于不支持的iOS版本，则选择中间的值返回。
/// Sets height of the cell; Heights consist of 7 numberic values; Returns the middle value on legacy iOS versions.
+ (CGFloat)heightForDynamicTypeCell:(nonnull NSArray *)heights;
@end


@interface QMUIHelper (Keyboard)

/**
 * 判断当前 App 里的键盘是否升起，默认为 NO
 * Returns the visibility of the keybord. Default value is NO.
 */
+ (BOOL)isKeyboardVisible DEPRECATED_MSG_ATTRIBUTE("对 iPad 浮动键盘的兼容不准确，请改为用 QMUIKeyboardManager");

/**
 * 记录上一次键盘显示时的高度（基于整个 App 所在的 window 的坐标系），注意使用前用 `isKeyboardVisible` 判断键盘是否显示，因为即便是键盘被隐藏的情况下，调用 `lastKeyboardHeightInApplicationWindowWhenVisible` 也会得到高度值。
 */
+ (CGFloat)lastKeyboardHeightInApplicationWindowWhenVisible DEPRECATED_MSG_ATTRIBUTE("对 iPad 浮动键盘的兼容不准确，请改为用 QMUIKeyboardManager");

/**
 * 获取当前键盘frame相关
 * @warning 不建议直接通过这个方法获取高度，而是使用<code>keyboardHeightWithNotification:inView:</code>，因为在后者的实现里会将键盘的rect转换坐标系，转换过程就会处理横竖屏旋转问题。
 */
+ (CGRect)keyboardRectWithNotification:(nullable NSNotification *)notification DEPRECATED_MSG_ATTRIBUTE("对 iPad 浮动键盘的兼容不准确，请改为用 QMUIKeyboardManager");

/// 获取当前键盘的高度，注意高度可能为0（例如第三方键盘会发出两次notification，其中第一次的高度就为0）
+ (CGFloat)keyboardHeightWithNotification:(nullable NSNotification *)notification DEPRECATED_MSG_ATTRIBUTE("对 iPad 浮动键盘的兼容不准确，请改为用 QMUIKeyboardManager");

/**
 * 获取当前键盘在屏幕上的可见高度，注意外接键盘（iPad那种）时，[QMUIHelper keyboardRectWithNotification]得到的键盘rect里有一部分是超出屏幕，不可见的，如果直接拿rect的高度来计算就会与意图相悖。
 * @param notification 接收到的键盘事件的UINotification对象
 * @param view 要得到的键盘高度是相对于哪个View的键盘高度，若为nil，则等同于调用[QMUIHelper keyboardHeightWithNotification:]
 * @warning 如果view.window为空（当前View尚不可见），则会使用App默认的UIWindow来做坐标转换，可能会导致一些计算错误
 * @return 键盘在view里的可视高度
 */
+ (CGFloat)keyboardHeightWithNotification:(nullable NSNotification *)notification inView:(nullable UIView *)view DEPRECATED_MSG_ATTRIBUTE("对 iPad 浮动键盘的兼容不准确，请改为用 QMUIKeyboardManager");

/// 获取键盘显示/隐藏的动画时长，注意返回值可能为0
+ (NSTimeInterval)keyboardAnimationDurationWithNotification:(nullable NSNotification *)notification DEPRECATED_MSG_ATTRIBUTE("对 iPad 浮动键盘的兼容不准确，请改为用 QMUIKeyboardManager");

/// 获取键盘显示/隐藏的动画时间函数
+ (UIViewAnimationCurve)keyboardAnimationCurveWithNotification:(nullable NSNotification *)notification DEPRECATED_MSG_ATTRIBUTE("对 iPad 浮动键盘的兼容不准确，请改为用 QMUIKeyboardManager");

/// 获取键盘显示/隐藏的动画时间函数
+ (UIViewAnimationOptions)keyboardAnimationOptionsWithNotification:(nullable NSNotification *)notification DEPRECATED_MSG_ATTRIBUTE("对 iPad 浮动键盘的兼容不准确，请改为用 QMUIKeyboardManager");
@end


@interface QMUIHelper (AudioSession)

/**
 *  听筒和扬声器的切换
 *
 *  @param speaker   是否转为扬声器，NO则听筒
 *  @param temporary YES 则使用 -[AVAudioSession overrideOutputAudioPort:error:]，仅临时生效，音频路由发生变化（例如插拔耳机、被中断）后会失效；NO 则通过 AVAudioSessionCategoryOptionDefaultToSpeaker 修改 category 的默认输出，持续生效
 */
+ (void)redirectAudioRouteWithSpeaker:(BOOL)speaker temporary:(BOOL)temporary;

/**
 *  设置category
 *
 *  @param category 使用iOS7的category，iOS6的会自动适配
 */
+ (void)setAudioSessionCategory:(nullable NSString *)category;
@end

@interface QMUIHelper (UIGraphic)

/// 获取一像素的大小
@property(class, nonatomic, readonly) CGFloat pixelOne;

/// 判断size是否超出范围
+ (void)inspectContextSize:(CGSize)size;

/// context是否合法
+ (BOOL)inspectContextIfInvalidated:(CGContextRef)context;
@end


@interface QMUIHelper (Device)

/// 如 iPhone12,5、iPad6,8
/// @NEW_DEVICE_CHECKER
@property(class, nonatomic, readonly) NSString *deviceModel;

/// 如 iPhone 11 Pro Max、iPad Pro (12.9 inch)，如果是模拟器，会在后面带上“ Simulator”字样。
/// @NEW_DEVICE_CHECKER
@property(class, nonatomic, readonly) NSString *deviceName;

@property(class, nonatomic, readonly) BOOL isIPad;
@property(class, nonatomic, readonly) BOOL isIPod;
@property(class, nonatomic, readonly) BOOL isIPhone;
@property(class, nonatomic, readonly) BOOL isSimulator;
@property(class, nonatomic, readonly) BOOL isMac;

/// 带物理凹槽的刘海屏或者使用 Home Indicator 类型的设备
/// @NEW_DEVICE_CHECKER
@property(class, nonatomic, readonly) BOOL isNotchedScreen;

/// 将屏幕分为普通和紧凑两种，这个方法用于判断普通屏幕（也即大屏幕）。
/// @note 注意，这里普通/紧凑的标准是 QMUI 自行制定的，与系统 UITraitCollection.horizontalSizeClass/verticalSizeClass 的值无关。只要是通常意义上的“大屏幕手机”（例如 Plus 系列）都会被视为 Regular Screen。
/// @NEW_DEVICE_CHECKER
@property(class, nonatomic, readonly) BOOL isRegularScreen;

/// iPhone 16 Pro Max
@property(class, nonatomic, readonly) BOOL is69InchScreen;

/// iPhone 14 Pro Max
@property(class, nonatomic, readonly) BOOL is67InchScreenAndiPhone14Later;

/// iPhone 14 Plus / 13 Pro Max / 12 Pro Max
@property(class, nonatomic, readonly) BOOL is67InchScreen;

/// iPhone XS Max / 11 Pro Max
@property(class, nonatomic, readonly) BOOL is65InchScreen;

/// iPhone Air
@property(class, nonatomic, readonly) BOOL is65InchScreenAndAir;

/// iPhone 16 Pro
@property(class, nonatomic, readonly) BOOL is63InchScreen;

/// iPhone 12 / 12 Pro
@property(class, nonatomic, readonly) BOOL is61InchScreenAndiPhone12Later;

/// iPhone 14 Pro / 15 Pro
@property(class, nonatomic, readonly) BOOL is61InchScreenAndiPhone14ProLater;

/// iPhone XR / 11
@property(class, nonatomic, readonly) BOOL is61InchScreen;

/// iPhone X / XS / 11Pro
@property(class, nonatomic, readonly) BOOL is58InchScreen;

/// iPhone 8 Plus
@property(class, nonatomic, readonly) BOOL is55InchScreen;

/// iPhone 12 mini
@property(class, nonatomic, readonly) BOOL is54InchScreen;

/// iPhone 8
@property(class, nonatomic, readonly) BOOL is47InchScreen;

/// iPhone 5
@property(class, nonatomic, readonly) BOOL is40InchScreen;

/// iPhone 4
@property(class, nonatomic, readonly) BOOL is35InchScreen;

@property(class, nonatomic, readonly) CGSize screenSizeFor69Inch;
@property(class, nonatomic, readonly) CGSize screenSizeFor67InchAndiPhone14Later;
@property(class, nonatomic, readonly) CGSize screenSizeFor67Inch;
@property(class, nonatomic, readonly) CGSize screenSizeFor65Inch;
@property(class, nonatomic, readonly) CGSize screenSizeFor65InchAndAir;
@property(class, nonatomic, readonly) CGSize screenSizeFor63Inch;
@property(class, nonatomic, readonly) CGSize screenSizeFor61InchAndiPhone14ProLater;
@property(class, nonatomic, readonly) CGSize screenSizeFor61InchAndiPhone12Later;
@property(class, nonatomic, readonly) CGSize screenSizeFor61Inch;
@property(class, nonatomic, readonly) CGSize screenSizeFor58Inch;
@property(class, nonatomic, readonly) CGSize screenSizeFor55Inch;
@property(class, nonatomic, readonly) CGSize screenSizeFor54Inch;
@property(class, nonatomic, readonly) CGSize screenSizeFor47Inch;
@property(class, nonatomic, readonly) CGSize screenSizeFor40Inch;
@property(class, nonatomic, readonly) CGSize screenSizeFor35Inch;

@property(class, nonatomic, readonly) CGFloat preferredLayoutAsSimilarScreenWidthForIPad;

/// 用于获取 isNotchedScreen 设备的 insets，注意对于无 Home 键的新款 iPad 而言，它不一定有物理凹槽，但因为使用了 Home Indicator，所以它的 safeAreaInsets 也是非0。
/// @NEW_DEVICE_CHECKER
@property(class, nonatomic, readonly) UIEdgeInsets safeAreaInsetsForDeviceWithNotch;

/// 判断当前设备是否高性能设备，只会判断一次，以后都直接读取结果，所以没有性能问题
@property(class, nonatomic, readonly) BOOL isHighPerformanceDevice;

/// 系统设置里是否开启了“放大显示-试图-放大”，支持放大模式的 iPhone 设备可在官方文档中查询 https://support.apple.com/zh-cn/guide/iphone/iphd6804774e/ios
/// @NEW_DEVICE_CHECKER
@property(class, nonatomic, readonly) BOOL isZoomedMode;

/// 当前设备是否拥有灵动岛
/// @NEW_DEVICE_CHECKER
@property(class, nonatomic, readonly) BOOL isDynamicIslandDevice;

/// 当前设备是否为折叠屏设备（例如 iPhone Duo），也即拥有内外两块屏幕、屏幕尺寸会随开合而实时变化的设备。
/// @warning 这个属性只表达“硬件是否可折叠”，不代表当前正在使用哪块屏幕、也不代表当前是否处于半折状态，因此不要用它来做布局决策。布局请使用 -[UIView reservedRegionsOfKind:]（iOS 27.1，获取折痕/摄像头区域）、traitCollection 的 sizeClass、以及 view/scene 的 bounds。
/// @NEW_DEVICE_CHECKER
@property(class, nonatomic, readonly) BOOL isFoldableDevice;

/**
 在 iPad 分屏模式下可获得实际运行区域的窗口大小，如需适配 iPad 分屏，建议用这个方法来代替 [UIScreen mainScreen].bounds.size
 @return 应用运行的窗口大小
 */
@property(class, nonatomic, readonly) CGSize applicationSize;

/**
 静态的状态栏高度，在状态栏不可见时也会根据机型返回状态栏的固定高度
 @NEW_DEVICE_CHECKER
 */
@property(class, nonatomic, readonly) CGFloat statusBarHeightConstant;

/**
 静态的导航栏高度，在导航栏不可见时也会根据机型返回导航栏的固定高度
 @NEW_DEVICE_CHECKER
 */
@property(class, nonatomic, readonly) CGFloat navigationBarMaxYConstant;

/**
 当前 App 是否启用了 iOS 26 的液态玻璃特性。
 默认实现读取 Info.plist 的 UIDesignRequiresCompatibility，若业务有自己的判定口径，请通过 qmui_liquidGlassEnabledProvider 注入。
 */
@property(class, nonatomic, readonly) BOOL liquidGlassEnabled;

/**
 由业务注入 liquidGlassEnabled 的判定逻辑，设为 nil 则回退到 QMUI 的默认实现。

 新旧外观除了由 Info.plist 的 UIDesignRequiresCompatibility 决定外，业务也可能通过其他方式在运行时切换，此时默认的判定口径不再成立，需要由业务告知 QMUI 真实状态。

 @warning 这个 block 会在每次读取 liquidGlassEnabled 时调用，不会缓存结果，请保证实现足够轻量。
          不缓存是有意为之：业务的注入时机可能晚于 QMUI 内部某些读取点（例如 +load 期间安装 hook），一旦缓存就会把注入前的错误值永久固化。
 */
@property(class, nonatomic, copy, nullable) BOOL (^qmui_liquidGlassEnabledProvider)(void);

@end

@interface QMUIHelper (UIApplication)

/**
 * 把App的主要window置灰，用于浮层弹出时，请注意要在适当时机调用`resetDimmedApplicationWindow`恢复到正常状态
 */
+ (void)dimmedApplicationWindow;

/**
 * 恢复对App的主要window的置灰操作，与`dimmedApplicationWindow`成对调用
 */
+ (void)resetDimmedApplicationWindow;

/**
 在非 UIApplicationStateActive 的时机去设置 UIAppearance 可能引发第三方输入法 crash，因此提供这个方法判断当前是否可以更新 UIAppearance。
 详情请见 https://github.com/Tencent/QMUI_iOS/issues/1281
 */
@property(class, nonatomic, assign, readonly) BOOL canUpdateAppearance;

@end

@interface QMUIHelper (UIScene)

/// 当前 App 最合适的 windowScene：优先 foregroundActive，其次 foregroundInactive，最后取第一个 UIWindowScene。
/// 单 scene 下与 UIApplication.sharedApplication.delegate.window 所在的 scene 一致，多 scene 支持时只需修改这里的选择策略。
/// @note 在 application:didFinishLaunchingWithOptions: 阶段 scene 尚未连接，此时可能为 nil。
@property(class, nonatomic, readonly, nullable) UIWindowScene *qmui_activeWindowScene;

/// 等价于 qmui_activeWindowScene.keyWindow，用于替代已废弃的 UIApplication.keyWindow
@property(class, nonatomic, readonly, nullable) UIWindow *qmui_keyWindow;

/// 所有已连接的 UIWindowScene 的 windows 合集，用于替代已废弃的 UIApplication.windows
@property(class, nonatomic, readonly) NSArray<UIWindow *> *qmui_allWindows;

/// 当前界面方向，取自 qmui_activeWindowScene.interfaceOrientation，用于替代已废弃的 UIApplication.statusBarOrientation。
/// scene 尚未连接时回退到 UIDevice.orientation 对应的界面方向。
@property(class, nonatomic, readonly) UIInterfaceOrientation qmui_interfaceOrientation;

/// 当前状态栏高度，取自 qmui_activeWindowScene.statusBarManager，用于替代已废弃的 UIApplication.statusBarFrame。
/// 状态栏不可见或 scene 尚未连接时返回 0。
@property(class, nonatomic, readonly) CGFloat qmui_statusBarHeight;

/**
 获取 iPhone Duo 系统竖栏中「按钮列」的矩形，window 坐标系。

 背景：iOS 27.1 起，iPhone Duo 外屏（以及内屏横屏、Split View 等场景）下，系统会把导航栏按钮、工具栏、TabBar
 从顶部 / 底部挪到屏幕侧边，排成一列竖栏。竖栏所在的那一侧不固定：外屏竖屏在右侧，摄像头转到左上的横屏在左侧。
 竖栏由两段组成：摄像头那一端是系统占用区（摄像头 + 竖排状态栏，见 qmui_verticalBarSystemOccupiedRectInWindow:），
 紧挨着它的才是放 App 栏按钮 / Tab 按钮的「按钮列」，本方法返回的就是这一段。摄像头通常在上方，但设备旋转后也可能在下方。

 用途：让业务自定义的控件与系统竖栏按钮对齐（例如在竖栏里补一个自绘按钮、做引导气泡指向某个栏按钮），
 或在调试时把竖栏的位置画出来。如果只是想让内容避开竖栏，直接约束到 safeAreaLayoutGuide 即可，不需要用本方法。

 计算方式：
 - 左右：由 -[UIView edgeInsetsForLayoutRegion:] + layoutRegionForBarOnDirectionalEdge:extent: 计算，
   列中心线距竖栏所在一侧的屏幕边缘固定 48pt，列宽固定为 48pt（与系统栏按钮外框一致）；
 - 靠摄像头的一端：紧挨系统占用区；
 - 远离摄像头的一端：系统没有可用的 API（竖栏场景下 safeAreaInsets.bottom 被算成整个 view 的高度），用实测值「距 window 边缘 24pt」。

 iPhone Duo 外屏实测（iPhone19,4 / iOS 27.1，window 为全屏）：
 - 竖屏（竖栏在右，摄像头在右上）：{394, 170, 48, 484}
 - 横屏（竖栏在左，摄像头在左上）：{24, 82, 48, 360}
 - 横屏（竖栏在右，摄像头在右下）：{606, 24, 48, 360}

 何时获取（监听方式）：
 系统没有竖栏区域变化的回调，旋转、内外屏切换、内屏横竖屏切换时，竖栏方向和区域会分几步更新完。实测结论：
 - 在页面 UIViewController 的 viewDidLayoutSubviews 里重新获取即可，区域更新完之后系统总会再触发一次布局，不会漏；
 - 不需要也不建议监听 systemTraitsAffectingVerticalBarEdge、viewSafeAreaInsetsDidChange、viewWillTransitionToSize:，
   它们到来时区域可能还是旧值（例如外屏横屏转回竖屏时，trait 回调里系统占用区的高度仍是横屏的 82）；
 - 不要缓存结果，每次布局都重新获取。切换过程中会出现短暂的过渡值（例如先返回 CGRectNull），随后的布局会纠正；
 - viewDidLayoutSubviews 调用很频繁（如列表滚动），可以和上次结果比较，不同时再更新自己的控件；
 - 在 viewDidLayoutSubviews 里更新控件时，避免 bringSubviewToFront: 这类改变子 view 顺序的操作，否则会再次触发布局，形成死循环。
   需要盖在其他内容之上时，可在添加时设置一次 layer.zPosition。
 示例：
 @code
 - (void)viewDidLayoutSubviews {
     [super viewDidLayoutSubviews];
     CGRect rect = [QMUIHelper qmui_verticalBarColumnRectInWindow:self.view.window];
     self.myView.hidden = CGRectIsNull(rect);
     if (!self.myView.hidden) {
         self.myView.frame = [self.view convertRect:rect fromView:nil];
     }
 }
 @endcode

 @param window 页面所在的 window，一般传 self.view.window。全屏时 window 坐标即屏幕坐标；Split View 等场景下 window 比屏幕小，
               结果仍是 window 坐标。需要放到某个 view 中使用时，用 [view convertRect:rect fromView:nil] 转换。
 @return 按钮列在 window 坐标系中的矩形。以下情况返回 CGRectNull：iOS 27.1 以下、当前不使用竖栏（verticalBarEdge 为
         Unspecified，例如非折叠屏设备、Duo 内屏竖屏）、window 为 nil、计算结果宽或高不大于 0。
 */
+ (CGRect)qmui_verticalBarColumnRectInWindow:(nullable UIWindow *)window;

/**
 获取 iPhone Duo 系统竖栏中「被系统占用」的区域，即摄像头和竖排状态栏（时间、Wi‑Fi、电量）所在的那一块，window 坐标系。

 这块区域由系统在 App 进程之外绘制，App 的视图层级里找不到对应的 view，只能通过 reserved region 获取。
 它位于竖栏靠摄像头的一端，与 qmui_verticalBarColumnRectInWindow: 返回的按钮列首尾相接。

 用途：自定义控件需要避开摄像头和状态栏时（例如贴边放置的悬浮按钮、全屏内容中的关闭按钮），用它判断是否会被遮挡。

 计算方式：取 -[UIView reservedRegionsOfKind:occlusionRegionKind] 中 active、且贴着竖栏所在一侧屏幕边缘的区域，求并集。
 不直接对所有遮挡区域求并集，是为了排除内屏 FaceTime 摄像头工作时报告的那一块（它不在竖栏里）。

 iPhone Duo 外屏实测（iPhone19,4 / iOS 27.1，window 为全屏）：
 - 竖屏（竖栏在右）：{382, 0, 84, 170}，包含摄像头和竖排状态栏；
 - 横屏（竖栏在左，摄像头在左上）：{0, 0, 84, 82}，横屏时状态栏隐藏，只剩摄像头；
 - 横屏（竖栏在右，摄像头在右下）：{594, 384, 84, 82}。

 何时获取（监听方式）：与 qmui_verticalBarColumnRectInWindow: 相同，在页面 UIViewController 的 viewDidLayoutSubviews 里
 重新获取即可，不需要监听 trait / safeAreaInsets / 转场回调。这块区域通常是竖栏里最晚更新的，在那些回调里取到的往往还是旧值，
 而区域更新后系统总会再触发一次布局。详细注意事项和示例见 qmui_verticalBarColumnRectInWindow:。

 @param window 页面所在的 window，一般传 self.view.window。坐标系说明同 qmui_verticalBarColumnRectInWindow:。
 @return 系统占用区在 window 坐标系中的矩形。iOS 27.1 以下、当前不使用竖栏、window 为 nil，或没有贴边的遮挡区域时返回 CGRectNull。
 */
+ (CGRect)qmui_verticalBarSystemOccupiedRectInWindow:(nullable UIWindow *)window;

/**
 获取底部浮层（例如 QMUISheetPresentation）在指定 window 下的宽度上限，调用方自行与容器宽度取 MIN。

 非折叠屏设备（含 iPad、普通 iPhone）恒为 568，与历史口径一致。
 折叠屏设备（iPhone Duo）只有「横屏且独占整块屏幕」时才限宽 568，其余情况铺满窗口宽度（返回 CGFLOAT_MAX）：
 - 竖屏（外屏 466 宽、内屏 669 宽）：窗口本来就窄，限宽没有意义，铺满才符合手机上的单手操作习惯；
 - 横屏但与另一个 App 并排、当前 App 只占半个屏幕（内屏约 475 宽）：同上，铺满；
 - 横屏且独占整块屏幕（外屏 678 宽、内屏 951 宽）：限宽 568，避免内容被拉得过长。
 半折叠状态下窗口几何与内屏一致，按内屏处理即可，不需要额外判断。

 iPhone Duo 实测窗口尺寸（iPhone19,4 / iOS 27.1，独占全屏）：外屏 466×678（竖）/ 678×466（横），内屏 669×951（竖）/ 951×669（横）。

 @param window 浮层所在的 window，一般传 self.view.window，取不到时可传 keyWindow（浮层 window 与 keyWindow 都是全屏，口径等价）。
               传 nil 时按非折叠屏设备处理。
 @return 宽度上限，不限宽时返回 CGFLOAT_MAX。
 */
+ (CGFloat)qmui_bottomSheetMaximumWidthInWindow:(nullable UIWindow *)window;

@end

@interface QMUIHelper (Animation)

/**
 在 animationBlock 里的操作完成之后会调用 completionBlock，常用于一些不提供 completionBlock 的系统动画操作。

 @param animationBlock 要进行的带动画的操作
 @param completionBlock 操作完成后的回调
 @note 注意 UIScrollView 系列的滚动无法使用这个方法。
 */
+ (void)executeAnimationBlock:(nonnull __attribute__((noescape)) void (^)(void))animationBlock completionBlock:(nullable __attribute__((noescape)) void (^)(void))completionBlock;

@end

@interface QMUIHelper (Text)

/**
 该方法计算一个 baselineOffset，使得指定字体的文本在指定高度里能达到视觉上的垂直居中（系统默认是底对齐）。
 @param height 单行文本占据的高度，通常可传入文本的 lineHeight 或者 UILabel 的 height。
 @param font 当前文本的字体。
 @return 可使文本垂直居中的 baselineOffset 偏移值，正值往上，负值往下。注意如果某段 NSAttributedString 通过 NSParagraphStyle 指定了行高，则负值的 baselineOffset 对其无效。
 */
+ (CGFloat)baselineOffsetWhenVerticalAlignCenterInHeight:(CGFloat)height withFont:(UIFont *)font;
@end

NS_ASSUME_NONNULL_END
