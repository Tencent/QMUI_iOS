/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  QMUINavigationButton.h
//  QMUIKit
//
//  Created by QMUI Team on 2018/4/9.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSUInteger, QMUINavigationButtonType) {
    QMUINavigationButtonTypeNormal,         // 普通导航栏文字按钮
    QMUINavigationButtonTypeBold,           // 导航栏加粗按钮
    QMUINavigationButtonTypeImage,          // 图标按钮
    
    /**
     *  外观模仿系统返回按钮（箭头图片 + 可选的文字）的按钮。
     *
     *  适用于自绘导航栏等没有 UINavigationBar 的场景，此时它就是一个普通的 UIButton，
     *  例如 QMUIImagePickerPreviewViewController 的顶部工具栏就是这么用的。
     *
     *  @warning 不要再把它作为 leftBarButtonItem 的 customView 来替换系统返回按钮，
     *  相关的便捷方法 qmui_backItemWithTarget:action: 已废弃，原因详见其注释。
     */
    QMUINavigationButtonTypeBack
};

/**
 *  QMUINavigationButton 有两部分组成：
 *  一部分是 UIBarButtonItem (QMUINavigationButton)，提供比系统更便捷的类方法来快速初始化一个 UIBarButtonItem，推荐首选这种方式（原则是能用系统的尽量用系统的，不满足才用自定义的）。
 *  另一部分就是 QMUINavigationButton，会提供一个按钮，作为 customView 给 UIBarButtonItem 使用。
 *  对于第二种按钮，会尽量保证样式、布局看起来都和系统的 UIBarButtonItem 一致，所以内部做了许多 iOS 版本兼容的微调。
 *
 *  @warning customView 方案天然会丢失系统 bar item 的一部分能力（长按菜单、转场动画、
 *  液态玻璃共享背景等），并且为了对齐还需要 hook 私有类，
 *  因此仅在系统 API 确实无法满足时才使用，尤其不建议用来替换系统返回按钮。
 */
@interface QMUINavigationButton : UIButton

/**
 *  获取当前按钮的`QMUINavigationButtonType`
 */
@property(nonatomic, assign, readonly) QMUINavigationButtonType type;

/**
 * UIBarButtonItem 默认都是跟随 tintColor 的，所以这里声明是否让图片也是用 AlwaysTemplate 模式
 * 默认为 YES
 */
@property(nonatomic, assign) BOOL adjustsImageTintColorAutomatically;

/**
 *  导航栏按钮的初始化函数，指定的初始化方法
 *  @param type 按钮类型
 *  @param title 按钮的title
 */
- (instancetype)initWithType:(QMUINavigationButtonType)type title:(nullable NSString *)title;

/**
 *  导航栏按钮的初始化函数
 *  @param type 按钮类型
 */
- (instancetype)initWithType:(QMUINavigationButtonType)type;

/**
 *  导航栏按钮的初始化函数
 *  @param image 按钮的image
 */
- (instancetype)initWithImage:(nullable UIImage *)image;

@end

@interface UIBarButtonItem (QMUINavigationButton)

+ (instancetype)qmui_itemWithButton:(QMUINavigationButton *)button target:(nullable id)target action:(nullable SEL)action;
+ (instancetype)qmui_itemWithImage:(UIImage *)image target:(nullable id)target action:(nullable SEL)action;
+ (instancetype)qmui_itemWithTitle:(NSString *)title target:(nullable id)target action:(nullable SEL)action;
+ (instancetype)qmui_itemWithBoldTitle:(NSString *)title target:(nullable id)target action:(nullable SEL)action;
/**
 *  返回一个用 QMUINavigationButton 作为 customView 的自定义返回按钮，文字由 title 指定。
 *
 *  @warning 已废弃，原因与替代方案详见 qmui_backItemWithTarget:action: 的注释。
 */
+ (instancetype)qmui_backItemWithTitle:(nullable NSString *)title target:(nullable id)target action:(nullable SEL)action DEPRECATED_MSG_ATTRIBUTE("customView 返回按钮会丢失长按菜单、手势返回等系统能力，且对齐依赖私有 API，请改为使用系统返回按钮并实现 shouldPopViewControllerByBackButtonOrPopGesture: 来拦截返回事件");

/**
 *  返回一个用 QMUINavigationButton 作为 customView 的自定义返回按钮，该返回按钮的文字由配置表 NeedsBackBarButtonItemTitle 和 target 的值决定，如果 NeedsBackBarButtonItemTitle 为 NO，则返回按钮不显示文字，若为 YES，则默认文字为“返回”，但如果 target 为 UIViewController 则会自动获取上一个界面的 title 作为当前返回按钮的文字。
 *
 *  @warning 已废弃。如果只是想在点击返回按钮时执行自定义逻辑（而不是展示自定义内容），
 *  请继续使用系统返回按钮，并实现 UINavigationControllerBackButtonHandlerProtocol 的
 *  shouldPopViewControllerByBackButtonOrPopGesture:（声明在 UINavigationController+QMUI.h）。
 *  在那个方法里执行完自定义逻辑后返回 NO，即可阻止系统 pop，效果等同于替换返回按钮的点击事件，
 *  并且对手势返回同样生效。
 *
 *  替换成 customView 返回按钮会丢失以下系统能力：
 *  1. 长按返回按钮弹出的历史界面菜单。
 *  2. 边缘手势返回会失效，需要额外实现 forceEnableInteractivePopGestureRecognizer 返回 YES 才能恢复。
 *  3. 转场动画中箭头与文字分离的动效。
 *  4. 返回按钮文字与上一级界面 title 的自动联动。
 *  5. iOS 26 及以上液态玻璃下 bar item 的共享背景效果。
 *
 *  另外，iPhone 折叠屏展开后的竖向栏（vertical bar）默认只显示系统按钮，customView 类型的 bar item
 *  会一直留在顶部导航栏。QMUI 已在内部为返回按钮设置 axisBehavior 为
 *  UIBarButtonItemAxisBehaviorVerticalPreferred（iOS 27.1 起），使其能跟随系统按钮进入竖栏，
 *  但竖栏里每个 item 的槽位只有 48x48，带文字的返回按钮宽度会超出槽位，建议该场景下
 *  把配置表 NeedsBackBarButtonItemTitle 关掉、只显示箭头。
 *
 *  此外，为了让 customView 的位置与系统返回按钮对齐，QMUI 内部需要 hook 私有类
 *  _UINavigationBarContentView 的 directionalLayoutMargins，这部分实现存在随 iOS 版本失效的风险。
 *
 *  如果确实需要在返回按钮上展示系统不支持的内容（例如未读数圆点、图文复合排版，因为系统的
 *  navigationItem.backBarButtonItem 只有 title 会生效，customView 与 target-action 都会被忽略），
 *  请改为自行用 QMUINavigationButton 创建按钮并包装成 UIBarButtonItem，同时自行处理上述各项差异。
 */
+ (instancetype)qmui_backItemWithTarget:(nullable id)target action:(nullable SEL)action DEPRECATED_MSG_ATTRIBUTE("customView 返回按钮会丢失长按菜单、手势返回等系统能力，且对齐依赖私有 API，请改为使用系统返回按钮并实现 shouldPopViewControllerByBackButtonOrPopGesture: 来拦截返回事件");

/// 返回一个以“×”为图片的关闭按钮，“x”的图片使用配置表 NavBarCloseButtonImage 设置
+ (instancetype)qmui_closeItemWithTarget:(nullable id)target action:(nullable SEL)action;

+ (instancetype)qmui_fixedSpaceItemWithWidth:(CGFloat)width;
+ (instancetype)qmui_flexibleSpaceItem;
@end

NS_ASSUME_NONNULL_END
