/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */
//
//  NSObject.m
//  QMUIKitTests
//
//  Created by MoLice on 2019/J/5.  
//

#import <XCTest/XCTest.h>
#import <QMUIKit/QMUIKit.h>

@interface UIMenuController (QMUITest)
+ (UIWindow *)qmuimc_mainWindowForAppDelegate:(id<UIApplicationDelegate>)appDelegate scenes:(NSArray<UIScene *> *)scenes;
@end

/// 模拟 SceneDelegate 架构下的 AppDelegate：只实现 UIApplicationDelegate，没有 window 属性。
@interface QMUISceneAppDelegateStub : NSObject <UIApplicationDelegate>
@end
@implementation QMUISceneAppDelegateStub
@end

/// 模拟传统 AppDelegate：实现了 window。
@interface QMUIWindowedAppDelegateStub : QMUISceneAppDelegateStub
@property (nonatomic, strong) UIWindow *window;
@end
@implementation QMUIWindowedAppDelegateStub
@synthesize window = _window;
@end

@interface NSObjectTests : XCTestCase

@end

@implementation NSObjectTests

- (void)testValueForKey {
    UINavigationBar *navigationBar = [UINavigationBar new];
    [navigationBar sizeToFit];
    XCTAssertTrue(navigationBar.qmui_backgroundView);
    XCTAssertFalse(navigationBar.qmui_shadowImageView);
    
    UITabBar *tabBar = [UITabBar new];
    [tabBar sizeToFit];
    XCTAssertTrue(tabBar.qmui_backgroundView);
    XCTAssertFalse(tabBar.qmui_shadowImageView);
    
    UISearchBar *searchBar = [UISearchBar new];
    searchBar.scopeButtonTitles = @[@"A", @"B"];
    searchBar.showsCancelButton = YES;
    [searchBar sizeToFit];
    [searchBar qmui_setValue:@"Test" forKey:@"_cancelButtonText"];
    // iOS13 crash : [searchBar setValue:@"Test" forKey:@"_cancelButtonText"];
    UIView *searchField = [searchBar qmui_valueForKey:@"_searchField"];
    // iOS13 crash : [searchBar valueForKey:@"_searchField"];

    XCTAssertTrue(searchBar.qmui_backgroundView);
    XCTAssertTrue(searchBar.qmui_cancelButton);
    XCTAssertTrue(searchBar.qmui_segmentedControl);
    XCTAssertFalse([searchBar qmui_valueForKey:@"_searchController"]);
}

// issue #1700：SceneDelegate 架构下 AppDelegate 并不实现 window，直接取 delegate.window 会在弹出菜单时崩溃。
- (void)testMenuControllerMainWindowForSceneBasedDelegate {
    QMUISceneAppDelegateStub *sceneAppDelegate = [QMUISceneAppDelegateStub new];
    XCTAssertFalse([sceneAppDelegate respondsToSelector:@selector(window)]);

    // 不实现 window 时不能因为发送 window 而崩溃，且没有活跃 scene 时返回 nil。
    XCTAssertNoThrow([UIMenuController qmuimc_mainWindowForAppDelegate:(id<UIApplicationDelegate>)sceneAppDelegate scenes:@[]]);
    XCTAssertNil([UIMenuController qmuimc_mainWindowForAppDelegate:(id<UIApplicationDelegate>)sceneAppDelegate scenes:@[]]);

    // 只传非 UIWindowScene 的 scene 时同样安全。
    NSArray *scenes = @[[NSObject new]];
    XCTAssertNoThrow([UIMenuController qmuimc_mainWindowForAppDelegate:(id<UIApplicationDelegate>)sceneAppDelegate scenes:scenes]);

    // 实现了 window 的 delegate 仍按原逻辑返回 app delegate 的 window。
    QMUIWindowedAppDelegateStub *windowedAppDelegate = [QMUIWindowedAppDelegateStub new];
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 10, 10)];
    windowedAppDelegate.window = window;
    XCTAssertEqual([UIMenuController qmuimc_mainWindowForAppDelegate:(id<UIApplicationDelegate>)windowedAppDelegate scenes:@[]], window);
}

@end
