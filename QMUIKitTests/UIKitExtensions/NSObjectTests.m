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

// issue #1663：手动给 controller 换根视图后，新根视图没有 viewDidLoad 时打的标记，qmui_viewController 仍要能找回宿主 controller。
- (void)testViewControllerRootViewAfterReplacingView {
    UIViewController *viewController = [[UIViewController alloc] init];
    [viewController loadViewIfNeeded];
    XCTAssertEqual(viewController.view.qmui_viewController, viewController);

    UIView *replacementView = [[UIView alloc] init];
    viewController.view = replacementView;
    XCTAssertFalse(replacementView.qmui_isControllerRootView);
    XCTAssertNil(replacementView.superview);
    XCTAssertEqual(replacementView.qmui_viewController, viewController);

    // 子视图仍通过父视图找到同一个 controller。
    UIView *subview = [[UIView alloc] init];
    [replacementView addSubview:subview];
    XCTAssertEqual(subview.qmui_viewController, viewController);
}

@end
