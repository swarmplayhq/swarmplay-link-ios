//
//  SwarmSheets.h
//  SwarmPlay Link
//
//  SwarmPlay Link's full-screen moments: pairing with a big PIN, and the one screen that explains
//  Tailscale when the PC is only reachable through it.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// A blurred full-screen backdrop with one centered panel holding a vertical stack.
@interface SwarmPanelViewController : UIViewController
@property (nonatomic, readonly) UIStackView* stack;
- (UILabel*)addTitle:(NSString*)text;
- (UILabel*)addBody:(NSString*)text;
@end

@interface SwarmPinViewController : SwarmPanelViewController
- (instancetype)initWithPIN:(NSString*)pin hostName:(nullable NSString*)hostName onCancel:(void (^)(void))onCancel;
@end

@interface SwarmTailscaleViewController : SwarmPanelViewController
- (instancetype)initWithHostName:(nullable NSString*)hostName onRetry:(void (^)(void))onRetry;
@end

NS_ASSUME_NONNULL_END
