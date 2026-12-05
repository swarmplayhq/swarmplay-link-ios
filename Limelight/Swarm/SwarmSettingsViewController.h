//
//  SwarmSettingsViewController.h
//  SwarmPlay Link
//
//  Settings, simplified like PlayStation Remote Play's: Quality, Frame rate, Touch controls and
//  Haptics up front, everything else under Advanced. Changes are saved as soon as they're made.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface SwarmSettingsViewController : NSObject

/// The settings in their own navigation stack, ready to present.
+ (UINavigationController*)navigationControllerWithSettings;
/// The same, opened on Advanced (for CI's screenshots).
+ (UINavigationController*)navigationControllerWithAdvanced;
/// The same, opened on Quality's choices (for CI's screenshots).
+ (UINavigationController*)navigationControllerWithQuality;

@end

NS_ASSUME_NONNULL_END
