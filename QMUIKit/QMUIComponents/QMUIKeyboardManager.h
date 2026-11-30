/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  QMUIKeyboardManager.h
//  qmui
//
//  Created by QMUI Team on 2017/3/23.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@protocol QMUIKeyboardManagerDelegate;
@class QMUIKeyboardUserInfo;

/**
 *  `QMUIKeyboardManager` 提供了方便、稳定的管理键盘事件的方案，使用的场景是需要跟随键盘的显示或者隐藏来更改界面的 UI，例如输入框跟随在键盘的顶部。
 *  由于键盘通知是整个 App 全局的，所以经常会遇到 A 的键盘监听回调里接收到 B 的键盘事件，这样的情况往往不是我们想要的，即使可以通过判断当前的 firstResponder 来区分，但还是不能完美的解决问题或者有时候解决起来非常麻烦。`QMUIKeyboardManager` 通过 `delegateEnabled` 和 `targetResponder` 等属性来方便地控制 firstResponder，从而可以实现某个键盘监听回调方法只响应某个 UIResponder 或者某几个 UIResponder 触发的键盘通知。
 *  另外系统的“设置→辅助功能→动态效果→减弱动态效果→首选交叉淡出过渡效果”会改变系统键盘的动画，QMUIKeyboardManager 也兼容了这种情况，如果业务自己处理，很容易会遗漏。
 *  
 *  使用方式：
 *  1. 使用 initWithDelegate: 方法初始化
 *  2. 通过 addTargetResponder: 的方式将要监听的输入框添加进来
 *  3. 在 delegate 方法里（一般用 keyboardWillChangeFrameWithUserInfo:）处理键盘位置变化时的布局
 *
 *  另外 QMUIKeyboardManager 同时集成在了 UITextField(QMUI) 和 UITextView(QMUI) 里，具体请查看对应文件。
 *  @see UITextField(QMUI)
 *  @see UITextView(QMUI)
 */
@interface QMUIKeyboardManager : NSObject

/**
 *  指定初始化方法，以 delegate 的方式将键盘事件传递给监听者
 */
- (instancetype)initWithDelegate:(id<QMUIKeyboardManagerDelegate>)delegate NS_DESIGNATED_INITIALIZER;

/**
 *  获取当前的 delegate
 */
@property(nonatomic, weak, readonly) id<QMUIKeyboardManagerDelegate> delegate;

/**
 *  是否允许触发delegate的回调，常见的场景例如在 UIViewController viewWillAppear: 里打开，在 viewWillDisappear: 里关闭，从而避免在键盘升起的状态下手势返回时界面布局会跟着键盘往下移动。
 *  默认为 YES。
 */
@property(nonatomic, assign) BOOL delegateEnabled;

/**
 *  是否忽视 `applicationState` 状态的影响。默认为 NO，也即只有 `UIApplicationStateActive` 才会响应通知，如果设置为 YES，则任何 state 都会响应通知。
 */
@property(nonatomic, assign) BOOL ignoreApplicationState UI_APPEARANCE_SELECTOR;

+ (instancetype)appearance;

/**
 *  添加触发键盘事件的 UIResponder，一般是 UITextView 或者 UITextField ，不添加 targetResponder 的话，则默认接受任何 UIResponder 产生的键盘通知。
 *  添加成功将会返回YES，否则返回NO。
 */
- (BOOL)addTargetResponder:(UIResponder *)targetResponder;

/**
 *  获取当前所有的 target UIResponder，若不存在则返回 nil
 */
- (nullable NSArray<UIResponder *> *)allTargetResponders;

/**
 *  移除 targetResponder 跟 keyboardManager 的关系，如果成功会返回 YES
 */
- (BOOL)removeTargetResponder:(UIResponder *)targetResponder;

/**
 *  将键盘 rect（系统的键盘坐标是基于屏幕坐标系） 转换到指定 view/window 所在的坐标系。
 *  @note 由于计算过程不考虑是否与 view.bounds 重叠/相交，所以返回的 rect 可能溢出到 view 之外。
 *  @param rect 键盘的 rect，一般从 keyboardUserInfo.endFrame 获取。
 *  @param view 指定的 view 或 window，如果传 nil 则返回参数 rect 的值。
 */
+ (CGRect)convertKeyboardRect:(CGRect)rect toView:(nullable UIView *)view;

/**
 *  键盘面板的私有view，如果是 local keyboard 则可以拿到真正的 view 引用，如果非 local keyboard（其他 App 升起的键盘）则只能拿到与键盘位置相同的虚拟占位的 view。
 *  @note 直接获取该 view 的 frame 是无意义的，应该使用 `keyboardRectInScreenCoordinates` 。
 */
@property(class, nonatomic, strong, readonly, nullable) UIView *keyboardView;

/**
 *  是否有键盘在显示。
 *  即便是在键盘的 delegate 里要判断键盘是否可见，也建议用本方法，而非用 -[QMUIKeyboardUserInfo heightInView:]，后者专用于布局，所以在 iPad 浮动键盘情况下也可能返回0，或者在 App 处于台前调度模式下（此时键盘不一定和 App 窗口有布局重叠区域）无法得到合法高度，所以无法用于判断是否可见。
 */
@property(class, nonatomic, assign, readonly, getter=isKeyboardVisible) BOOL keyboardVisible;

/// 是否浮动键盘（若当前键盘不可见则返回 NO）
@property(class, nonatomic, assign, readonly, getter=isFloatingKeyboard) BOOL floatingKeyboard;

/**
 *  在屏幕坐标系内的键盘 rect，如果当前键盘不可见则返回 CGRectZero
 *  @note 在 heightInView: 里，浮动键盘的高度永远为0，但通过这个属性得到的尺寸是真实的键盘尺寸。
 */
@property(class, nonatomic, assign, readonly) CGRect keyboardRectInScreenCoordinates;

/**
 *  获取当前键盘在view上的可见高度，也就是键盘和view重叠的高度。如果view=nil，则直接返回键盘的实际高度。
 *  如果当前是 iPad 浮动键盘，则返回 view.safeAreaInsets.bottom。
 */
+ (CGFloat)heightInView:(UIView *)view;

@end


@interface QMUIKeyboardUserInfo : NSObject

/**
 *  所在的KeyboardManager
 */
@property(nonatomic, weak, readonly) QMUIKeyboardManager *keyboardManager;

/**
 *  当前键盘的notification
 */
@property(nonatomic, strong, readonly) NSNotification *notification;

/**
 *  触发键盘事件的UIResponder，注意这里的 `targetResponder` 不一定是通过 `addTargetResponder:` 添加的 UIResponder，而是当前触发键盘事件的 UIResponder。
 */
@property(nonatomic, weak, readonly) UIResponder *targetResponder;

/**
 如果当前 targetResponder 是个输入框（UITextInput），则可通过这个属性得知当前是否为第三方输入法
 */
@property(nonatomic, assign) BOOL isExtensionInput;

/**
 *  获取当前键盘在view上的可见高度，也就是键盘和view重叠的高度。如果view=nil，则直接返回键盘的实际高度。
 *  如果当前是 iPad 浮动键盘，则返回 view.safeAreaInsets.bottom。
 */
- (CGFloat)heightInView:(nullable UIView *)view;

/**
 *  获取键盘beginFrame
 */
@property(nonatomic, assign, readonly) CGRect beginFrame;

/**
 *  获取键盘endFrame
 */
@property(nonatomic, assign, readonly) CGRect endFrame;

/**
 *  获取键盘出现动画的duration，对于第三方键盘，这个值有可能为0
 */
@property(nonatomic, assign, readonly) NSTimeInterval animationDuration;

/**
 *  获取键盘动画的Curve参数
 */
@property(nonatomic, assign, readonly) UIViewAnimationCurve animationCurve;

/**
 *  获取键盘动画的Options参数
 */
@property(nonatomic, assign, readonly) UIViewAnimationOptions animationOptions;

/**
 一般在 keyboardWillChangeFrame 事件里用，会自动判断当前键盘是要显示还是要隐藏（兼容外接键盘、浮动键盘等特殊情况），业务只需分别将 show/hide 时要做的事情放在 block 里即可。
 @param view 计算键盘高度时使用的 view，一般传当前的 UIViewController.view
 @param animated 是否要对 showBlock、hideBlock 自动应用动画
 @param showBlock 业务在键盘显示时要做的事情，其中参数 aKeyboardHeight 是键盘与 view 真正重叠的区域的高度，如果是浮动键盘则固定为0
 @param hideBlock 业务在键盘隐藏时要做的事情，其中参数 aKeyboardHeight 是键盘与 view 真正重叠的区域的高度，如果是浮动键盘则固定为0
 */
- (void)performInView:(__kindof UIView *)view
             animated:(BOOL)animated
            showBlock:(void (^)(__kindof UIView *aView, QMUIKeyboardUserInfo *aUserInfo, CGFloat aKeyboardHeight))showBlock
            hideBlock:(void (^)(__kindof UIView *aView, QMUIKeyboardUserInfo *aUserInfo, CGFloat aKeyboardHeight))hideBlock;

@end


/**
 *  `QMUIKeyboardManagerDelegate`里面的方法是对应系统键盘通知的回调方法，具体请看delegate名字，`QMUIKeyboardUserInfo`是对系统的userInfo做了一个封装，可以方便的获取userInfo的属性值。
 */
@protocol QMUIKeyboardManagerDelegate <NSObject>

@optional

/**
 *  键盘即将显示
 */
- (void)keyboardWillShowWithUserInfo:(QMUIKeyboardUserInfo *)keyboardUserInfo;

/**
 *  键盘即将隐藏
 */
- (void)keyboardWillHideWithUserInfo:(QMUIKeyboardUserInfo *)keyboardUserInfo;

/**
 *  键盘frame即将发生变化。
 *  对于 iPad 浮动键盘场景在显示完成后拖动过程中而言，系统的 willChange 里的 endFrame 为空，QMUI 这个方法里会做保护，用 beginFrame 来代替 endFrame。只有 didChange 里拿到的 endFrame 才是准确的。
 */
- (void)keyboardWillChangeFrameWithUserInfo:(QMUIKeyboardUserInfo *)keyboardUserInfo;

/**
 *  键盘已经显示
 */
- (void)keyboardDidShowWithUserInfo:(QMUIKeyboardUserInfo *)keyboardUserInfo;

/**
 *  键盘已经隐藏
 */
- (void)keyboardDidHideWithUserInfo:(QMUIKeyboardUserInfo *)keyboardUserInfo;

/**
 *  键盘frame已经发生变化。
 */
- (void)keyboardDidChangeFrameWithUserInfo:(QMUIKeyboardUserInfo *)keyboardUserInfo;

@end

@interface UIResponder (QMUIKeyboardManager)<QMUIKeyboardManagerDelegate>
@property(nonatomic, strong, readonly, nullable) QMUIKeyboardManager *qmui_keyboardManager;
@property(nonatomic, copy, nullable) void (^qmui_keyboardWillShowNotificationBlock)(QMUIKeyboardUserInfo *keyboardUserInfo);
@property(nonatomic, copy, nullable) void (^qmui_keyboardDidShowNotificationBlock)(QMUIKeyboardUserInfo *keyboardUserInfo);
@property(nonatomic, copy, nullable) void (^qmui_keyboardWillHideNotificationBlock)(QMUIKeyboardUserInfo *keyboardUserInfo);
@property(nonatomic, copy, nullable) void (^qmui_keyboardDidHideNotificationBlock)(QMUIKeyboardUserInfo *keyboardUserInfo);
@property(nonatomic, copy, nullable) void (^qmui_keyboardWillChangeFrameNotificationBlock)(QMUIKeyboardUserInfo *keyboardUserInfo);
@property(nonatomic, copy, nullable) void (^qmui_keyboardDidChangeFrameNotificationBlock)(QMUIKeyboardUserInfo *keyboardUserInfo);
@end

/**
 对于 UIViewController 优先推荐用以下两个 block，而不是自己构造一个 QMUIKeyboardManager 对象。
 好处是能自动处理：
 1. 避免进入界面就默认升起键盘时可能产生的界面抖动
 2. 键盘显示时手势返回，过程中会看到键盘固定不动但界面布局在往下掉
 3. 自动屏蔽界面显示/隐藏时的键盘事件的动画，只有在界面正在显示时的键盘事件才有动画
 4. 自动获取与当前界面 self.view 重叠的键盘区域的高度
 */
@interface UIViewController (QMUIKeyboardManager)

/// 在键盘事件里更新，便于业务 vc 在其他方法里访问当前键盘的显隐状态。会先被赋值，然后才调用 qmui_keyboardShowAnimationBlock、qmui_keyboardHideAnimationBlock。
/// @note 要使用了 qmui_keyboardShowAnimationBlock 或 qmui_keyboardHideAnimationBlock 后才有意义。
@property(nonatomic, assign, readonly) BOOL qmui_keyboardVisible;

/// 在键盘事件里更新，便于业务 vc 在其他方法里访问当前键盘的高度。会先被赋值，然后才调用 qmui_keyboardShowAnimationBlock、qmui_keyboardHideAnimationBlock。
/// @note 要使用了 qmui_keyboardShowAnimationBlock 或 qmui_keyboardHideAnimationBlock 后才有意义。
@property(nonatomic, assign, readonly) CGFloat qmui_keyboardHeightInView;

@property(nonatomic, copy, nullable) void (^qmui_keyboardShowAnimationBlock)(__kindof UIView *aView, QMUIKeyboardUserInfo *aUserInfo, CGFloat aKeyboardHeight);
@property(nonatomic, copy, nullable) void (^qmui_keyboardHideAnimationBlock)(__kindof UIView *aView, QMUIKeyboardUserInfo *aUserInfo, CGFloat aKeyboardHeight);
@end

NS_ASSUME_NONNULL_END
