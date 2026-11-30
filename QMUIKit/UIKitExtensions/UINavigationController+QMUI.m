/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  UINavigationController+QMUI.m
//  qmui
//
//  Created by QMUI Team on 16/1/12.
//

#import "UINavigationController+QMUI.h"
#import "QMUICore.h"
#import "QMUILog.h"
#import "UIViewController+QMUI.h"

@interface _QMUINavigationInteractiveGestureDelegator : NSObject <UIGestureRecognizerDelegate>

@property(nonatomic, weak, readonly) UINavigationController *parentViewController;
- (instancetype)initWithParentViewController:(UINavigationController *)parentViewController;
@end

@interface UINavigationController ()

@property(nonatomic, strong) NSMutableArray<QMUINavigationActionDidChangeBlock> *qmuinc_navigationActionDidChangeBlocks;
@property(nullable, nonatomic, readwrite) UIViewController *qmui_endedTransitionTopViewController;
@property(nullable, nonatomic, weak, readonly) id<UIGestureRecognizerDelegate> qmui_interactivePopGestureRecognizerDelegate;
@property(nullable, nonatomic, strong) _QMUINavigationInteractiveGestureDelegator *qmui_interactiveGestureDelegator;
@end

@implementation UINavigationController (QMUI)

QMUISynthesizeBOOLProperty(qmui_alwaysInvokeAppearanceMethods, setQmui_alwaysInvokeAppearanceMethods)
QMUISynthesizeIdStrongProperty(qmuinc_navigationActionDidChangeBlocks, setQmuinc_navigationActionDidChangeBlocks)
QMUISynthesizeIdWeakProperty(qmui_endedTransitionTopViewController, setQmui_endedTransitionTopViewController)
QMUISynthesizeIdWeakProperty(qmui_interactivePopGestureRecognizerDelegate, setQmui_interactivePopGestureRecognizerDelegate)
QMUISynthesizeIdStrongProperty(qmui_interactiveGestureDelegator, setQmui_interactiveGestureDelegator)
#ifdef IOS26_SDK_ALLOWED
QMUISynthesizeIdWeakProperty(qmui_interactiveContentPopGestureRecognizerDelegate, setQmui_interactiveContentPopGestureRecognizerDelegate)
#endif

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        
#pragma mark - -[UINavigationController initWithNibName:bundle:]
        OverrideImplementation([UINavigationController class], @selector(initWithNibName:bundle:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^UINavigationController *(UINavigationController *selfObject, NSString *firstArgv, NSBundle *secondArgv) {
                
                // call super
                UINavigationController *(*originSelectorIMP)(id, SEL, NSString *, NSBundle *);
                originSelectorIMP = (UINavigationController *(*)(id, SEL, NSString *, NSBundle *))originalIMPProvider();
                UINavigationController *result = originSelectorIMP(selfObject, originCMD, firstArgv, secondArgv);
                
                [selfObject qmui_didInitialize];
                
                return result;
            };
        });
        
#pragma mark - -[UINavigationController initWithCoder:]
        OverrideImplementation([UINavigationController class], @selector(initWithCoder:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^UINavigationController *(UINavigationController *selfObject, NSCoder *firstArgv) {
                
                // call super
                UINavigationController *(*originSelectorIMP)(id, SEL, NSCoder *);
                originSelectorIMP = (UINavigationController *(*)(id, SEL, NSCoder *))originalIMPProvider();
                UINavigationController *result = originSelectorIMP(selfObject, originCMD, firstArgv);
                
                [selfObject qmui_didInitialize];
                
                return result;
            };
        });
        
#pragma mark - -[UINavigationController initWithNavigationBarClass:toolbarClass:]
        // iOS 12 及以前，initWithNavigationBarClass:toolbarClass:、initWithRootViewController: 会调用 initWithNibName:bundle:，所以这两个方法在 iOS 12 下不需要再次调用 qmui_didInitialize 了。
        OverrideImplementation([UINavigationController class], @selector(initWithNavigationBarClass:toolbarClass:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^UINavigationController *(UINavigationController *selfObject, Class firstArgv, Class secondArgv) {
                
                // call super
                UINavigationController *(*originSelectorIMP)(id, SEL, Class, Class);
                originSelectorIMP = (UINavigationController *(*)(id, SEL, Class, Class))originalIMPProvider();
                UINavigationController *result = originSelectorIMP(selfObject, originCMD, firstArgv, secondArgv);
                
                [selfObject qmui_didInitialize];
                
                return result;
            };
        });
        
#pragma mark - -[UINavigationController initWithRootViewController:]
        OverrideImplementation([UINavigationController class], @selector(initWithRootViewController:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^UINavigationController *(UINavigationController *selfObject, UIViewController *firstArgv) {
                
                // call super
                UINavigationController *(*originSelectorIMP)(id, SEL, UIViewController *);
                originSelectorIMP = (UINavigationController *(*)(id, SEL, UIViewController *))originalIMPProvider();
                UINavigationController *result = originSelectorIMP(selfObject, originCMD, firstArgv);
                
                [selfObject qmui_didInitialize];
                
                return result;
            };
        });
        
#pragma mark - -[UINavigationController viewDidLoad]
        ExtendImplementationOfVoidMethodWithoutArguments([UINavigationController class], @selector(viewDidLoad), ^(UINavigationController *selfObject) {
            selfObject.qmui_interactivePopGestureRecognizerDelegate = selfObject.interactivePopGestureRecognizer.delegate;
            selfObject.qmui_interactiveGestureDelegator = [[_QMUINavigationInteractiveGestureDelegator alloc] initWithParentViewController:selfObject];
            selfObject.interactivePopGestureRecognizer.delegate = selfObject.qmui_interactiveGestureDelegator;
            
#ifdef IOS26_SDK_ALLOWED
            if (@available(iOS 26.0, *)) {
                selfObject.qmui_interactiveContentPopGestureRecognizerDelegate = selfObject.interactiveContentPopGestureRecognizer.delegate;
                selfObject.interactiveContentPopGestureRecognizer.delegate = selfObject.qmui_interactiveGestureDelegator;
            }
#endif

            
            // 根据 NavBarContainerClasses 的值来决定是否应用 bar.tintColor
            // tintColor 没有被添加 UI_APPEARANCE_SELECTOR，所以没有采用 UIAppearance 的方式去实现（虽然它实际上是支持的）
            if (QMUICMIActivated) {
                BOOL shouldSetTintColor = NO;
                if (NavBarContainerClasses.count) {
                    for (Class class in NavBarContainerClasses) {
                        if ([selfObject isKindOfClass:class]) {
                            shouldSetTintColor = YES;
                            break;
                        }
                    }
                } else {
                    shouldSetTintColor = YES;
                }
                if (shouldSetTintColor) {
                    selfObject.navigationBar.tintColor = NavBarTintColor;
                }
            }
            if (QMUICMIActivated) {
                BOOL shouldSetTintColor = NO;
                if (ToolBarContainerClasses.count) {
                    for (Class class in ToolBarContainerClasses) {
                        if ([selfObject isKindOfClass:class]) {
                            shouldSetTintColor = YES;
                            break;
                        }
                    }
                } else {
                    shouldSetTintColor = YES;
                }
                if (shouldSetTintColor) {
                    selfObject.toolbar.tintColor = ToolBarTintColor;
                }
            }
        });
        
#pragma mark - -[UINavigationBar _sendNavigationPopForBackBarButtonItem:]
        OverrideImplementation([UINavigationBar class], NSSelectorFromString([NSString qmui_stringByConcat:@"_", @"sendNavigationPop", @"ForBackBarButtonItem", @":", nil]), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationBar *selfObject, id firstArgv) {
                
                if ([selfObject.delegate isKindOfClass:UINavigationController.class]) {
                    UINavigationController *navController = (UINavigationController *)selfObject.delegate;
                    BOOL canPopViewController = [navController canPopViewController:navController.topViewController byPopGesture:NO];
                    if (!canPopViewController) return;
                }
                
                // call super
                void (*originSelectorIMP)(id, SEL, id);
                originSelectorIMP = (void (*)(id, SEL, id))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, firstArgv);
            };
        });
        
#pragma mark - -[UINavigationController navigationTransitionView:didEndTransition:fromView:toView:]
        OverrideImplementation([UINavigationController class], NSSelectorFromString(@"navigationTransitionView:didEndTransition:fromView:toView:"), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^void(UINavigationController *selfObject, UIView *transitionView, NSInteger transition, UIView *fromView, UIView *toView) {
                
                BOOL (*originSelectorIMP)(id, SEL, UIView *, NSInteger , UIView *, UIView *);
                originSelectorIMP = (BOOL (*)(id, SEL, UIView *, NSInteger , UIView *, UIView *))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, transitionView, transition, fromView, toView);
                selfObject.qmui_endedTransitionTopViewController = selfObject.topViewController;
            };
        });
        
#pragma mark - -[UINavigationController pushViewController:animated:]
        OverrideImplementation([UINavigationController class], @selector(pushViewController:animated:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationController *selfObject, UIViewController *viewController, BOOL animated) {
                
                BOOL shouldInvokeAppearanceMethod = NO;
                
                if (selfObject.isViewLoaded && !selfObject.view.window) {
                    QMUILogWarn(NSStringFromClass(originClass), @"push 的时候 navigationController 不可见（例如上面盖着一个 present vc，或者切到别的 tab，可能导致 vc 的生命周期方法或者 UINavigationControllerDelegate 不会被调用");
                    if (selfObject.qmui_alwaysInvokeAppearanceMethods) {
                        shouldInvokeAppearanceMethod = YES;
                    }
                }
                
                if ([selfObject.viewControllers containsObject:viewController]) {
                    QMUIAssert(NO, @"UINavigationController (QMUI)", @"不允许重复 push 相同的 viewController 实例，会产生 crash。当前 viewController：%@", viewController);
                    return;
                }
                
                // call super
                void (^callSuperBlock)(void) = ^void(void) {
                    void (*originSelectorIMP)(id, SEL, UIViewController *, BOOL);
                    originSelectorIMP = (void (*)(id, SEL, UIViewController *, BOOL))originalIMPProvider();
                    originSelectorIMP(selfObject, originCMD, viewController, animated);
                };
                
                BOOL willPushActually = viewController && ![selfObject.viewControllers containsObject:viewController];
                
                if (!willPushActually) {
                    QMUIAssert(NO, @"UINavigationController (QMUI)", @"调用了 pushViewController 但实际上没 push 成功，viewController：%@", viewController);
                    callSuperBlock();
                    return;
                }
                
                UIViewController *appearingViewController = viewController;
                NSArray<UIViewController *> *disappearingViewControllers = selfObject.topViewController ? @[selfObject.topViewController] : nil;
                
                [selfObject setQmui_navigationAction:QMUINavigationActionWillPush animated:animated appearingViewController:appearingViewController disappearingViewControllers:disappearingViewControllers];
                
                if (shouldInvokeAppearanceMethod) {
                    [disappearingViewControllers.lastObject beginAppearanceTransition:NO animated:animated];
                    [appearingViewController beginAppearanceTransition:YES animated:animated];
                }
                
                callSuperBlock();
                
                [selfObject setQmui_navigationAction:QMUINavigationActionDidPush animated:animated appearingViewController:appearingViewController disappearingViewControllers:disappearingViewControllers];
                
                [selfObject qmui_animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext>  _Nonnull context) {
                    [selfObject setQmui_navigationAction:QMUINavigationActionPushCompleted animated:animated appearingViewController:appearingViewController disappearingViewControllers:disappearingViewControllers];
                    [selfObject setQmui_navigationAction:QMUINavigationActionUnknow animated:animated appearingViewController:nil disappearingViewControllers:nil];
                    
                    if (shouldInvokeAppearanceMethod) {
                        [disappearingViewControllers.lastObject endAppearanceTransition];
                        [appearingViewController endAppearanceTransition];
                    }
                }];
            };
        });
        
#pragma mark - -[UINavigationController popViewControllerAnimated:]
        OverrideImplementation([UINavigationController class], @selector(popViewControllerAnimated:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^UIViewController *(UINavigationController *selfObject, BOOL animated) {
                
                // call super
                UIViewController *(^callSuperBlock)(void) = ^UIViewController *(void) {
                    UIViewController *(*originSelectorIMP)(id, SEL, BOOL);
                    originSelectorIMP = (UIViewController *(*)(id, SEL, BOOL))originalIMPProvider();
                    UIViewController *result = originSelectorIMP(selfObject, originCMD, animated);
                    return result;
                };
                
                QMUINavigationAction action = selfObject.qmui_navigationAction;
                if (action != QMUINavigationActionUnknow) {
                    QMUILogWarn(@"UINavigationController (QMUI)", @"popViewController 时上一次的转场尚未完成，系统会忽略本次 pop，等上一次转场完成后再重新执行 pop, viewControllers = %@", selfObject.viewControllers);
                }
                BOOL willPopActually = selfObject.viewControllers.count > 1 && action == QMUINavigationActionUnknow;// 系统文档里说 rootViewController 是不能被 pop 的，当只剩下 rootViewController 时当前方法什么事都不会做
                
                if (!willPopActually) {
                    return callSuperBlock();
                }
                
                BOOL shouldInvokeAppearanceMethod = NO;
                
                if (selfObject.isViewLoaded && !selfObject.view.window) {
                    QMUILogWarn(NSStringFromClass(originClass), @"pop 的时候 navigationController 不可见（例如上面盖着一个 present vc，或者切到别的 tab，可能导致 vc 的生命周期方法或者 UINavigationControllerDelegate 不会被调用");
                    if (selfObject.qmui_alwaysInvokeAppearanceMethods) {
                        shouldInvokeAppearanceMethod = YES;
                    }
                }
                
                UIViewController *appearingViewController = selfObject.viewControllers[selfObject.viewControllers.count - 2];
                NSArray<UIViewController *> *disappearingViewControllers = selfObject.viewControllers.lastObject ? @[selfObject.viewControllers.lastObject] : nil;
                
                [selfObject setQmui_navigationAction:QMUINavigationActionWillPop animated:animated appearingViewController:appearingViewController disappearingViewControllers:disappearingViewControllers];
                
                if (shouldInvokeAppearanceMethod) {
                    [disappearingViewControllers.lastObject beginAppearanceTransition:NO animated:animated];
                    [appearingViewController beginAppearanceTransition:YES animated:animated];
                }
                
                UIViewController *result = callSuperBlock();
                
                // UINavigationController 不可见时 return 值可能为 nil
                // https://github.com/Tencent/QMUI_iOS/issues/1180
                QMUIAssert(result && disappearingViewControllers && disappearingViewControllers.firstObject == result, @"UINavigationController (QMUI)", @"QMUI 认为 popViewController 会成功，但实际上失败了，result = %@, disappearingViewControllers = %@", result, disappearingViewControllers);
                disappearingViewControllers = result ? @[result] : disappearingViewControllers;
                
                [selfObject setQmui_navigationAction:QMUINavigationActionDidPop animated:animated appearingViewController:appearingViewController disappearingViewControllers:disappearingViewControllers];
                
                void (^transitionCompletion)(void) = ^void(void) {
                    [selfObject setQmui_navigationAction:QMUINavigationActionPopCompleted animated:animated appearingViewController:appearingViewController disappearingViewControllers:disappearingViewControllers];
                    [selfObject setQmui_navigationAction:QMUINavigationActionUnknow animated:animated appearingViewController:nil disappearingViewControllers:nil];
                    
                    if (shouldInvokeAppearanceMethod) {
                        [disappearingViewControllers.lastObject endAppearanceTransition];
                        [appearingViewController endAppearanceTransition];
                    }
                };
                if (!result) {
                    // 如果系统的 pop 没有成功，实际上提交给 animateAlongsideTransition:completion: 的 completion 并不会被执行，所以这里改为手动调用
                    if (transitionCompletion) {
                        transitionCompletion();
                    }
                } else {
                    [selfObject qmui_animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext>  _Nonnull context) {
                        if (transitionCompletion) {
                            transitionCompletion();
                        }
                    }];
                }
                
                return result;
            };
        });
        
#pragma mark - -[UINavigationController popToViewController:animated:]
        OverrideImplementation([UINavigationController class], @selector(popToViewController:animated:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^NSArray<UIViewController *> *(UINavigationController *selfObject, UIViewController *viewController, BOOL animated) {
                
                // call super
                NSArray<UIViewController *> *(^callSuperBlock)(void) = ^NSArray<UIViewController *> *(void) {
                    NSArray<UIViewController *> *(*originSelectorIMP)(id, SEL, UIViewController *, BOOL);
                    originSelectorIMP = (NSArray<UIViewController *> * (*)(id, SEL, UIViewController *, BOOL))originalIMPProvider();
                    NSArray<UIViewController *> *poppedViewControllers = originSelectorIMP(selfObject, originCMD, viewController, animated);
                    return poppedViewControllers;
                };
                
                QMUINavigationAction action = selfObject.qmui_navigationAction;
                if (action != QMUINavigationActionUnknow) {
                    QMUILogWarn(@"UINavigationController (QMUI)", @"popToViewController 时上一次的转场尚未完成，系统会忽略本次 pop，等上一次转场完成后再重新执行 pop, currentViewControllers = %@, viewController = %@", selfObject.viewControllers, viewController);
                }
                BOOL willPopActually = selfObject.viewControllers.count > 1 && [selfObject.viewControllers containsObject:viewController] && selfObject.topViewController != viewController && action == QMUINavigationActionUnknow;// 系统文档里说 rootViewController 是不能被 pop 的，当只剩下 rootViewController 时当前方法什么事都不会做
                
                if (!willPopActually) {
                    return callSuperBlock();
                }
                
                UIViewController *appearingViewController = viewController;
                NSArray<UIViewController *> *disappearingViewControllers = nil;
                NSUInteger index = [selfObject.viewControllers indexOfObject:appearingViewController];
                if (index != NSNotFound) {
                    disappearingViewControllers = [selfObject.viewControllers subarrayWithRange:NSMakeRange(index + 1, selfObject.viewControllers.count - index - 1)];
                }

                [selfObject setQmui_navigationAction:QMUINavigationActionWillPop animated:animated appearingViewController:appearingViewController disappearingViewControllers:disappearingViewControllers];
                
                NSArray<UIViewController *> *result = callSuperBlock();
                
                QMUIAssert(!(selfObject.isViewLoaded && selfObject.view.window) || selfObject.presentedViewController || [result isEqualToArray:disappearingViewControllers], @"UINavigationController (QMUI)", @"QMUI 计算得到的 popToViewController 结果和系统的不一致");
                disappearingViewControllers = result ?: disappearingViewControllers;
                
                [selfObject setQmui_navigationAction:QMUINavigationActionDidPop animated:animated appearingViewController:appearingViewController disappearingViewControllers:disappearingViewControllers];
                
                [selfObject qmui_animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext>  _Nonnull context) {
                    [selfObject setQmui_navigationAction:QMUINavigationActionPopCompleted animated:animated appearingViewController:appearingViewController disappearingViewControllers:disappearingViewControllers];
                    [selfObject setQmui_navigationAction:QMUINavigationActionUnknow animated:animated appearingViewController:nil disappearingViewControllers:nil];
                }];
                
                return result;
            };
        });

#pragma mark - -[UINavigationController popToRootViewControllerAnimated:]
        OverrideImplementation([UINavigationController class], @selector(popToRootViewControllerAnimated:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^NSArray<UIViewController *> *(UINavigationController *selfObject, BOOL animated) {
                
                // call super
                NSArray<UIViewController *> *(^callSuperBlock)(void) = ^NSArray<UIViewController *> *(void) {
                    NSArray<UIViewController *> *(*originSelectorIMP)(id, SEL, BOOL);
                    originSelectorIMP = (NSArray<UIViewController *> * (*)(id, SEL, BOOL))originalIMPProvider();
                    NSArray<UIViewController *> *result = originSelectorIMP(selfObject, originCMD, animated);
                    return result;
                };
                
                QMUINavigationAction action = selfObject.qmui_navigationAction;
                if (action != QMUINavigationActionUnknow) {
                    QMUILogWarn(@"UINavigationController (QMUI)", @"popToRootViewController 时上一次的转场尚未完成，系统会忽略本次 pop，等上一次转场完成后再重新执行 pop, viewControllers = %@", selfObject.viewControllers);
                }
                BOOL willPopActually = selfObject.viewControllers.count > 1 && action == QMUINavigationActionUnknow;
                
                if (!willPopActually) {
                    return callSuperBlock();
                }
                
                UIViewController *appearingViewController = selfObject.qmui_rootViewController;
                NSArray<UIViewController *> *disappearingViewControllers = [selfObject.viewControllers subarrayWithRange:NSMakeRange(1, selfObject.viewControllers.count - 1)];
                
                [selfObject setQmui_navigationAction:QMUINavigationActionWillPop animated:animated appearingViewController:appearingViewController disappearingViewControllers:disappearingViewControllers];
                
                NSArray<UIViewController *> *result = callSuperBlock();
                
                // UINavigationController 不可见时 return 值可能为 nil
                // https://github.com/Tencent/QMUI_iOS/issues/1180
                QMUIAssert(!(selfObject.isViewLoaded && selfObject.view.window) || selfObject.presentedViewController || [result isEqualToArray:disappearingViewControllers], @"UINavigationController (QMUI)", @"QMUI 计算得到的 popToRootViewController 结果和系统的不一致");
                disappearingViewControllers = result ?: disappearingViewControllers;
                
                [selfObject setQmui_navigationAction:QMUINavigationActionDidPop animated:animated appearingViewController:appearingViewController disappearingViewControllers:disappearingViewControllers];
                
                [selfObject qmui_animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext>  _Nonnull context) {
                    [selfObject setQmui_navigationAction:QMUINavigationActionPopCompleted animated:animated appearingViewController:appearingViewController disappearingViewControllers:disappearingViewControllers];
                    [selfObject setQmui_navigationAction:QMUINavigationActionUnknow animated:animated appearingViewController:nil disappearingViewControllers:nil];
                }];
                
                return result;
            };
        });

#pragma mark - -[UINavigationController setViewControllers:animated:]
        OverrideImplementation([UINavigationController class], @selector(setViewControllers:animated:), ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
            return ^(UINavigationController *selfObject, NSArray<UIViewController *> *viewControllers, BOOL animated) {
                
                if (viewControllers.count != [NSSet setWithArray:viewControllers].count) {
                    QMUIAssert(NO, @"UINavigationController (QMUI)", @"setViewControllers 数组里不允许出现重复元素：%@", viewControllers);
                    viewControllers = [NSOrderedSet orderedSetWithArray:viewControllers].array;// 这里会保留该 vc 第一次出现的位置不变
                }

                UIViewController *appearingViewController = selfObject.topViewController != viewControllers.lastObject ? viewControllers.lastObject : nil;// setViewControllers 执行前后 topViewController 没有变化，则赋值为 nil，表示没有任何界面有“重新显示”，这个 nil 的值也用于在 QMUINavigationController 里实现 viewControllerKeepingAppearWhenSetViewControllersWithAnimated:
                NSMutableArray<UIViewController *> *disappearingViewControllers = selfObject.viewControllers.mutableCopy;
                [disappearingViewControllers removeObjectsInArray:viewControllers];
                disappearingViewControllers = disappearingViewControllers.count ? disappearingViewControllers : nil;

                [selfObject setQmui_navigationAction:QMUINavigationActionWillSet animated:animated appearingViewController:appearingViewController disappearingViewControllers:disappearingViewControllers];

                // call super
                void (*originSelectorIMP)(id, SEL, NSArray<UIViewController *> *, BOOL);
                originSelectorIMP = (void (*)(id, SEL, NSArray<UIViewController *> *, BOOL))originalIMPProvider();
                originSelectorIMP(selfObject, originCMD, viewControllers, animated);

                [selfObject setQmui_navigationAction:QMUINavigationActionDidSet animated:animated appearingViewController:appearingViewController disappearingViewControllers:disappearingViewControllers];

                [selfObject qmui_animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext>  _Nonnull context) {
                    [selfObject setQmui_navigationAction:QMUINavigationActionSetCompleted animated:animated appearingViewController:appearingViewController disappearingViewControllers:disappearingViewControllers];
                    [selfObject setQmui_navigationAction:QMUINavigationActionUnknow animated:animated appearingViewController:nil disappearingViewControllers:nil];
                }];
            };
        });
    });
}

- (void)qmui_didInitialize {
}

static char kAssociatedObjectKey_navigationAction;
- (void)setQmui_navigationAction:(QMUINavigationAction)qmui_navigationAction
                        animated:(BOOL)animated
         appearingViewController:(UIViewController *)appearingViewController
     disappearingViewControllers:(NSArray<UIViewController *> *)disappearingViewControllers {
    BOOL valueChanged = self.qmui_navigationAction != qmui_navigationAction;
    objc_setAssociatedObject(self, &kAssociatedObjectKey_navigationAction, @(qmui_navigationAction), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (valueChanged && self.qmuinc_navigationActionDidChangeBlocks.count) {
        [self.qmuinc_navigationActionDidChangeBlocks enumerateObjectsUsingBlock:^(QMUINavigationActionDidChangeBlock  _Nonnull obj, NSUInteger idx, BOOL * _Nonnull stop) {
            obj(qmui_navigationAction, animated, self, appearingViewController, disappearingViewControllers);
        }];
    }
}

- (QMUINavigationAction)qmui_navigationAction {
    return [((NSNumber *)objc_getAssociatedObject(self, &kAssociatedObjectKey_navigationAction)) unsignedIntegerValue];
}

- (void)qmui_addNavigationActionDidChangeBlock:(QMUINavigationActionDidChangeBlock)block {
    if (!self.qmuinc_navigationActionDidChangeBlocks) {
        self.qmuinc_navigationActionDidChangeBlocks = NSMutableArray.new;
    }
    [self.qmuinc_navigationActionDidChangeBlocks addObject:block];
}

- (BOOL)qmui_isPushing {
    BOOL isPushing = self.qmui_navigationAction > QMUINavigationActionWillPush && self.qmui_navigationAction <= QMUINavigationActionPushCompleted;
    return isPushing;
}

- (BOOL)qmui_isPopping {
    BOOL isPopping = self.qmui_navigationAction > QMUINavigationActionWillPop && self.qmui_navigationAction <= QMUINavigationActionPopCompleted;
    return isPopping;
}

- (UINavigationControllerOperation)qmui_lastOperation {
    // -[UINavigationController lastOperation]
    SEL operationSEL = NSSelectorFromString([NSString qmui_stringByConcat:@"last", @"Operation", nil]);
    if ([self respondsToSelector:operationSEL]) {
        UINavigationControllerOperation operation = UINavigationControllerOperationNone;
        [self qmui_performSelector:operationSEL withPrimitiveReturnValue:&operation];
        return operation;
    }
    return UINavigationControllerOperationNone;
}

- (UIViewController *)qmui_topViewController {
    if (self.qmui_isPushing) {
        return self.topViewController;
    }
    return self.qmui_endedTransitionTopViewController ? self.qmui_endedTransitionTopViewController : self.topViewController;
}

- (nullable UIViewController *)qmui_rootViewController {
    UIViewController *rootViewController = self.viewControllers.firstObject;
    // 系统 UINavigationController 的 popToViewController、popToRootViewController、setViewControllers 三种 pop 的方式都有一个共同的特点，假如此时有3个及以上的 vc 例如 [A,B,C]，从当前界面 pop 到非相邻的界面，例如C到A，执行完 pop 操作后立马访问 UINavigationController.viewControllers 预期应该得到 [A]，实际上会得到 [C,A]，过一会（nav.view layoutIfNeeded 之后）才变成正确的 [A]。同理，[A,B,C,D]时从 D pop 到 B，预期得到[A,B]，实际得到[D,A,B]，也即这种情况它总是会把当前界面塞到 viewControllers 数组里的第一个，这就导致这期间访问基于 viewControllers 数组实现的功能（例如 qmui_rootViewController、qmui_previousViewController），都可能出错，所以这里对上述情况做特殊保护。
    // 如果 pop 操作时只有2个vc，则没这种问题。
    if (self.viewControllers.count > 1 && self.qmui_isPopping && self.transitionCoordinator) {
        id<UIViewControllerTransitionCoordinator> transitionCoordinator = self.transitionCoordinator;
        UIViewController *fromVc = [transitionCoordinator viewControllerForKey:UITransitionContextFromViewControllerKey];
        if (rootViewController == fromVc) {
            rootViewController = self.viewControllers[1];
        }
    }
    return rootViewController;
}

- (void)qmui_pushViewController:(UIViewController *)viewController animated:(BOOL)animated completion:(void (^)(void))completion {
    // 要先进行转场操作才能产生 self.transitionCoordinator，然后才能用 qmui_animateAlongsideTransition:completion:，所以不能把转场操作放在 animation block 里。
    [self pushViewController:viewController animated:animated];
    if (completion) {
        [self qmui_animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext>  _Nonnull context) {
            completion();
        }];
    }
}

- (UIViewController *)qmui_popViewControllerAnimated:(BOOL)animated completion:(void (^)(void))completion {
    // 要先进行转场操作才能产生 self.transitionCoordinator，然后才能用 qmui_animateAlongsideTransition:completion:，所以不能把转场操作放在 animation block 里。
    UIViewController *result = [self popViewControllerAnimated:animated];
    if (completion) {
        [self qmui_animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext>  _Nonnull context) {
            completion();
        }];
    }
    return result;
}

- (NSArray<UIViewController *> *)qmui_popToViewController:(UIViewController *)viewController animated:(BOOL)animated completion:(void (^)(void))completion {
    // 要先进行转场操作才能产生 self.transitionCoordinator，然后才能用 qmui_animateAlongsideTransition:completion:，所以不能把转场操作放在 animation block 里。
    NSArray<UIViewController *> *result = [self popToViewController:viewController animated:animated];
    if (completion) {
        [self qmui_animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext>  _Nonnull context) {
            completion();
        }];
    }
    return result;
}

- (NSArray<UIViewController *> *)qmui_popToRootViewControllerAnimated:(BOOL)animated completion:(void (^)(void))completion {
    // 要先进行转场操作才能产生 self.transitionCoordinator，然后才能用 qmui_animateAlongsideTransition:completion:，所以不能把转场操作放在 animation block 里。
    NSArray<UIViewController *> *result = [self popToRootViewControllerAnimated:animated];
    if (completion) {
        [self qmui_animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext>  _Nonnull context) {
            completion();
        }];
    }
    return result;
}

- (BOOL)canPopViewController:(UIViewController *)viewController byPopGesture:(BOOL)byPopGesture {
    BOOL canPopViewController = YES;
    
    if ([viewController respondsToSelector:@selector(shouldPopViewControllerByBackButtonOrPopGesture:)] &&
        [viewController shouldPopViewControllerByBackButtonOrPopGesture:byPopGesture] == NO) {
        canPopViewController = NO;
    }
    
    return canPopViewController;
}

- (BOOL)shouldForceEnableInteractivePopGestureRecognizer {
    UIViewController *viewController = [self topViewController];
    BOOL interactivePopEnabled = self.interactivePopGestureRecognizer.enabled;
#ifdef IOS26_SDK_ALLOWED
    if (@available(iOS 26.0, *)) {
        interactivePopEnabled = interactivePopEnabled || self.interactiveContentPopGestureRecognizer.enabled;
    }
#endif
    return self.viewControllers.count > 1 && interactivePopEnabled && [viewController respondsToSelector:@selector(forceEnableInteractivePopGestureRecognizer)] && [viewController forceEnableInteractivePopGestureRecognizer];
}

#pragma mark - 修复不透明 navigationBar 遮挡 vc.view 的 bug

/**
 是否处于已知会出现「不透明 navigationBar 遮挡 vc.view」的环境。
 
 实测范围（截至 2026-10）：
 - iOS 27.1 / iPhone Duo（外屏，纵向栏生效）：复现
 - iOS 27.1 / iPhone Duo（纵向栏被 preferredVerticalBarBehavior 关闭）：不复现
 - iOS 27.0 / iPhone 18 Pro：不复现
 
 可见这个问题的前提是「状态栏被移出水平轴、改为纵向栏」，所以这里用「iOS 27.1 及以上 && 折叠屏设备」
 来限定，避免在不存在该问题的环境上白白 hook 系统方法。若后续在别的机型或版本上也复现，在这里放宽条件即可。
 */
+ (BOOL)qmuinc_hasNavigationBarCoveringViewBug {
    if (@available(iOS 27.1, *)) {
        return IS_FOLDABLE_DEVICE;
    }
    return NO;
}

/**
 计算系统在「把内容往下挪开，避开不透明 navigationBar」时漏掉的那段高度。
 
 UIKit 内部有两个量，它们对「状态栏还在不在顶部」的判断并不一致：
 - navigationBar 自身的 frame.origin.y 取的是 `_statusBarHeightForCurrentInterfaceOrientation`，
   这个值只反映硬件上顶部状态栏区域的高度，不关心状态栏此刻是否已被挪到侧边的纵向栏里，所以依然是 24；
 - 内容的偏移量取的是 `_topBarHeight`（状态栏高度 + navigationBar 高度 = 24 + 58 = 82），
   但当纵向栏生效、`navigationController.view.safeAreaInsets.top == 0` 时，
   UIKit 判定「状态栏不在水平轴上」，于是把 24 从 82 里扣掉，只往下挪了 58。
 
 于是 vc.view 的顶部正好有 24pt（= 状态栏高度）被不透明的 navigationBar 盖住。
 
 这里不去判断 verticalBarEdge 等具体 trait，而是直接比较「navigationBar 的顶边」与「容器的 safeArea 顶部」：
 - 普通 iPhone：bar.frame.origin.y == safeAreaInsets.top，差值为 0，不介入；
 - 纵向栏生效：24 - 0 = 24，正好是被漏掉的那段；
 - 纵向栏被关闭：24 - 82 < 0，不介入。
 这样无需枚举机型与姿态，也能保证在不存在该问题的环境上自动退化为无操作。
 */
static CGFloat qmuinc_missingTopInsetForChildViewController(UINavigationController *navigationController, UIViewController *childViewController) {
    // 业务要求布局撑到屏幕顶部时，系统本来就不会 inset 内容，没有“漏掉”的概念
    if (childViewController.extendedLayoutIncludesOpaqueBars) return 0;
    if (navigationController.navigationBarHidden) return 0;
    
    UINavigationBar *navigationBar = navigationController.navigationBar;
    // 半透明的 bar 不参与内容 inset 的计算，不会产生遮挡
    if (!navigationBar || navigationBar.hidden || navigationBar.translucent) return 0;
    // 尚未上屏时 frame 不可信，等布局稳定后系统会重新调用这些方法
    if (!navigationBar.superview || !navigationBar.window) return 0;
    
    UIView *containerView = navigationController.view;
    if (!containerView) return 0;
    
    CGRect navigationBarFrame = [containerView convertRect:navigationBar.frame fromView:navigationBar.superview];
    CGFloat result = CGRectGetMinY(navigationBarFrame) - containerView.safeAreaInsets.top;
    return MAX(result, 0);
}

/**
 修复纵向栏生效时，不透明的 navigationBar 会遮挡 vc.view 顶部一段（通常是状态栏高度）的 bug。
 
 需要同时修正两个方法，少改一个都会引入新的不一致：
 - `_frameForViewController:` 决定 vc.view.frame，不改它则 view 的位置依然偏上，顶部被遮挡；
 - `_edgeInsetsForChildViewController:insetsAreAbsolute:` 决定 vc.view.safeAreaInsets / _contentOverlayInsets，
   系统把“漏掉”的那 24pt 塞进了这里，如果只改前者，内容会被连续避让两次，等于多让出 24pt。
 
 实测对照（iOS 27.1 / iPhone Duo 外屏，navigationBar 为不透明、frame = {0, 24, 466, 58}）：
 - 什么都不做：view.frame.origin.y = 58，safeAreaInsets.top = 24（顶部 24pt 被 bar 盖住）
 - 只改 `_frameForViewController:`：view.frame.origin.y = 82 正确，但 safeAreaInsets.top 仍是 24，内容又被多挤 24pt
 - 两者都改：view.frame.origin.y = 82、safeAreaInsets.top = 0、_contentOverlayInsets.top = 0，与普通 iPhone 的语义一致
 
 由 QMUIConfiguration.shouldFixNavigationBarCoveringViewBug 的 setter 调用，只在开关打开时才安装 hook。
 */
+ (void)qmui_fixNavigationBarCoveringViewBugIfNeeded {
    if (![self qmuinc_hasNavigationBarCoveringViewBug]) return;
    
    [QMUIHelper executeBlock:^{
#pragma mark - -[UINavigationController _frameForViewController:]
        SEL frameSelector = NSSelectorFromString([NSString qmui_stringByConcat:@"_", @"frame", @"ForViewController", @":", nil]);
        if ([UINavigationController instancesRespondToSelector:frameSelector]) {
            OverrideImplementation([UINavigationController class], frameSelector, ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
                return ^CGRect(UINavigationController *selfObject, UIViewController *childViewController) {
                    
                    // call super
                    CGRect (*originSelectorIMP)(id, SEL, UIViewController *);
                    originSelectorIMP = (CGRect (*)(id, SEL, UIViewController *))originalIMPProvider();
                    CGRect result = originSelectorIMP(selfObject, originCMD, childViewController);
                    
                    // hook 一旦装上就无法卸载，所以这里每次都读一遍开关，保证配置表关掉后能恢复系统行为
                    if (!ShouldFixNavigationBarCoveringViewBug) return result;
                    
                    CGFloat missingTopInset = qmuinc_missingTopInsetForChildViewController(selfObject, childViewController);
                    if (missingTopInset > 0 && missingTopInset < CGRectGetHeight(result)) {
                        result.origin.y += missingTopInset;
                        result.size.height -= missingTopInset;
                    }
                    return result;
                };
            });
        }
        
#pragma mark - -[UINavigationController _edgeInsetsForChildViewController:insetsAreAbsolute:]
        SEL edgeInsetsSelector = NSSelectorFromString([NSString qmui_stringByConcat:@"_", @"edgeInsets", @"ForChildViewController", @":", @"insetsAreAbsolute", @":", nil]);
        if ([UINavigationController instancesRespondToSelector:edgeInsetsSelector]) {
            OverrideImplementation([UINavigationController class], edgeInsetsSelector, ^id(__unsafe_unretained Class originClass, SEL originCMD, IMP (^originalIMPProvider)(void)) {
                return ^UIEdgeInsets(UINavigationController *selfObject, UIViewController *childViewController, BOOL *insetsAreAbsolute) {
                    
                    // call super
                    UIEdgeInsets (*originSelectorIMP)(id, SEL, UIViewController *, BOOL *);
                    originSelectorIMP = (UIEdgeInsets (*)(id, SEL, UIViewController *, BOOL *))originalIMPProvider();
                    UIEdgeInsets result = originSelectorIMP(selfObject, originCMD, childViewController, insetsAreAbsolute);
                    
                    if (!ShouldFixNavigationBarCoveringViewBug) return result;
                    
                    CGFloat missingTopInset = qmuinc_missingTopInsetForChildViewController(selfObject, childViewController);
                    if (missingTopInset > 0) {
                        // vc.view 已经被整体往下挪了 missingTopInset，这里要把系统塞进 inset 的同一段减掉，避免重复避让
                        result.top = MAX(0, result.top - missingTopInset);
                    }
                    return result;
                };
            });
        }
    } oncePerIdentifier:@"UINavigationController swizzled fixNavigationBarCoveringViewBug"];
}

@end


@implementation _QMUINavigationInteractiveGestureDelegator

- (instancetype)initWithParentViewController:(UINavigationController *)parentViewController {
    if (self = [super init]) {
        _parentViewController = parentViewController;
    }
    return self;
}

- (BOOL)isTargetGestureRecognizer:(UIGestureRecognizer *)gestureRecognizer {
    BOOL isTargetGestureRecognizer = gestureRecognizer == self.parentViewController.interactivePopGestureRecognizer;
#ifdef IOS26_SDK_ALLOWED
    if (@available(iOS 26.0, *)) {
        if (isTargetGestureRecognizer && self.parentViewController.interactiveContentPopGestureRecognizer.enabled) {
            // 如果在屏幕左边缘返回，两个手势都会触发，先 interactivePopGestureRecognizer 再 interactiveContentPopGestureRecognizer，这就导致业务的回调会被执行两次，所以这里假定 interactiveContentPopGestureRecognizer.enabled 为 YES 的时候就一定会触发，所以屏蔽先触发的这一次 interactivePopGestureRecognizer，由后续的 interactiveContentPopGestureRecognizer 去询问业务。
            return NO;
        }
        isTargetGestureRecognizer = isTargetGestureRecognizer || gestureRecognizer == self.parentViewController.interactiveContentPopGestureRecognizer;
    }
#endif
    return isTargetGestureRecognizer;
}

- (NSObject<UIGestureRecognizerDelegate> *)originalDelegateWithGestureRecognizer:(UIGestureRecognizer *)gestureRecognizer {
    if (gestureRecognizer == self.parentViewController.interactivePopGestureRecognizer) {
        return self.parentViewController.qmui_interactivePopGestureRecognizerDelegate;
    }
#ifdef IOS26_SDK_ALLOWED
    if (@available(iOS 26.0, *)) {
        if (gestureRecognizer == self.parentViewController.interactiveContentPopGestureRecognizer) {
            return self.parentViewController.qmui_interactiveContentPopGestureRecognizerDelegate;
        }
    }
#endif
    return nil;
}

#pragma mark - <UIGestureRecognizerDelegate>

// iOS 13.4 开始会优先询问该方法，只有返回 YES 后才会继续后续的逻辑
- (BOOL)_gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveEvent:(UIEvent *)event {
    if (![self isTargetGestureRecognizer:gestureRecognizer]) return NO;
    NSObject<UIGestureRecognizerDelegate> *originGestureDelegate = [self originalDelegateWithGestureRecognizer:gestureRecognizer];
    if ([originGestureDelegate respondsToSelector:_cmd]) {
        BOOL originalValue = YES;
        [originGestureDelegate qmui_performSelector:_cmd withPrimitiveReturnValue:&originalValue arguments:&gestureRecognizer, &event, nil];
        if (!originalValue
            // 在开启 forceEnableInteractivePopGestureRecognizer 的界面被 push 的过程中快速手势返回，容易导致 App 卡死
            // https://github.com/Tencent/QMUI_iOS/issues/1498
            && self.parentViewController.qmui_navigationAction == QMUINavigationActionUnknow
            && [self.parentViewController shouldForceEnableInteractivePopGestureRecognizer]) {
            return YES;
        }
        
        return originalValue;
    }
    return YES;
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    if (![self isTargetGestureRecognizer:gestureRecognizer]) return NO;
    BOOL canPopViewController = [self.parentViewController canPopViewController:self.parentViewController.topViewController byPopGesture:YES];
    if (canPopViewController) {
        NSObject<UIGestureRecognizerDelegate> *originGestureDelegate = [self originalDelegateWithGestureRecognizer:gestureRecognizer];
        if ([originGestureDelegate respondsToSelector:_cmd]) {
            BOOL result = [originGestureDelegate gestureRecognizerShouldBegin:gestureRecognizer];
            return result;
        } else {
            return NO;
        }
    } else {
        return NO;
    }
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    if (![self isTargetGestureRecognizer:gestureRecognizer]) return NO;
    NSObject<UIGestureRecognizerDelegate> *originGestureDelegate = [self originalDelegateWithGestureRecognizer:gestureRecognizer];
    if ([originGestureDelegate respondsToSelector:_cmd]) {
        BOOL originalValue = [originGestureDelegate gestureRecognizer:gestureRecognizer shouldReceiveTouch:touch];
        if (!originalValue && [self.parentViewController shouldForceEnableInteractivePopGestureRecognizer]) {
            return YES;
        }
        return originalValue;
    }
    return YES;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    if (![self isTargetGestureRecognizer:gestureRecognizer]) return NO;
    NSObject<UIGestureRecognizerDelegate> *originGestureDelegate = [self originalDelegateWithGestureRecognizer:gestureRecognizer];
    if ([originGestureDelegate respondsToSelector:_cmd]) {
        BOOL result = [originGestureDelegate gestureRecognizer:gestureRecognizer shouldRecognizeSimultaneouslyWithGestureRecognizer:otherGestureRecognizer];
        return result;
    }
    return NO;
}

// 是否要gestureRecognizer检测失败了，才去检测otherGestureRecognizer
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    if (![self isTargetGestureRecognizer:gestureRecognizer]) return NO;
    
#ifdef IOS26_SDK_ALLOWED
    if (@available(iOS 26.0, *)) {
        // 仅 interactiveContentPopGestureRecognizer 需要下面的白名单，interactivePopGestureRecognizer 保持「手势返回绝对优先」的历史行为。
        //
        // 对 interactiveContentPopGestureRecognizer 而言，只有「需要手指持续拖动」的手势才会与手势返回竞争同一个操作，也只有它们才需要被要求等待手势返回先失败。
        // 其余手势（点击、长按、菜单、以及系统内部用于协调的各种私有手势）与它并不竞争，交给系统默认的仲裁即可正确共存。
        // 一旦强制它们等待，而手势返回又迟迟不 fail，这些手势就永远无法识别：
        // iOS 26 的 interactiveContentPopGestureRecognizer 覆盖整个内容区域（含 navigationBar），手指按住不动时会一直停留在 Possible 态而不会 fail，
        // 于是系统返回按钮的长按菜单（由 _UITouchDurationObservingGestureRecognizer 驱动，注意它并非 UILongPressGestureRecognizer 的子类）、
        // QMUILabel 的长按复制、cell 的 context menu、输入框的长按选词及选中后拖动选区两端的操作杆、拖拽起手等全部失效。
        // 这里用公开类做白名单判断，而不是去枚举菜单类手势的私有类名，避免 Apple 后续新增或改名时又出现遗漏。
        //
        // 而 interactivePopGestureRecognizer 是屏幕边缘手势，手指不在边缘时会立即 fail，不会卡住其他手势，因此历史上无条件返回 YES 并没有问题。
        // 反过来，如果对它也套用白名单，长按、点击等手势不再让路，边缘按下后稍有停顿再滑就会被长按手势抢走而导致返回失败，起手阶段还会多出一轮仲裁等待，表现为手势返回不丝滑、偶发失效。
        if (gestureRecognizer == self.parentViewController.interactiveContentPopGestureRecognizer) {
            BOOL otherGestureRequiresDragging = [otherGestureRecognizer isKindOfClass:UIPanGestureRecognizer.class] || [otherGestureRecognizer isKindOfClass:UISwipeGestureRecognizer.class];
            if (!otherGestureRequiresDragging) {
                return NO;
            }
        }
    }
#endif
    
    // 如果只是实现了上面几个手势的delegate，那么返回的手势和当前界面上的scrollview或者其他存在的手势会冲突，所以如果判断是返回手势，则优先响应返回手势再响应其他手势。
    // 不知道为什么，系统竟然没有实现这个delegate，那么它是怎么处理返回手势和其他手势的优先级的
    return YES;
}

@end


@implementation UIViewController (BackBarButtonSupport)
@end
