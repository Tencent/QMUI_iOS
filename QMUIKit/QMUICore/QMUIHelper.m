/**
 * Tencent is pleased to support the open source community by making QMUI_iOS available.
 * Copyright (C) 2016-2021 THL A29 Limited, a Tencent company. All rights reserved.
 * Licensed under the MIT License (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at
 * http://opensource.org/licenses/MIT
 * Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
 */

//
//  QMUIHelper.m
//  qmui
//
//  Created by QMUI Team on 14/10/25.
//

#import "QMUIHelper.h"
#import "QMUICore.h"
#import "NSNumber+QMUI.h"
#import "UIViewController+QMUI.h"
#import "NSString+QMUI.h"
#import "UIInterface+QMUI.h"
#import "NSObject+QMUI.h"
#import "NSArray+QMUI.h"
#import <AVFoundation/AVFoundation.h>
#import <math.h>
#import <sys/utsname.h>

NSString *const kQMUIResourcesBundleName = @"QMUIResources";

@interface _QMUIPortraitViewController : UIViewController
@end

@implementation _QMUIPortraitViewController

- (BOOL)shouldAutorotate {
    return NO;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    return UIInterfaceOrientationMaskPortrait;
}

@end

@interface QMUIHelper ()

@property(nonatomic, assign) BOOL shouldPreventAppearanceUpdating;
@end

@implementation QMUIHelper (Bundle)

+ (UIImage *)imageWithName:(NSString *)name {
    static NSBundle *resourceBundle = nil;
    if (!resourceBundle) {
        NSBundle *mainBundle = [NSBundle bundleForClass:self];
        NSString *resourcePath = [mainBundle pathForResource:kQMUIResourcesBundleName ofType:@"bundle"];
        resourceBundle = [NSBundle bundleWithPath:resourcePath] ?: mainBundle;
    }
    UIImage *image = [UIImage imageNamed:name inBundle:resourceBundle compatibleWithTraitCollection:nil];
    return image;
}

@end


@implementation QMUIHelper (DynamicType)

+ (NSNumber *)preferredContentSizeLevel {
    NSNumber *index = nil;
    if ([UIApplication instancesRespondToSelector:@selector(preferredContentSizeCategory)]) {
        NSString *contentSizeCategory = UIApplication.sharedApplication.preferredContentSizeCategory;
        if ([contentSizeCategory isEqualToString:UIContentSizeCategoryExtraSmall]) {
            index = [NSNumber numberWithInt:0];
        } else if ([contentSizeCategory isEqualToString:UIContentSizeCategorySmall]) {
            index = [NSNumber numberWithInt:1];
        } else if ([contentSizeCategory isEqualToString:UIContentSizeCategoryMedium]) {
            index = [NSNumber numberWithInt:2];
        } else if ([contentSizeCategory isEqualToString:UIContentSizeCategoryLarge]) {
            index = [NSNumber numberWithInt:3];
        } else if ([contentSizeCategory isEqualToString:UIContentSizeCategoryExtraLarge]) {
            index = [NSNumber numberWithInt:4];
        } else if ([contentSizeCategory isEqualToString:UIContentSizeCategoryExtraExtraLarge]) {
            index = [NSNumber numberWithInt:5];
        } else if ([contentSizeCategory isEqualToString:UIContentSizeCategoryExtraExtraExtraLarge]) {
            index = [NSNumber numberWithInt:6];
        } else if ([contentSizeCategory isEqualToString:UIContentSizeCategoryAccessibilityMedium]) {
            index = [NSNumber numberWithInt:6];
        } else if ([contentSizeCategory isEqualToString:UIContentSizeCategoryAccessibilityLarge]) {
            index = [NSNumber numberWithInt:6];
        } else if ([contentSizeCategory isEqualToString:UIContentSizeCategoryAccessibilityExtraLarge]) {
            index = [NSNumber numberWithInt:6];
        } else if ([contentSizeCategory isEqualToString:UIContentSizeCategoryAccessibilityExtraExtraLarge]) {
            index = [NSNumber numberWithInt:6];
        } else if ([contentSizeCategory isEqualToString:UIContentSizeCategoryAccessibilityExtraExtraExtraLarge]) {
            index = [NSNumber numberWithInt:6];
        } else{
            index = [NSNumber numberWithInt:6];
        }
    } else {
        index = [NSNumber numberWithInt:3];
    }
    
    return index;
}

+ (CGFloat)heightForDynamicTypeCell:(NSArray *)heights {
    NSNumber *index = [QMUIHelper preferredContentSizeLevel];
    return [((NSNumber *)[heights objectAtIndex:[index intValue]]) qmui_CGFloatValue];
}
@end

@implementation QMUIHelper (Keyboard)

QMUISynthesizeBOOLProperty(keyboardVisible, setKeyboardVisible)
QMUISynthesizeCGFloatProperty(lastKeyboardHeight, setLastKeyboardHeight)

- (void)handleKeyboardWillShow:(NSNotification *)notification {
    self.keyboardVisible = YES;
    self.lastKeyboardHeight = [QMUIHelper keyboardHeightWithNotification:notification];
}

- (void)handleKeyboardWillHide:(NSNotification *)notification {
    self.keyboardVisible = NO;
}

+ (BOOL)isKeyboardVisible {
    BOOL visible = [QMUIHelper sharedInstance].keyboardVisible;
    return visible;
}

+ (CGFloat)lastKeyboardHeightInApplicationWindowWhenVisible {
    return [QMUIHelper sharedInstance].lastKeyboardHeight;
}

+ (CGRect)keyboardRectWithNotification:(NSNotification *)notification {
    NSDictionary *userInfo = [notification userInfo];
    CGRect keyboardRect = [[userInfo objectForKey:UIKeyboardFrameEndUserInfoKey] CGRectValue];
    // 不建议直接通过这个方法获取高度，而是使用<code>keyboardHeightWithNotification:inView:</code>，因为在后者的实现里会将键盘的rect转换坐标系，转换过程就会处理横竖屏旋转问题。
    return keyboardRect;
}

+ (CGFloat)keyboardHeightWithNotification:(NSNotification *)notification {
    return [QMUIHelper keyboardHeightWithNotification:notification inView:nil];
}

+ (CGFloat)keyboardHeightWithNotification:(nullable NSNotification *)notification inView:(nullable UIView *)view {
    CGRect keyboardRect = [self keyboardRectWithNotification:notification];
    // 分屏键盘 x 不是 0，不知道是系统 BUG 还是故意这样，先这样保护，再观察一下后面的 beta 版本
    if (IS_SPLIT_SCREEN_IPAD && keyboardRect.origin.x > 0) {
        keyboardRect.origin.x = 0;
    }
    if (!view) { return CGRectGetHeight(keyboardRect); }
    // 多屏适配（iPhone Duo）：键盘 frame 属于发起方 window 所在的 screen，不一定是 mainScreen；取不到时回落 mainScreen
    UIScreen *screen = view.window.windowScene.screen ?: UIScreen.mainScreen;
    CGRect keyboardRectInView = [view convertRect:keyboardRect fromCoordinateSpace:screen.coordinateSpace];
    CGRect keyboardVisibleRectInView = CGRectIntersection(view.bounds, keyboardRectInView);
    CGFloat resultHeight = CGRectIsValidated(keyboardVisibleRectInView) ? CGRectGetHeight(keyboardVisibleRectInView) : 0;
    return resultHeight;
}

+ (NSTimeInterval)keyboardAnimationDurationWithNotification:(NSNotification *)notification {
    NSDictionary *userInfo = [notification userInfo];
    NSTimeInterval animationDuration = [[userInfo objectForKey:UIKeyboardAnimationDurationUserInfoKey] doubleValue];
    return animationDuration;
}

+ (UIViewAnimationCurve)keyboardAnimationCurveWithNotification:(NSNotification *)notification {
    NSDictionary *userInfo = [notification userInfo];
    UIViewAnimationCurve curve = (UIViewAnimationCurve)[[userInfo objectForKey:UIKeyboardAnimationCurveUserInfoKey] integerValue];
    return curve;
}

+ (UIViewAnimationOptions)keyboardAnimationOptionsWithNotification:(NSNotification *)notification {
    UIViewAnimationOptions options = [QMUIHelper keyboardAnimationCurveWithNotification:notification]<<16;
    return options;
}

@end


@implementation QMUIHelper (AudioSession)

+ (void)redirectAudioRouteWithSpeaker:(BOOL)speaker temporary:(BOOL)temporary {
    if (![[AVAudioSession sharedInstance].category isEqualToString:AVAudioSessionCategoryPlayAndRecord]) {
        return;
    }
    if (temporary) {
        [[AVAudioSession sharedInstance] overrideOutputAudioPort:speaker ? AVAudioSessionPortOverrideSpeaker : AVAudioSessionPortOverrideNone error:nil];
    } else {
        [[AVAudioSession sharedInstance] setCategory:[AVAudioSession sharedInstance].category withOptions:speaker ? AVAudioSessionCategoryOptionDefaultToSpeaker : 0 error:nil];
    }
}

+ (void)setAudioSessionCategory:(nullable NSString *)category {
    
    // 如果不属于系统category，返回
    if (category != AVAudioSessionCategoryAmbient &&
        category != AVAudioSessionCategorySoloAmbient &&
        category != AVAudioSessionCategoryPlayback &&
        category != AVAudioSessionCategoryRecord &&
        category != AVAudioSessionCategoryPlayAndRecord)
    {
        return;
    }
    
    [[AVAudioSession sharedInstance] setCategory:category error:nil];
}

@end


@implementation QMUIHelper (UIGraphic)

static CGFloat pixelOne = -1.0f;
+ (CGFloat)pixelOne {
    if (pixelOne < 0) {
        pixelOne = 1 / [[UIScreen mainScreen] scale];
    }
    return pixelOne;
}

+ (void)inspectContextSize:(CGSize)size {
    if (!CGSizeIsValidated(size)) {
        QMUIAssert(NO, @"QMUIHelper (UIGraphic)", @"QMUI CGPostError, %@:%d %s, 非法的size：%@\n%@", [[NSString stringWithUTF8String:__FILE__] lastPathComponent], __LINE__, __PRETTY_FUNCTION__, NSStringFromCGSize(size), [NSThread callStackSymbols]);
    }
}

+ (BOOL)inspectContextIfInvalidated:(CGContextRef)context {
    if (!context) {
        // crash 了就找 molice
        QMUIAssert(NO, @"QMUIHelper (UIGraphic)", @"QMUI CGPostError, %@:%d %s, 非法的context：%@\n%@", [[NSString stringWithUTF8String:__FILE__] lastPathComponent], __LINE__, __PRETTY_FUNCTION__, context, [NSThread callStackSymbols]);
        return NO;
    }
    return YES;
}

@end

@implementation QMUIHelper (Device)

+ (NSString *)deviceModel {
    if (IS_SIMULATOR) {
        // Simulator doesn't return the identifier for the actual physical model, but returns it as an environment variable
        // 模拟器不返回物理机器信息，但会通过环境变量的方式返回
        return [NSString stringWithFormat:@"%s", getenv("SIMULATOR_MODEL_IDENTIFIER")];
    }
    
    // See https://gist.github.com/adamawolf/3048717 for identifiers
    static dispatch_once_t onceToken;
    static NSString *model;
    dispatch_once(&onceToken, ^{
        struct utsname systemInfo;
        uname(&systemInfo);
        model = [NSString stringWithCString:systemInfo.machine encoding:NSUTF8StringEncoding];
    });
    return model;
}

+ (NSString *)deviceName {
    static dispatch_once_t onceToken;
    static NSString *name;
    dispatch_once(&onceToken, ^{
        NSString *model = [self deviceModel];
        if (!model) {
            name = @"Unknown Device";
            return;
        }
        
        NSDictionary *dict = @{
            // See https://gist.github.com/adamawolf/3048717
            @"iPhone1,1" : @"iPhone 1G",
            @"iPhone1,2" : @"iPhone 3G",
            @"iPhone2,1" : @"iPhone 3GS",
            @"iPhone3,1" : @"iPhone 4 (GSM)",
            @"iPhone3,2" : @"iPhone 4",
            @"iPhone3,3" : @"iPhone 4 (CDMA)",
            @"iPhone4,1" : @"iPhone 4S",
            @"iPhone5,1" : @"iPhone 5",
            @"iPhone5,2" : @"iPhone 5",
            @"iPhone5,3" : @"iPhone 5c",
            @"iPhone5,4" : @"iPhone 5c",
            @"iPhone6,1" : @"iPhone 5s",
            @"iPhone6,2" : @"iPhone 5s",
            @"iPhone7,1" : @"iPhone 6 Plus",
            @"iPhone7,2" : @"iPhone 6",
            @"iPhone8,1" : @"iPhone 6s",
            @"iPhone8,2" : @"iPhone 6s Plus",
            @"iPhone8,4" : @"iPhone SE",
            @"iPhone9,1" : @"iPhone 7",
            @"iPhone9,2" : @"iPhone 7 Plus",
            @"iPhone9,3" : @"iPhone 7",
            @"iPhone9,4" : @"iPhone 7 Plus",
            @"iPhone10,1" : @"iPhone 8",
            @"iPhone10,2" : @"iPhone 8 Plus",
            @"iPhone10,3" : @"iPhone X",
            @"iPhone10,4" : @"iPhone 8",
            @"iPhone10,5" : @"iPhone 8 Plus",
            @"iPhone10,6" : @"iPhone X",
            @"iPhone11,2" : @"iPhone XS",
            @"iPhone11,4" : @"iPhone XS Max",
            @"iPhone11,6" : @"iPhone XS Max CN",
            @"iPhone11,8" : @"iPhone XR",
            @"iPhone12,1" : @"iPhone 11",
            @"iPhone12,3" : @"iPhone 11 Pro",
            @"iPhone12,5" : @"iPhone 11 Pro Max",
            @"iPhone12,8" : @"iPhone SE (2nd generation)",
            @"iPhone13,1" : @"iPhone 12 mini",
            @"iPhone13,2" : @"iPhone 12",
            @"iPhone13,3" : @"iPhone 12 Pro",
            @"iPhone13,4" : @"iPhone 12 Pro Max",
            @"iPhone14,4" : @"iPhone 13 mini",
            @"iPhone14,5" : @"iPhone 13",
            @"iPhone14,2" : @"iPhone 13 Pro",
            @"iPhone14,3" : @"iPhone 13 Pro Max",
            @"iPhone14,7" : @"iPhone 14",
            @"iPhone14,8" : @"iPhone 14 Plus",
            @"iPhone15,2" : @"iPhone 14 Pro",
            @"iPhone15,3" : @"iPhone 14 Pro Max",
            @"iPhone15,4" : @"iPhone 15",
            @"iPhone15,5" : @"iPhone 15 Plus",
            @"iPhone16,1" : @"iPhone 15 Pro",
            @"iPhone16,2" : @"iPhone 15 Pro Max",
            @"iPhone17,1" : @"iPhone 16 Pro",
            @"iPhone17,2" : @"iPhone 16 Pro Max",
            @"iPhone17,3" : @"iPhone 16",
            @"iPhone17,4" : @"iPhone 16 Plus",
            @"iPhone17,5" : @"iPhone 16e",
            @"iPhone18,1" : @"iPhone 17 Pro",
            @"iPhone18,2" : @"iPhone 17 Pro Max",
            @"iPhone18,3" : @"iPhone 17",
            @"iPhone18,4" : @"iPhone Air",
            @"iPhone19,2" : @"iPhone 18 Pro",
            @"iPhone19,3" : @"iPhone 18 Pro Max",
            @"iPhone19,4" : @"iPhone Duo",
            @"iPhone19,7" : @"iPhone 18 Pro Max",
            
            @"iPad1,1" : @"iPad 1",
            @"iPad2,1" : @"iPad 2 (WiFi)",
            @"iPad2,2" : @"iPad 2 (GSM)",
            @"iPad2,3" : @"iPad 2 (CDMA)",
            @"iPad2,4" : @"iPad 2",
            @"iPad2,5" : @"iPad mini 1",
            @"iPad2,6" : @"iPad mini 1",
            @"iPad2,7" : @"iPad mini 1",
            @"iPad3,1" : @"iPad 3 (WiFi)",
            @"iPad3,2" : @"iPad 3 (4G)",
            @"iPad3,3" : @"iPad 3 (4G)",
            @"iPad3,4" : @"iPad 4",
            @"iPad3,5" : @"iPad 4",
            @"iPad3,6" : @"iPad 4",
            @"iPad4,1" : @"iPad Air",
            @"iPad4,2" : @"iPad Air",
            @"iPad4,3" : @"iPad Air",
            @"iPad4,4" : @"iPad mini 2",
            @"iPad4,5" : @"iPad mini 2",
            @"iPad4,6" : @"iPad mini 2",
            @"iPad4,7" : @"iPad mini 3",
            @"iPad4,8" : @"iPad mini 3",
            @"iPad4,9" : @"iPad mini 3",
            @"iPad5,1" : @"iPad mini 4",
            @"iPad5,2" : @"iPad mini 4",
            @"iPad5,3" : @"iPad Air 2",
            @"iPad5,4" : @"iPad Air 2",
            @"iPad6,3" : @"iPad Pro (9.7 inch)",
            @"iPad6,4" : @"iPad Pro (9.7 inch)",
            @"iPad6,7" : @"iPad Pro (12.9 inch)",
            @"iPad6,8" : @"iPad Pro (12.9 inch)",
            @"iPad6,11": @"iPad 5 (WiFi)",
            @"iPad6,12": @"iPad 5 (Cellular)",
            @"iPad7,1" : @"iPad Pro (12.9 inch, 2nd generation)",
            @"iPad7,2" : @"iPad Pro (12.9 inch, 2nd generation)",
            @"iPad7,3" : @"iPad Pro (10.5 inch)",
            @"iPad7,4" : @"iPad Pro (10.5 inch)",
            @"iPad7,5" : @"iPad 6 (WiFi)",
            @"iPad7,6" : @"iPad 6 (Cellular)",
            @"iPad7,11": @"iPad 7 (WiFi)",
            @"iPad7,12": @"iPad 7 (Cellular)",
            @"iPad8,1" : @"iPad Pro (11 inch)",
            @"iPad8,2" : @"iPad Pro (11 inch)",
            @"iPad8,3" : @"iPad Pro (11 inch)",
            @"iPad8,4" : @"iPad Pro (11 inch)",
            @"iPad8,5" : @"iPad Pro (12.9 inch, 3rd generation)",
            @"iPad8,6" : @"iPad Pro (12.9 inch, 3rd generation)",
            @"iPad8,7" : @"iPad Pro (12.9 inch, 3rd generation)",
            @"iPad8,8" : @"iPad Pro (12.9 inch, 3rd generation)",
            @"iPad8,9" : @"iPad Pro (11 inch, 2nd generation)",
            @"iPad8,10" : @"iPad Pro (11 inch, 2nd generation)",
            @"iPad8,11" : @"iPad Pro (12.9 inch, 4th generation)",
            @"iPad8,12" : @"iPad Pro (12.9 inch, 4th generation)",
            @"iPad11,1" : @"iPad mini (5th generation)",
            @"iPad11,2" : @"iPad mini (5th generation)",
            @"iPad11,3" : @"iPad Air (3rd generation)",
            @"iPad11,4" : @"iPad Air (3rd generation)",
            @"iPad11,6" : @"iPad (WiFi)",
            @"iPad11,7" : @"iPad (Cellular)",
            @"iPad13,1" : @"iPad Air (4th generation)",
            @"iPad13,2" : @"iPad Air (4th generation)",
            @"iPad13,4" : @"iPad Pro (11 inch, 3rd generation)",
            @"iPad13,5" : @"iPad Pro (11 inch, 3rd generation)",
            @"iPad13,6" : @"iPad Pro (11 inch, 3rd generation)",
            @"iPad13,7" : @"iPad Pro (11 inch, 3rd generation)",
            @"iPad13,8" : @"iPad Pro (12.9 inch, 5th generation)",
            @"iPad13,9" : @"iPad Pro (12.9 inch, 5th generation)",
            @"iPad13,10" : @"iPad Pro (12.9 inch, 5th generation)",
            @"iPad13,11" : @"iPad Pro (12.9 inch, 5th generation)",
            @"iPad14,1" : @"iPad mini (6th generation)",
            @"iPad14,2" : @"iPad mini (6th generation)",
            @"iPad14,3" : @"iPad Pro 11 inch 4th Gen",
            @"iPad14,4" : @"iPad Pro 11 inch 4th Gen",
            @"iPad14,5" : @"iPad Pro 12.9 inch 6th Gen",
            @"iPad14,6" : @"iPad Pro 12.9 inch 6th Gen",
            @"iPad14,8" : @"iPad Air 6th Gen",
            @"iPad14,9" : @"iPad Air 6th Gen",
            @"iPad14,10" : @"iPad Air 7th Gen",
            @"iPad14,11" : @"iPad Air 7th Gen",
            @"iPad15,3" : @"iPad Air 11 inch 7th Gen",
            @"iPad15,4" : @"iPad Air 11 inch 7th Gen",
            @"iPad15,5" : @"iPad Air 13 inch 7th Gen",
            @"iPad15,6" : @"iPad Air 13 inch 7th Gen",
            @"iPad15,7" : @"iPad 11th Gen",
            @"iPad15,8" : @"iPad 11th Gen",
            @"iPad16,1" : @"iPad mini 7th Gen",
            @"iPad16,2" : @"iPad mini 7th Gen",
            @"iPad16,3" : @"iPad Pro 11 inch 5th Gen",
            @"iPad16,4" : @"iPad Pro 11 inch 5th Gen",
            @"iPad16,5" : @"iPad Pro 12.9 inch 7th Gen",
            @"iPad16,6" : @"iPad Pro 12.9 inch 7th Gen",
            
            @"iPod1,1" : @"iPod touch 1",
            @"iPod2,1" : @"iPod touch 2",
            @"iPod3,1" : @"iPod touch 3",
            @"iPod4,1" : @"iPod touch 4",
            @"iPod5,1" : @"iPod touch 5",
            @"iPod7,1" : @"iPod touch 6",
            @"iPod9,1" : @"iPod touch 7",
            
            @"i386" : @"Simulator x86",
            @"x86_64" : @"Simulator x64",
            
            @"Watch1,1" : @"Apple Watch 38mm",
            @"Watch1,2" : @"Apple Watch 42mm",
            @"Watch2,3" : @"Apple Watch Series 2 38mm",
            @"Watch2,4" : @"Apple Watch Series 2 42mm",
            @"Watch2,6" : @"Apple Watch Series 1 38mm",
            @"Watch2,7" : @"Apple Watch Series 1 42mm",
            @"Watch3,1" : @"Apple Watch Series 3 38mm",
            @"Watch3,2" : @"Apple Watch Series 3 42mm",
            @"Watch3,3" : @"Apple Watch Series 3 38mm (LTE)",
            @"Watch3,4" : @"Apple Watch Series 3 42mm (LTE)",
            @"Watch4,1" : @"Apple Watch Series 4 40mm",
            @"Watch4,2" : @"Apple Watch Series 4 44mm",
            @"Watch4,3" : @"Apple Watch Series 4 40mm (LTE)",
            @"Watch4,4" : @"Apple Watch Series 4 44mm (LTE)",
            @"Watch5,1" : @"Apple Watch Series 5 40mm",
            @"Watch5,2" : @"Apple Watch Series 5 44mm",
            @"Watch5,3" : @"Apple Watch Series 5 40mm (LTE)",
            @"Watch5,4" : @"Apple Watch Series 5 44mm (LTE)",
            @"Watch5,9" : @"Apple Watch SE 40mm",
            @"Watch5,10" : @"Apple Watch SE 44mm",
            @"Watch5,11" : @"Apple Watch SE 40mm",
            @"Watch5,12" : @"Apple Watch SE 44mm",
            @"Watch6,1"  : @"Apple Watch Series 6 40mm",
            @"Watch6,2"  : @"Apple Watch Series 6 44mm",
            @"Watch6,3"  : @"Apple Watch Series 6 40mm",
            @"Watch6,4"  : @"Apple Watch Series 6 44mm",
            @"Watch6,6" : @"Apple Watch Series 7 41mm case (GPS)",
            @"Watch6,7" : @"Apple Watch Series 7 45mm case (GPS)",
            @"Watch6,8" : @"Apple Watch Series 7 41mm case (GPS+Cellular)",
            @"Watch6,9" : @"Apple Watch Series 7 45mm case (GPS+Cellular)",
            @"Watch6,10" : @"Apple Watch SE 40mm case (GPS)",
            @"Watch6,11" : @"Apple Watch SE 44mm case (GPS)",
            @"Watch6,12" : @"Apple Watch SE 40mm case (GPS+Cellular)",
            @"Watch6,13" : @"Apple Watch SE 44mm case (GPS+Cellular)",
            @"Watch6,14" : @"Apple Watch Series 8 41mm case (GPS)",
            @"Watch6,15" : @"Apple Watch Series 8 45mm case (GPS)",
            @"Watch6,16" : @"Apple Watch Series 8 41mm case (GPS+Cellular)",
            @"Watch6,17" : @"Apple Watch Series 8 45mm case (GPS+Cellular)",
            @"Watch6,18" : @"Apple Watch Ultra",
            @"Watch7,1" : @"Apple Watch Series 9 41mm case (GPS)",
            @"Watch7,2" : @"Apple Watch Series 9 45mm case (GPS)",
            @"Watch7,3" : @"Apple Watch Series 9 41mm case (GPS+Cellular)",
            @"Watch7,4" : @"Apple Watch Series 9 45mm case (GPS+Cellular)",
            @"Watch7,5" : @"Apple Watch Ultra 2",
            @"Watch7,8" : @"Apple Watch Series 10 42mm case (GPS)",
            @"Watch7,9" : @"Apple Watch Series 10 46mm case (GPS)",
            @"Watch7,10" : @"Apple Watch Series 10 42mm case (GPS+Cellular)",
            @"Watch7,11" : @"Apple Watch Series 10 46mm case (GPS+Cellular)",
            @"Watch7,12" : @"Apple Watch Ultra 3 49mm case",
            @"Watch7,13" : @"Apple Watch SE 3 40mm case",
            @"Watch7,14" : @"Apple Watch SE 3 44mm case",
            @"Watch7,15" : @"Apple Watch SE 3 40mm case (GPS+Cellular)",
            @"Watch7,16" : @"Apple Watch SE 3 44mm case (GPS+Cellular)",
            @"Watch7,17" : @"Apple Watch Series 11 42mm case",
            @"Watch7,18" : @"Apple Watch Series 11 46mm case",
            @"Watch7,19" : @"Apple Watch Series 11 42mm case (GPS+Celllular)",
            @"Watch7,20" : @"Apple Watch Series 11 46mm case (GPS+Celllular)",
            
            @"AudioAccessory1,1" : @"HomePod",
            @"AudioAccessory1,2" : @"HomePod",
            @"AudioAccessory5,1" : @"HomePod mini",
            
            @"AirPods1,1" : @"AirPods (1st generation)",
            @"AirPods2,1" : @"AirPods (2nd generation)",
            @"iProd8,1"   : @"AirPods Pro",
            
            @"AppleTV2,1" : @"Apple TV 2",
            @"AppleTV3,1" : @"Apple TV 3",
            @"AppleTV3,2" : @"Apple TV 3",
            @"AppleTV5,3" : @"Apple TV 4",
            @"AppleTV6,2" : @"Apple TV 4K",
        };
        name = dict[model];
        if (!name) name = model;
        if (IS_SIMULATOR) name = [name stringByAppendingString:@" Simulator"];
    });
    return name;
}

static NSInteger isIPad = -1;
+ (BOOL)isIPad {
    if (isIPad < 0) {
        // [[[UIDevice currentDevice] model] isEqualToString:@"iPad"] 无法判断模拟器 iPad，所以改为以下方式
        isIPad = UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPad ? 1 : 0;
    }
    return isIPad > 0;
}

static NSInteger isIPod = -1;
+ (BOOL)isIPod {
    if (isIPod < 0) {
        NSString *string = [[UIDevice currentDevice] model];
        isIPod = [string rangeOfString:@"iPod touch"].location != NSNotFound ? 1 : 0;
    }
    return isIPod > 0;
}

static NSInteger isIPhone = -1;
+ (BOOL)isIPhone {
    if (isIPhone < 0) {
        NSString *string = [[UIDevice currentDevice] model];
        isIPhone = [string rangeOfString:@"iPhone"].location != NSNotFound ? 1 : 0;
    }
    return isIPhone > 0;
}

static NSInteger isSimulator = -1;
+ (BOOL)isSimulator {
    if (isSimulator < 0) {
#if TARGET_OS_SIMULATOR
        isSimulator = 1;
#else
        // Xcode 27.1 可能出现 TARGET_OS_SIMULATOR 编译期尚未定义的问题，所以这里再做个兜底
        if ([NSProcessInfo processInfo].environment[@"SIMULATOR_UDID"] != nil) {
            isSimulator = 1;
        } else {
            isSimulator = 0;
        }
#endif
    }
    return isSimulator > 0;
}


+ (BOOL)isMac {
    return [NSProcessInfo processInfo].isiOSAppOnMac || [NSProcessInfo processInfo].isMacCatalystApp;
}

static NSInteger isNotchedScreen = -1;
+ (BOOL)isNotchedScreen {
    if (isNotchedScreen < 0) {
        // 灵动岛机型必定是全面屏。且实测 iPhone 18 Pro / Pro Max（iOS 27.0）横屏启动时下面的 peripheryInsets 与临时 window 检测均会误判为 0，这里先行短路
        if ([QMUIHelper isDynamicIslandDevice]) {
            isNotchedScreen = 1;
            return YES;
        }
        /*
         检测方式解释/测试要点：
         1. iOS 11 与 iOS 12 可能行为不同，所以要分别测试。
         2. 与触发 [QMUIHelper isNotchedScreen] 方法时的进程有关，例如 https://github.com/Tencent/QMUI_iOS/issues/482#issuecomment-456051738 里提到的 [NSObject performSelectorOnMainThread:withObject:waitUntilDone:NO] 就会导致较多的异常。
         3. iOS 12 下，在非第2点里提到的情况下，iPhone、iPad 均可通过 UIScreen -_peripheryInsets 方法的返回值区分，但如果满足了第2点，则 iPad 无法使用这个方法，这种情况下要依赖第4点。
         4. iOS 12 下，不管是否满足第2点，不管是什么设备类型，均可以通过一个满屏的 UIWindow 的 rootViewController.view.frame.origin.y 的值来区分，如果是非全面屏，这个值必定为20，如果是全面屏，则可能是24或44等不同的值。但由于创建 UIWindow、UIViewController 等均属于较大消耗，所以只在前面的步骤无法区分的情况下才会使用第4点。
         5. 对于第4点，经测试与当前设备的方向、是否有勾选 project 里的 General - Hide status bar、当前是否处于来电模式的状态栏这些都没关系。
         6. 对于非全面屏的 iPad，如果 App 以 Slide Over 或台前调度（Stage Manager）模式运行，App 的上下一定会有 safeAreaInsets 存在，此时应当识别为全面屏。
         */
        SEL peripheryInsetsSelector = NSSelectorFromString([NSString stringWithFormat:@"_%@%@", @"periphery", @"Insets"]);
        UIEdgeInsets peripheryInsets = UIEdgeInsetsZero;
        [[UIScreen mainScreen] qmui_performSelector:peripheryInsetsSelector withPrimitiveReturnValue:&peripheryInsets];
        if (peripheryInsets.bottom <= 0) {
            UIWindow *window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
            peripheryInsets = window.safeAreaInsets;
            if (peripheryInsets.bottom <= 0) {
                // 使用一个强制竖屏的 rootViewController，避免一个仅支持竖屏的 App 在横屏启动时会受这里创建的 window 的影响，导致状态栏、safeAreaInsets 等错乱
                // https://github.com/Tencent/QMUI_iOS/issues/1263
                _QMUIPortraitViewController *viewController = [_QMUIPortraitViewController new];
                window.rootViewController = viewController;
                if (CGRectGetMinY(viewController.view.frame) > 20) {
                    peripheryInsets.bottom = 1;
                }
            }
        }
        isNotchedScreen = peripheryInsets.bottom > 0 ? 1 : 0;
    }
    return isNotchedScreen > 0;
}

+ (BOOL)isRegularScreen {
    if (self.isIPad) return YES;
    if (IS_ZOOMEDMODE) return NO;
    return [@[
        @"Max",
        @"Plus",
    ] qmui_firstMatchWithBlock:^BOOL(NSString *item) {
        return [QMUIHelper.deviceName containsString:item];
    }];
}

static NSInteger is69InchScreen = -1;
+ (BOOL)is69InchScreen {
    if (is69InchScreen < 0) {
        is69InchScreen = CGSizeEqualToSize(CGSizeMake(DEVICE_WIDTH, DEVICE_HEIGHT), self.screenSizeFor69Inch) ? 1 : 0;
    }
    return is69InchScreen > 0;
}

static NSInteger is67InchScreenAndiPhone14Later = -1;
+ (BOOL)is67InchScreenAndiPhone14Later {
    if (is67InchScreenAndiPhone14Later < 0) {
        is67InchScreenAndiPhone14Later = CGSizeEqualToSize(CGSizeMake(DEVICE_WIDTH, DEVICE_HEIGHT), self.screenSizeFor67InchAndiPhone14Later) ? 1 : 0;
    }
    return is67InchScreenAndiPhone14Later > 0;
}

static NSInteger is67InchScreen = -1;
+ (BOOL)is67InchScreen {
    if (is67InchScreen < 0) {
        is67InchScreen = CGSizeEqualToSize(CGSizeMake(DEVICE_WIDTH, DEVICE_HEIGHT), self.screenSizeFor67Inch) ? 1 : 0;
    }
    return is67InchScreen > 0;
}

static NSInteger is65InchScreen = -1;
+ (BOOL)is65InchScreen {
    if (is65InchScreen < 0) {
        // Since iPhone XS Max、iPhone 11 Pro Max and iPhone XR share the same resolution, we have to distinguish them using the model identifiers
        // 由于 iPhone XS Max、iPhone 11 Pro Max 这两款机型和 iPhone XR 的屏幕宽高是一致的，我们通过机器 Identifier 加以区别
        is65InchScreen = (DEVICE_WIDTH == self.screenSizeFor65Inch.width && DEVICE_HEIGHT == self.screenSizeFor65Inch.height && !QMUIHelper.is61InchScreen) ? 1 : 0;
    }
    return is65InchScreen > 0;
}

static NSInteger is65InchScreenAndAir = -1;
+ (BOOL)is65InchScreenAndAir {
    if (is65InchScreenAndAir < 0) {
        is65InchScreenAndAir = (DEVICE_WIDTH == self.screenSizeFor65InchAndAir.width && DEVICE_HEIGHT == self.screenSizeFor65InchAndAir.height) ? 1 : 0;
    }
    return is65InchScreenAndAir > 0;
}

static NSInteger is63InchScreen = -1;
+ (BOOL)is63InchScreen {
    if (is63InchScreen < 0) {
        is63InchScreen = CGSizeEqualToSize(CGSizeMake(DEVICE_WIDTH, DEVICE_HEIGHT), self.screenSizeFor63Inch) ? 1 : 0;
    }
    return is63InchScreen > 0;
}

static NSInteger is61InchScreenAndiPhone14ProLater = -1;
+ (BOOL)is61InchScreenAndiPhone14ProLater {
    if (is61InchScreenAndiPhone14ProLater < 0) {
        is61InchScreenAndiPhone14ProLater = (DEVICE_WIDTH == self.screenSizeFor61InchAndiPhone14ProLater.width && DEVICE_HEIGHT == self.screenSizeFor61InchAndiPhone14ProLater.height) ? 1 : 0;
    }
    return is61InchScreenAndiPhone14ProLater > 0;
}

static NSInteger is61InchScreenAndiPhone12Later = -1;
+ (BOOL)is61InchScreenAndiPhone12Later {
    if (is61InchScreenAndiPhone12Later < 0) {
        is61InchScreenAndiPhone12Later = (DEVICE_WIDTH == self.screenSizeFor61InchAndiPhone12Later.width && DEVICE_HEIGHT == self.screenSizeFor61InchAndiPhone12Later.height) ? 1 : 0;
    }
    return is61InchScreenAndiPhone12Later > 0;
}

static NSInteger is61InchScreen = -1;
+ (BOOL)is61InchScreen {
    if (is61InchScreen < 0) {
        is61InchScreen = (DEVICE_WIDTH == self.screenSizeFor61Inch.width && DEVICE_HEIGHT == self.screenSizeFor61Inch.height && ([[QMUIHelper deviceModel] isEqualToString:@"iPhone11,8"] || [[QMUIHelper deviceModel] isEqualToString:@"iPhone12,1"])) ? 1 : 0;
    }
    return is61InchScreen > 0;
}

static NSInteger is58InchScreen = -1;
+ (BOOL)is58InchScreen {
    if (is58InchScreen < 0) {
        // Both iPhone XS and iPhone X share the same actual screen sizes, so no need to compare identifiers
        // iPhone XS 和 iPhone X 的物理尺寸是一致的，因此无需比较机器 Identifier
        is58InchScreen = (DEVICE_WIDTH == self.screenSizeFor58Inch.width && DEVICE_HEIGHT == self.screenSizeFor58Inch.height) ? 1 : 0;
    }
    return is58InchScreen > 0;
}

static NSInteger is55InchScreen = -1;
+ (BOOL)is55InchScreen {
    if (is55InchScreen < 0) {
        is55InchScreen = (DEVICE_WIDTH == self.screenSizeFor55Inch.width && DEVICE_HEIGHT == self.screenSizeFor55Inch.height) ? 1 : 0;
    }
    return is55InchScreen > 0;
}

static NSInteger is54InchScreen = -1;
+ (BOOL)is54InchScreen {
    if (is54InchScreen < 0) {
        is54InchScreen = (DEVICE_WIDTH == self.screenSizeFor54Inch.width && DEVICE_HEIGHT == self.screenSizeFor54Inch.height) ? 1 : 0;
    }
    return is54InchScreen > 0;
}

static NSInteger is47InchScreen = -1;
+ (BOOL)is47InchScreen {
    if (is47InchScreen < 0) {
        is47InchScreen = (DEVICE_WIDTH == self.screenSizeFor47Inch.width && DEVICE_HEIGHT == self.screenSizeFor47Inch.height) ? 1 : 0;
    }
    return is47InchScreen > 0;
}

static NSInteger is40InchScreen = -1;
+ (BOOL)is40InchScreen {
    if (is40InchScreen < 0) {
        is40InchScreen = (DEVICE_WIDTH == self.screenSizeFor40Inch.width && DEVICE_HEIGHT == self.screenSizeFor40Inch.height) ? 1 : 0;
    }
    return is40InchScreen > 0;
}

static NSInteger is35InchScreen = -1;
+ (BOOL)is35InchScreen {
    if (is35InchScreen < 0) {
        is35InchScreen = (DEVICE_WIDTH == self.screenSizeFor35Inch.width && DEVICE_HEIGHT == self.screenSizeFor35Inch.height) ? 1 : 0;
    }
    return is35InchScreen > 0;
}

+ (CGSize)screenSizeFor69Inch {
    return CGSizeMake(440, 956);
}

+ (CGSize)screenSizeFor67InchAndiPhone14Later {
    return CGSizeMake(430, 932);// iPhone 14 Pro Max
}

+ (CGSize)screenSizeFor67Inch {
    return CGSizeMake(428, 926);// iPhone 14 Plus、13 Pro Max、12 Pro Max
}

+ (CGSize)screenSizeFor65Inch {
    return CGSizeMake(414, 896);
}

+ (CGSize)screenSizeFor65InchAndAir {
    return CGSizeMake(420, 912);
}

+ (CGSize)screenSizeFor61InchAndiPhone14ProLater {
    return CGSizeMake(393, 852);
}

+ (CGSize)screenSizeFor61InchAndiPhone12Later {
    return CGSizeMake(390, 844);
}

+ (CGSize)screenSizeFor63Inch {
    return CGSizeMake(402, 874);
}

+ (CGSize)screenSizeFor61Inch {
    return CGSizeMake(414, 896);
}

+ (CGSize)screenSizeFor58Inch {
    return CGSizeMake(375, 812);
}

+ (CGSize)screenSizeFor55Inch {
    return CGSizeMake(414, 736);
}

+ (CGSize)screenSizeFor54Inch {
    return CGSizeMake(375, 812);
}

+ (CGSize)screenSizeFor47Inch {
    return CGSizeMake(375, 667);
}

+ (CGSize)screenSizeFor40Inch {
    return CGSizeMake(320, 568);
}

+ (CGSize)screenSizeFor35Inch {
    return CGSizeMake(320, 480);
}

static CGFloat preferredLayoutWidth = -1;
+ (CGFloat)preferredLayoutAsSimilarScreenWidthForIPad {
    if (preferredLayoutWidth < 0) {
        NSArray<NSNumber *> *widths = @[@([self screenSizeFor65Inch].width),
                                        @([self screenSizeFor58Inch].width),
                                        @([self screenSizeFor40Inch].width)];
        preferredLayoutWidth = SCREEN_WIDTH;
        CGFloat windowWidth = 0;
        UIWindowScene *windowScene = QMUIHelper.qmui_activeWindowScene;
        if (windowScene) {
            windowWidth = CGRectGetWidth(windowScene.coordinateSpace.bounds);
        } else {
            UIWindow *window = UIApplication.sharedApplication.delegate.window ?: [[UIWindow alloc] init];// 新 init 出来的 window 自动被设置为当前 App 的宽度
            windowWidth = CGRectGetWidth(window.bounds);
        }
        for (NSInteger i = 0; i < widths.count; i++) {
            if (windowWidth <= widths[i].qmui_CGFloatValue) {
                preferredLayoutWidth = widths[i].qmui_CGFloatValue;
                continue;
            }
        }
    }
    return preferredLayoutWidth;
}

+ (UIEdgeInsets)safeAreaInsetsForDeviceWithNotch {
    if (![self isNotchedScreen]) {
        return UIEdgeInsetsZero;
    }
    
    if ([self isIPad]) {
        UIEdgeInsets insets = UIEdgeInsetsMake(24, 0, 20, 0);
        if (@available(iOS 18.0, *)) {
            insets.bottom = 25;
        }
        if (@available(iOS 26.0, *)) {
            // 这些值是新外观下的表现，必须以 IS_LIQUID_GLASS 为准而非系统版本：
            // 业务可能在 iOS 26+ 上运行时切换回旧外观，此时应保持上面的旧版数值。
            if (IS_LIQUID_GLASS) {
                insets.top = 32;
                if (IS_STAGE_MANAGER_IPAD) {
                    insets.top = 10;
                    insets.bottom = 10;
                } else {
                    insets.bottom = 20;
                }
            }
        }
        return insets;
    }
    
    static NSDictionary<NSString *, NSDictionary<NSNumber *, NSValue *> *> *dict;
    if (!dict) {
        dict = @{
            // iPhone 18 Pro / Pro Max（iPhone19,2 / iPhone19,3 / iPhone19,7，iOS 27.0 实测）。
            // 竖屏：状态栏 62（safeArea top 116 - 导航栏 54）、Home Indicator 34（bottom 83 - tabBar 49）。
            // 横屏：灵动岛两侧各 62、底部 Home Indicator 21（实测含栏的运行时 insets 为 {78, 62, 64, 62}，78 = 24 + 导航栏 54，64 = 43 + 21）。
            // 横屏左右对称是本代与此前机型（左 59/62、右 59/62 但不对称场景）的差异点，注意此前机型的 LandscapeLeft 值即为此对称结构。
            @"iPhone19,2": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(62, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 62, 21, 62)],
            },
            @"iPhone19,3": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(62, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 62, 21, 62)],
            },
            @"iPhone19,7": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(62, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 62, 21, 62)],
            },
            // iPhone Duo（iPhone19,4 / iOS 27.1 实测）。竖屏值取自内屏竖屏（唯一保留横向栏的姿态）：状态栏 24、Home Indicator 34。
            // 注意 Duo 大部分姿态下系统栏纵向排列在侧边（实测侧边栏宽约 84，分屏时可能在左缘），safeAreaInsets.bottom 在纵向栏姿态下会失真，
            // 因此横屏值无法以静态表准确表达，仅作兜底，Duo 上的布局应以运行时 safeAreaInsets 为准。
            @"iPhone19,4": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(24, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 0, 21, 0)],
            },
            // iPhone 16 Pro
            @"iPhone17,1": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(62, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 62, 21, 62)],
            },
            @"iPhone17,1-Zoom": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(49, 0, 27, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 49, 21, 49)],
            },
            // iPhone 16 Pro Max
            @"iPhone17,2": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(62, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 62, 21, 62)],
            },
            @"iPhone17,2-Zoom": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(53, 0, 29, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 53, 21, 53)],
            },
            // iPhone 16
            @"iPhone17,3": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(59, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 59, 21, 59)],
            },
            @"iPhone17,3-Zoom": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(48, 0, 27 + PixelOne * 2, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 48, 21, 48)],
            },
            // iPhone 16 Plus
            @"iPhone17,4": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(59, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 59, 21, 59)],
            },
            @"iPhone17,4-Zoom": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(51, 0, 31, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 51, 21, 51)],
            },
            // iPhone 16e
            @"iPhone17,5": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(47, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 47, 21, 47)],
            },
            @"iPhone17,5-Zoom": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(39, 0, 28, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 39, 21, 39)],
            },
            // iPhone 15 Pro
            @"iPhone16,1": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(59, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 59, 21, 59)],
            },
            @"iPhone16,1-Zoom": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(48, 0, 28, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 48, 21, 48)],
            },
            // iPhone 15 Pro Max
            @"iPhone16,2": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(59, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 59, 21, 59)],
            },
            @"iPhone16,2-Zoom": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(51, 0, 31, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 51, 21, 51)],
            },
            // iPhone 15
            @"iPhone15,4": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(47, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 47, 21, 47)],
            },
            @"iPhone15,4-Zoom": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(48, 0, 28, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 48, 21, 48)],
            },
            // iPhone 15 Plus
            @"iPhone15,5": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(47, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 47, 21, 47)],
            },
            @"iPhone15,5-Zoom": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(41, 0, 30, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 41, 21, 41)],
            },
            // iPhone 14
            @"iPhone14,7": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(47, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 47, 21, 47)],
            },
            @"iPhone14,7-Zoom": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(48, 0, 28, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 48, 21, 48)],
            },
            // iPhone 14 Plus
            @"iPhone14,8": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(47, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 47, 21, 47)],
            },
            // iPhone 14 Plus
            @"iPhone14,8-Zoom": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(41, 0, 30, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 41, 21, 41)],
            },
            // iPhone 14 Pro
            @"iPhone15,2": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(59, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 59, 21, 59)],
            },
            @"iPhone15,2-Zoom": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(48, 0, 28, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 48, 21, 48)],
            },
            // iPhone 14 Pro Max
            @"iPhone15,3": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(59, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 59, 21, 59)],
            },
            @"iPhone15,3-Zoom": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(51, 0, 31, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 51, 21, 51)],
            },
            
            // iPhone 13 mini
            @"iPhone14,4": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(50, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 50, 21, 50)],
            },
            @"iPhone14,4-Zoom": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(43, 0, 29, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 43, 21, 43)],
            },
            // iPhone 13
            @"iPhone14,5": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(47, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 47, 21, 47)],
            },
            @"iPhone14,5-Zoom": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(39, 0, 28, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 39, 21, 39)],
            },
            // iPhone 13 Pro
            @"iPhone14,2": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(47, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 47, 21, 47)],
            },
            @"iPhone14,2-Zoom": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(39, 0, 28, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 39, 21, 39)],
            },
            // iPhone 13 Pro Max
            @"iPhone14,3": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(47, 0, 34, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 47, 21, 47)],
            },
            @"iPhone14,3-Zoom": @{
                @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(41, 0, 29 + 2.0 / 3.0, 0)],
                @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 41, 21, 41)],
            },
            
            
            // iPhone 12 mini
            @"iPhone13,1": @{
                    @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(50, 0, 34, 0)],
                    @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 50, 21, 50)],
            },
            @"iPhone13,1-Zoom": @{
                    @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(43, 0, 29, 0)],
                    @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 43, 21, 43)],
            },
            // iPhone 12
            @"iPhone13,2": @{
                    @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(47, 0, 34, 0)],
                    @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 47, 21, 47)],
            },
            @"iPhone13,2-Zoom": @{
                    @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(39, 0, 28, 0)],
                    @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 39, 21, 39)],
            },
            // iPhone 12 Pro
            @"iPhone13,3": @{
                    @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(47, 0, 34, 0)],
                    @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 47, 21, 47)],
            },
            @"iPhone13,3-Zoom": @{
                    @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(39, 0, 28, 0)],
                    @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 39, 21, 39)],
            },
            // iPhone 12 Pro Max
            @"iPhone13,4": @{
                    @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(47, 0, 34, 0)],
                    @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 47, 21, 47)],
            },
            @"iPhone13,4-Zoom": @{
                    @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(41, 0, 29 + 2.0 / 3.0, 0)],
                    @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 41, 21, 41)],
            },
            
            
            // iPhone 11
            @"iPhone12,1": @{
                    @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(48, 0, 34, 0)],
                    @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 48, 21, 48)],
            },
            @"iPhone12,1-Zoom": @{
                    @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(44, 0, 31, 0)],
                    @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 44, 21, 44)],
            },
            // iPhone 11 Pro Max
            @"iPhone12,5": @{
                    @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(44, 0, 34, 0)],
                    @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 44, 21, 44)],
            },
            @"iPhone12,5-Zoom": @{
                    @(UIInterfaceOrientationPortrait): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(40, 0, 30 + 2.0 / 3.0, 0)],
                    @(UIInterfaceOrientationLandscapeLeft): [NSValue valueWithUIEdgeInsets:UIEdgeInsetsMake(0, 40, 21, 40)],
            },
        };
    }
    
    NSString *deviceKey = [QMUIHelper deviceModel];
    if (!dict[deviceKey]) {
        deviceKey = @"iPhone17,1";// 默认按最新的机型处理，因为新出的设备肯定更大概率与上一代设备相似
    }
    if ([QMUIHelper isZoomedMode]) {
        NSString *deviceKeyZoomed = [NSString stringWithFormat:@"%@-Zoom", deviceKey];
        if ([dict.allKeys containsObject:deviceKeyZoomed]) {
            deviceKey = deviceKeyZoomed;
        }
    }
    
    NSNumber *orientationKey = nil;
    UIInterfaceOrientation orientation = QMUIHelper.qmui_interfaceOrientation;
    switch (orientation) {
        case UIInterfaceOrientationLandscapeLeft:
        case UIInterfaceOrientationLandscapeRight:
            orientationKey = @(UIInterfaceOrientationLandscapeLeft);
            break;
        default:
            orientationKey = @(UIInterfaceOrientationPortrait);
            break;
    }
    
    UIEdgeInsets insets = dict[deviceKey][orientationKey].UIEdgeInsetsValue;
    if (orientation == UIInterfaceOrientationPortraitUpsideDown) {
        insets = UIEdgeInsetsMake(insets.bottom, insets.left, insets.top, insets.right);
    } else if (orientation == UIInterfaceOrientationLandscapeRight) {
        insets = UIEdgeInsetsMake(insets.top, insets.right, insets.bottom, insets.left);
    }
    return insets;
}

static NSInteger isHighPerformanceDevice = -1;
+ (BOOL)isHighPerformanceDevice {
    if (isHighPerformanceDevice < 0) {
        NSString *model = [QMUIHelper deviceModel];
        NSString *identifier = [model qmui_stringMatchedByPattern:@"\\d+"];
        NSInteger version = identifier.integerValue;
        if (IS_IPAD) {
            isHighPerformanceDevice = version >= 5 ? 1 : 0;// iPad Air 2
        } else {
            isHighPerformanceDevice = version >= 10 ? 1 : 0;// iPhone 8
        }
    }
    return isHighPerformanceDevice > 0;
}

+ (BOOL)isZoomedMode {
    if (!IS_IPHONE) {
        return NO;
    }
    
    CGFloat nativeScale = UIScreen.mainScreen.nativeScale;
    CGFloat scale = UIScreen.mainScreen.scale;
    
    // 对于所有的 Plus 系列 iPhone，屏幕物理像素低于软件层面的渲染像素，不管标准模式还是放大模式，nativeScale 均小于 scale，所以需要特殊处理才能准确区分放大模式
    // https://www.paintcodeapp.com/news/ultimate-guide-to-iphone-resolutions
    BOOL shouldBeDownsampledDevice = CGSizeEqualToSize(UIScreen.mainScreen.nativeBounds.size, CGSizeMake(1080, 1920));
    if (shouldBeDownsampledDevice) {
        scale /= 1.15;
    }
    
    return nativeScale > scale;
}

+ (BOOL)isDynamicIslandDevice {
    if (!IS_IPHONE) return NO;
    NSString *deviceName = QMUIHelper.deviceName;
    if ([deviceName containsString:@"iPhone 16e"]) return NO;
    return [@[
        @"iPhone 14 Pro",
        @"iPhone 15",
        @"iPhone 16",
        @"iPhone 17",
        @"iPhone 18",
        @"iPhone Air",
        @"iPhone Duo",// 外屏摄像头区域会扩展为灵动岛（Live Activity），HIG Designing for iPhone Duo 有明确说明
    ] qmui_firstMatchWithBlock:^BOOL(NSString *item) {
        return [QMUIHelper.deviceName hasPrefix:item];
    }];
}

static NSInteger isFoldableDevice = -1;
+ (BOOL)isFoldableDevice {
    if (isFoldableDevice < 0) {
        // 折叠屏设备暂时只有 iPhone 系列，后续若有折叠 iPad 需要在这里补充机型
        if (!IS_IPHONE) {
            isFoldableDevice = 0;
        } else {
            isFoldableDevice = [@[
                @"iPhone Duo",
            ] qmui_firstMatchWithBlock:^BOOL(NSString *item) {
                // 用 hasPrefix 而不是 isEqualToString，因为模拟器的 deviceName 会以“ Simulator”结尾
                return [QMUIHelper.deviceName hasPrefix:item];
            }] ? 1 : 0;
        }
    }
    return isFoldableDevice > 0;
}

- (void)handleAppSizeWillChange:(NSNotification *)notification {
    preferredLayoutWidth = -1;
}

+ (CGSize)applicationSize {
    // 以当前 windowScene 的大小作为 App 的运行区域，可正确反映 iPad 分屏、台前调度下的实际大小
    CGSize applicationSize = QMUIHelper.qmui_activeWindowScene.coordinateSpace.bounds.size;
    if (CGSizeEqualToSize(applicationSize, CGSizeZero)) {
        // scene 尚未连接时（例如 didFinishLaunching 阶段）用 window 的大小兜底
        UIWindow *window = UIApplication.sharedApplication.delegate.window;
        if (window) {
            applicationSize = window.bounds.size;
        } else {
            BeginIgnoreDeprecatedWarning
            applicationSize = UIScreen.mainScreen.bounds.size;
            EndIgnoreDeprecatedWarning
        }
    }
    return applicationSize;
}

+ (CGFloat)statusBarHeightConstant {
    NSString *deviceModel = [QMUIHelper deviceModel];
    
    // iPhone 18 Pro / Pro Max 实测（iOS 27.0）：竖屏状态栏区域高 62（safeArea top 116 - 导航栏 54）、横屏高 24（safeArea top 78 - 导航栏 54），
    // 而 statusBarManager.statusBarFrame 竖屏只返回 54、横屏返回 20，均不准确，需在通用逻辑前短路
    if ([deviceModel isEqualToString:@"iPhone19,2"] || [deviceModel isEqualToString:@"iPhone19,3"] || [deviceModel isEqualToString:@"iPhone19,7"]) {
        return IS_LANDSCAPE ? 24 : 62;
    }
    
    if ([QMUIHelper isFoldableDevice]) {
        // iPhone Duo 实测（iPhone19,4 / iOS 27.1）：状态栏在多数姿态下纵向排列在屏幕侧边，statusBarFrame 退化为高度 2，不可取；
        // 唯一保留横向栏的姿态（内屏竖屏）实测状态栏高度为 24。其他姿态下该常量无意义，布局请改用运行时 safeAreaInsets。
        return 24;
    }
    
    UIStatusBarManager *statusBarManager = QMUIHelper.qmui_activeWindowScene.statusBarManager;
    if (statusBarManager && !statusBarManager.isStatusBarHidden) {
        return CGRectGetHeight(statusBarManager.statusBarFrame);
    }
    
    if (IS_IPAD) {
        return IS_NOTCHED_SCREEN ? 24 : 20;
    }
    if (!IS_NOTCHED_SCREEN) {
        return 20;
    }
    if (IS_LANDSCAPE) {
        return 0;
    }
    if ([deviceModel isEqualToString:@"iPhone12,1"]) {
        // iPhone 11
        return 48;
    }
    if ([QMUIHelper isDynamicIslandDevice]) {
        return 54;
    }
    if (IS_61INCH_SCREEN_AND_IPHONE12 || IS_67INCH_SCREEN) {
        return 47;
    }
    return IS_54INCH_SCREEN ? 50 : 44;
}

+ (CGFloat)navigationBarMaxYConstant {
    CGFloat result = QMUIHelper.statusBarHeightConstant;
    NSString *deviceModel = [QMUIHelper deviceModel];
    if ([deviceModel isEqualToString:@"iPhone19,2"] || [deviceModel isEqualToString:@"iPhone19,3"] || [deviceModel isEqualToString:@"iPhone19,7"]) {
        // 关闭液态玻璃后的竖屏实测（iOS 27.0）：导航栏 y = 56.333、高 44，maxY = 100.333，
        // 与 iPhone 16 Pro / iPhone 17 系列的非液态玻璃规律一致（导航栏向上插入状态栏区域）。
        // 注意这里不能从 result 起算：statusBarHeightConstant 对这几个机型返回的是顶部安全区 62，而不是状态栏自身高度 54。
        if (!IS_LIQUID_GLASS && !IS_LANDSCAPE) {
            return 100 + PixelOne;// 100.333 = 状态栏 54 + 2.333 + 导航栏 44
        }
        // 液态玻璃实测（iOS 27.0）：导航栏高 54，竖屏 maxY = 62 + 54 = 116，横屏 maxY = 24 + 54 = 78。
        // 关闭液态玻璃的横屏表现未实测，暂一并沿用这里的值。
        return result + 54;
    }
    if ([QMUIHelper isFoldableDevice]) {
        // iPhone Duo 实测（iPhone19,4 / iOS 27.1，内屏竖屏横向栏姿态）：导航栏高度 58，maxY = 状态栏 24 + 58 = 82。
        // 其余姿态下系统栏纵向排列在侧边，该常量无意义。
        return result + 58;
    }
    if (IS_IPAD) {
        result += IS_LIQUID_GLASS ? 54 : 50;// 对 tabBar 被放在 navbar 的场景不准确，先简单忽略那种场景，因为需要运行时才知道
    } else if (IS_LANDSCAPE) {
        result += PreferredValueForVisualDevice(44, 32);
    } else {
        result += IS_LIQUID_GLASS ? 54 : 44;
        if ([@[
            @"iPhone 16 Pro",
            @"iPhone 17",
        ] qmui_firstMatchWithBlock:^BOOL(NSString *item) {
            return [QMUIHelper.deviceName hasPrefix:item];
        }]) {
            if (IS_LIQUID_GLASS) {
                result += 62;
            } else {
                result += 2 + PixelOne;// 56.333
            }
        } else if ([@[
            @"iPhone Air",
        ] qmui_firstMatchWithBlock:^BOOL(NSString *item) {
            return [QMUIHelper.deviceName hasPrefix:item];
        }]) {
            if (IS_LIQUID_GLASS) {
                result += 68;
            } else {
                result += 8 + PixelOne;// 62.333
            }
        } else if (QMUIHelper.isDynamicIslandDevice) {
            if (IS_LIQUID_GLASS) {
                result += 59;
            } else {
                result -= PixelOne;// 53.667
            }
        }
    }
    return result;
}

static NSInteger kLiquidGlassEnabled = -1;
static BOOL (^kLiquidGlassEnabledProvider)(void);

+ (void)setQmui_liquidGlassEnabledProvider:(BOOL (^)(void))qmui_liquidGlassEnabledProvider {
    kLiquidGlassEnabledProvider = [qmui_liquidGlassEnabledProvider copy];
}

+ (BOOL (^)(void))qmui_liquidGlassEnabledProvider {
    return kLiquidGlassEnabledProvider;
}

+ (BOOL)liquidGlassEnabled {
    // 业务注入的判定优先，且每次都实时求值：业务的注入时机可能晚于 QMUI 内部某些读取点，缓存会把注入前的错误值永久固化。
    if (kLiquidGlassEnabledProvider) {
        return kLiquidGlassEnabledProvider();
    }
    if (kLiquidGlassEnabled < 0) {
#ifdef IOS26_SDK_ALLOWED
        if (@available(iOS 27.0, *)) {
            // iOS 27 起 UIDesignRequiresCompatibility 已被系统移除，不能再读它：实测 iOS 27.2 下即便 Info.plist 里仍写着该 key 为 YES，UI 依然是液态玻璃（navigationBar 的 view 层级里照样有 NavigationBarPlatterContainer）。
            // 若继续读该 key，则「Info.plist 残留该 key + iOS 27」的组合会让 QMUI 误判为未开启液态玻璃，进而使所有 IS_LIQUID_GLASS 分支走错边，例如上面 navigationBarMaxYConstant 的高度计算会直接导致布局错位。
            kLiquidGlassEnabled = 1;
        } else if (@available(iOS 26.0, *)) {
            // 仅 iOS 26.x 支持通过该 key 整体回退旧设计
            BOOL disabled = [NSBundle.mainBundle.infoDictionary[@"UIDesignRequiresCompatibility"] boolValue];
            kLiquidGlassEnabled = disabled ? 0 : 1;
        } else {
            kLiquidGlassEnabled = 0;
        }
#else
        kLiquidGlassEnabled = 0;
#endif
    }
    return kLiquidGlassEnabled > 0;
}

@end

@implementation QMUIHelper (UIApplication)

+ (void)dimmedApplicationWindow {
    UIWindow *window = UIApplication.sharedApplication.delegate.window;
    window.tintAdjustmentMode = UIViewTintAdjustmentModeDimmed;
    [window tintColorDidChange];
}

+ (void)resetDimmedApplicationWindow {
    UIWindow *window = UIApplication.sharedApplication.delegate.window;
    window.tintAdjustmentMode = UIViewTintAdjustmentModeAutomatic;
    [window tintColorDidChange];
}

- (void)handleAppWillEnterForeground:(NSNotification *)notification {
    QMUIHelper.sharedInstance.shouldPreventAppearanceUpdating = NO;
}

- (void)handleAppEnterBackground:(NSNotification *)notification {
    QMUIHelper.sharedInstance.shouldPreventAppearanceUpdating = YES;
}

+ (BOOL)canUpdateAppearance {
    // 当配置表被触发时，尚未走到 handleAppDidFinishLaunching，而由于 Objective-C 的 BOOL 类型默认是 NO，所以这里刚好会返回 YES。至于 App 完全启动完成后，就由 notification 的回调来管理 shouldPreventAppearanceUpdating 的值。
    BOOL shouldPrevent = QMUIHelper.sharedInstance.shouldPreventAppearanceUpdating;
    if (shouldPrevent) {
        return NO;
    }
    return YES;
}

@end

@implementation QMUIHelper (UIScene)

+ (UIWindowScene *)qmui_activeWindowScene {
    UIWindowScene *foregroundInactiveScene = nil;
    UIWindowScene *firstScene = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        UIWindowScene *windowScene = (UIWindowScene *)scene;
        if (windowScene.activationState == UISceneActivationStateForegroundActive) {
            return windowScene;
        }
        if (!foregroundInactiveScene && windowScene.activationState == UISceneActivationStateForegroundInactive) {
            foregroundInactiveScene = windowScene;
        }
        if (!firstScene) {
            firstScene = windowScene;
        }
    }
    return foregroundInactiveScene ?: firstScene;
}

+ (UIWindow *)qmui_keyWindow {
    UIWindow *keyWindow = self.qmui_activeWindowScene.keyWindow;
    if (keyWindow) return keyWindow;
    for (UIWindow *window in self.qmui_allWindows) {
        if (window.isKeyWindow) return window;
    }
    return nil;
}

+ (NSArray<UIWindow *> *)qmui_allWindows {
    NSMutableArray<UIWindow *> *windows = [[NSMutableArray alloc] init];
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        [windows addObjectsFromArray:((UIWindowScene *)scene).windows];
    }
    return windows.copy;
}

+ (UIInterfaceOrientation)qmui_interfaceOrientation {
    UIWindowScene *windowScene = self.qmui_activeWindowScene;
    if (windowScene) {
        return windowScene.interfaceOrientation;
    }
    switch (UIDevice.currentDevice.orientation) {
        case UIDeviceOrientationPortrait:
            return UIInterfaceOrientationPortrait;
        case UIDeviceOrientationPortraitUpsideDown:
            return UIInterfaceOrientationPortraitUpsideDown;
        case UIDeviceOrientationLandscapeLeft:
            return UIInterfaceOrientationLandscapeRight;
        case UIDeviceOrientationLandscapeRight:
            return UIInterfaceOrientationLandscapeLeft;
        default:
            return UIInterfaceOrientationUnknown;
    }
}

+ (CGFloat)qmui_statusBarHeight {
    UIStatusBarManager *statusBarManager = self.qmui_activeWindowScene.statusBarManager;
    if (!statusBarManager || statusBarManager.isStatusBarHidden) return 0;
    return CGRectGetHeight(statusBarManager.statusBarFrame);
}

#pragma mark - iPhone Duo 系统竖栏

/// 系统竖栏按钮列宽度，与系统栏按钮外框一致（iPhone Duo 外屏实测 48pt）。
static const CGFloat QMUIVerticalBarColumnWidth = 48;

/// 系统竖栏按钮列在「远离摄像头」那一端距 window 边缘的距离（iPhone Duo 外屏实测：摄像头在上时，按钮列底边距屏幕底边 24pt）。
/// 这一端系统没有可用的 API：竖栏场景下 safeAreaInsets.bottom 等于整个 view 的高度，layoutRegion 在该端也只返回圆角避让值，只能用实测值。
static const CGFloat QMUIVerticalBarColumnFarEndMargin = 24;

+ (CGRect)qmui_verticalBarColumnRectInWindow:(UIWindow *)window {
    if (!window) return CGRectNull;
#ifdef IOS27_1_SDK_ALLOWED
    if (@available(iOS 27.1, *)) {
        // 1. 竖栏在哪一侧。Unspecified 表示当前设备 / 姿态不使用竖栏
        UIVerticalBarEdge edge = window.traitCollection.verticalBarEdge;
        if (edge == UIVerticalBarEdgeUnspecified) return CGRectNull;

        // 2. 用系统的栏布局区域算出按钮列的左右。
        //    该 API 不会自动判断竖栏在哪一侧，必须把第 1 步的结果传进去，否则会在另一侧算出一个并不存在的列
        NSDirectionalRectEdge directionalEdge = edge == UIVerticalBarEdgeLeading ? NSDirectionalRectEdgeLeading : NSDirectionalRectEdgeTrailing;
        UIViewLayoutRegion *region = [UIViewLayoutRegion layoutRegionForBarOnDirectionalEdge:directionalEdge extent:QMUIVerticalBarColumnWidth];
        UIEdgeInsets insets = [window edgeInsetsForLayoutRegion:region];
        CGFloat minX = insets.left;
        CGFloat width = CGRectGetWidth(window.bounds) - insets.left - insets.right;

        // 3. 上下：按钮列紧挨着系统占用区（摄像头 + 竖排状态栏），另一端距 window 边缘固定 24pt。
        //    摄像头不一定在上方，例如外屏横屏时把设备转 180°，摄像头会转到右下角，此时按钮列要从上往下排到占用区为止。
        CGFloat windowHeight = CGRectGetHeight(window.bounds);
        CGFloat minY = insets.top;
        CGFloat maxY = windowHeight - QMUIVerticalBarColumnFarEndMargin;
        CGRect occupiedRect = [self qmui_verticalBarSystemOccupiedRectInWindow:window];
        if (!CGRectIsNull(occupiedRect)) {
            BOOL occupiedAtTop = CGRectGetMidY(occupiedRect) < windowHeight / 2;
            if (occupiedAtTop) {
                minY = CGRectGetMaxY(occupiedRect);
            } else {
                minY = QMUIVerticalBarColumnFarEndMargin;
                maxY = CGRectGetMinY(occupiedRect);
            }
        }

        if (width <= 0 || maxY <= minY) return CGRectNull;
        return CGRectMake(minX, minY, width, maxY - minY);
    }
#endif
    return CGRectNull;
}

+ (CGRect)qmui_verticalBarSystemOccupiedRectInWindow:(UIWindow *)window {
    if (!window) return CGRectNull;
#ifdef IOS27_1_SDK_ALLOWED
    if (@available(iOS 27.1, *)) {
        UIVerticalBarEdge edge = window.traitCollection.verticalBarEdge;
        if (edge == UIVerticalBarEdgeUnspecified) return CGRectNull;

        // verticalBarEdge 是 Leading / Trailing 这种方向语义，LTR 下 Trailing 为右，RTL 下按布局方向反转。
        // 官方说竖栏始终在设备同一侧、只有内容镜像，RTL 下这里的换算尚未验证。
        BOOL rtl = window.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
        BOOL onRight = (edge == UIVerticalBarEdgeTrailing) != rtl;

        // 外屏竖屏时系统会报告两块遮挡区域：摄像头的小圆，以及包住它的「摄像头 + 竖排状态栏」整块。
        // 两者都贴着竖栏一侧的屏幕边缘（小圆被大块完全包含），求并集即为整块。
        // 不贴边的遮挡区域（如内屏 FaceTime 摄像头）不属于竖栏，排除掉。
        CGRect result = CGRectNull;
        for (UIViewReservedRegion *region in [window reservedRegionsOfKind:UIViewReservedRegionKind.occlusionRegionKind]) {
            if (!region.isActive) continue;
            BOOL touchesEdge = onRight ? CGRectGetMaxX(region.frame) >= CGRectGetMaxX(window.bounds) - 0.5
                                       : CGRectGetMinX(region.frame) <= CGRectGetMinX(window.bounds) + 0.5;
            if (touchesEdge) result = CGRectUnion(result, region.frame);
        }
        return result;
    }
#endif
    return CGRectNull;
}

static const CGFloat QMUIBottomSheetMaximumWidth = 568;

+ (CGFloat)qmui_bottomSheetMaximumWidthInWindow:(UIWindow *)window {
    if (!QMUIHelper.isFoldableDevice || !window) return QMUIBottomSheetMaximumWidth;
    CGRect bounds = window.bounds;
    // 用窗口几何而不是 sizeClass 判断：内屏竖屏与内屏横屏的 sizeClass 同为 Regular/Regular，区分不出来。
    BOOL landscape = CGRectGetWidth(bounds) > CGRectGetHeight(bounds);
    // 全屏口径：窗口宽度与屏幕宽度一致，也即 App 独占整块屏幕
    BOOL fullscreen = CGRectGetWidth(window.windowScene.screen.bounds) == CGRectGetWidth(bounds);
    return landscape && fullscreen ? QMUIBottomSheetMaximumWidth : CGFLOAT_MAX;
}

@end

@implementation QMUIHelper (Animation)

+ (void)executeAnimationBlock:(__attribute__((noescape)) void (^)(void))animationBlock completionBlock:(__attribute__((noescape)) void (^)(void))completionBlock {
    if (!animationBlock) return;
    [CATransaction begin];
    [CATransaction setCompletionBlock:completionBlock];
    animationBlock();
    [CATransaction commit];
}

@end

@implementation QMUIHelper (SystemVersion)

+ (NSInteger)numbericOSVersion {
    NSString *OSVersion = [[UIDevice currentDevice] systemVersion];
    NSArray *OSVersionArr = [OSVersion componentsSeparatedByString:@"."];
    
    NSInteger numbericOSVersion = 0;
    NSInteger pos = 0;
    
    while ([OSVersionArr count] > pos && pos < 3) {
        numbericOSVersion += ([[OSVersionArr objectAtIndex:pos] integerValue] * pow(10, (4 - pos * 2)));
        pos++;
    }
    
    return numbericOSVersion;
}

+ (NSComparisonResult)compareSystemVersion:(NSString *)currentVersion toVersion:(NSString *)targetVersion {
    return [currentVersion compare:targetVersion options:NSNumericSearch];
}

+ (BOOL)isCurrentSystemAtLeastVersion:(NSString *)targetVersion {
    return [QMUIHelper compareSystemVersion:[[UIDevice currentDevice] systemVersion] toVersion:targetVersion] == NSOrderedSame || [QMUIHelper compareSystemVersion:[[UIDevice currentDevice] systemVersion] toVersion:targetVersion] == NSOrderedDescending;
}

+ (BOOL)isCurrentSystemLowerThanVersion:(NSString *)targetVersion {
    return [QMUIHelper compareSystemVersion:[[UIDevice currentDevice] systemVersion] toVersion:targetVersion] == NSOrderedAscending;
}

@end

@implementation QMUIHelper (Text)

+ (CGFloat)baselineOffsetWhenVerticalAlignCenterInHeight:(CGFloat)height withFont:(UIFont *)font {
    CGFloat capHeightCenter = height + font.descender - font.capHeight / 2;
    CGFloat verticalCenter = height / 2;// 以这一点为中心点
    CGFloat baselineOffset = capHeightCenter - verticalCenter;
    // ≤ iOS 16.3.1 的设备上，1pt baseline 会让文本向上移动 2pt，≥ iOS 16.4 均为 1:1 移动。
    if (@available(iOS 16.4, *)) {
    } else {
        baselineOffset = baselineOffset / 2;
    }
    return baselineOffset;
}

@end

@implementation QMUIHelper

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        [QMUIHelper sharedInstance];// 确保内部的变量、notification 都正确配置
    });
}

+ (instancetype)sharedInstance {
    static dispatch_once_t onceToken;
    static QMUIHelper *instance = nil;
    dispatch_once(&onceToken,^{
        instance = [[super allocWithZone:NULL] init];
        // 先设置默认值，不然可能变量的指针地址错误
        instance.keyboardVisible = NO;
        instance.lastKeyboardHeight = 0;
        instance.lastOrientationChangedByHelper = UIDeviceOrientationUnknown;
        
        [[NSNotificationCenter defaultCenter] addObserver:instance selector:@selector(handleKeyboardWillShow:) name:UIKeyboardWillShowNotification object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:instance selector:@selector(handleKeyboardWillHide:) name:UIKeyboardWillHideNotification object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:instance selector:@selector(handleAppSizeWillChange:) name:QMUIAppSizeWillChangeNotification object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:instance selector:@selector(handleDeviceOrientationNotification:) name:UIDeviceOrientationDidChangeNotification object:nil];
        
        [[NSNotificationCenter defaultCenter] addObserver:instance selector:@selector(handleAppWillEnterForeground:) name:UIApplicationWillEnterForegroundNotification object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:instance selector:@selector(handleAppEnterBackground:) name:UIApplicationDidEnterBackgroundNotification object:nil];
    });
    return instance;
}

+ (id)allocWithZone:(struct _NSZone *)zone{
    return [self sharedInstance];
}

- (void)dealloc {
    // QMUIHelper 若干个分类里有用到消息监听，所以在 dealloc 的时候注销一下
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

static NSMutableSet<NSString *> *executedIdentifiers;
+ (BOOL)executeBlock:(void (NS_NOESCAPE ^)(void))block oncePerIdentifier:(NSString *)identifier {
    if (!block || identifier.length <= 0) return NO;
    @synchronized (self) {
        if (!executedIdentifiers) {
            executedIdentifiers = NSMutableSet.new;
        }
        if (![executedIdentifiers containsObject:identifier]) {
            [executedIdentifiers addObject:identifier];
            block();
            return YES;
        }
        return NO;
    }
}

+ (CALayerContentsGravity)layerContentsGravityWithContentMode:(UIViewContentMode)contentMode {
    NSDictionary<NSNumber *, CALayerContentsGravity> *relationship = @{
        @(UIViewContentModeScaleToFill):        kCAGravityResize,
        @(UIViewContentModeScaleAspectFit):     kCAGravityResizeAspect,
        @(UIViewContentModeScaleAspectFill):    kCAGravityResizeAspectFill,
        @(UIViewContentModeCenter):             kCAGravityCenter,
        @(UIViewContentModeTop):                kCAGravityBottom,
        @(UIViewContentModeBottom):             kCAGravityTop,
        @(UIViewContentModeLeft):               kCAGravityLeft,
        @(UIViewContentModeRight):              kCAGravityRight,
        @(UIViewContentModeTopLeft):            kCAGravityBottomLeft,
        @(UIViewContentModeTopRight):           kCAGravityBottomRight,
        @(UIViewContentModeBottomLeft):         kCAGravityTopLeft,
        @(UIViewContentModeBottomRight):        kCAGravityTopRight
    };
    return relationship[@(contentMode)] ?: kCAGravityCenter;
}

@end
