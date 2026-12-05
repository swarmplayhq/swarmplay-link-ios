//
//  SwarmUI.h
//  SwarmPlay Link
//
//  SwarmPlay Link's look, words, network sense and simple settings, shared by its own screens.
//  SwarmPlay Link is a fork of Moonlight for iOS (GPLv3); see LICENSE.txt.
//

#import <UIKit/UIKit.h>

@class TemporaryHost;
@class StreamConfiguration;

NS_ASSUME_NONNULL_BEGIN

/// SwarmPlay Link's own words: English in the code, Portuguese in pt-BR.lproj/Localizable.strings.
#define SwarmL(s) NSLocalizedString(s, nil)

@interface SwarmUI : NSObject

+ (UIColor*)navy;        // #0b1b52, SwarmPlay's deep blue
+ (UIColor*)deep;        // #050a1c, the near black it fades to
+ (UIColor*)ink;         // #08102b, full-screen panels
+ (UIColor*)accent;      // #8fb6ff, light blue for buttons and selections
+ (UIColor*)green;
+ (UIColor*)amber;
+ (UIColor*)red;
+ (UIColor*)dim;         // secondary text

/// SF Pro Rounded, falling back to the system font.
+ (UIFont*)fontOfSize:(CGFloat)size weight:(UIFontWeight)weight;

/// A light tap under the finger, when Haptics is on.
+ (void)tapFeedback;
+ (void)successFeedback;

/// The big pill button SwarmPlay uses for its main action.
+ (UIButton*)primaryButtonWithTitle:(NSString*)title symbol:(nullable NSString*)symbol;
/// A quieter translucent pill button.
+ (UIButton*)secondaryButtonWithTitle:(NSString*)title symbol:(nullable NSString*)symbol;

/// A deep blue gradient layer for backgrounds.
+ (CAGradientLayer*)backgroundGradient;

@end

/// Where a PC is, as the home card says it.
typedef NS_ENUM(NSInteger, SwarmReach) {
    SwarmReachLooking,        // not polled yet
    SwarmReachNotPaired,      // online, needs the PIN once
    SwarmReachHome,           // reached on the home network
    SwarmReachAwayTailscale,  // reached through its Tailscale address
    SwarmReachAway,           // reached through another outside address
    SwarmReachOffHome,        // not answering, and we're on its network: Wake-on-LAN can turn it on
    SwarmReachTailscaleOff,   // away, its address is a Tailscale one and this phone's Tailscale is off
    SwarmReachUnreachable,    // away and not answering
};

@interface SwarmNet : NSObject

/// 100.64.0.0/10 or fd7a:115c:a1e0::/48 (with or without a port).
+ (BOOL)isTailnetAddress:(nullable NSString*)addressPort;
/// The official Tailscale app is on: a utun interface with a 100.64.0.0/10 address.
+ (BOOL)phoneHasTailnet;
/// The address is inside this phone's Wi-Fi network.
+ (BOOL)isOnPhoneLan:(nullable NSString*)addressPort;
/// The PC's Tailscale address, if it has one.
+ (nullable NSString*)tailnetAddressForHost:(TemporaryHost*)host;
+ (SwarmReach)reachForHost:(TemporaryHost*)host;
/// The stream would go over the internet (Tailscale or another outside address).
+ (BOOL)isAwayHost:(TemporaryHost*)host;
/// Wake-on-LAN through every address Moonlight knows, plus this network's broadcast address.
/// Blocking: call off the main thread.
+ (void)wakeHost:(TemporaryHost*)host;

@end

typedef NS_ENUM(NSInteger, SwarmQuality) {
    SwarmQualityAutomatic = 0,
    SwarmQuality720 = 1,
    SwarmQuality1080 = 2,
    SwarmQuality1440 = 3,
    SwarmQuality4K = 4,
    /// This iPhone's (or iPad's) own screen, pixel for pixel.
    SwarmQualityDevice = 5,
};

@interface SwarmSettings : NSObject

+ (SwarmQuality)quality;
+ (void)setQuality:(SwarmQuality)quality;
+ (BOOL)autoBitrate;
+ (void)setAutoBitrate:(BOOL)on;
+ (BOOL)haptics;
+ (void)setHaptics:(BOOL)on;

+ (BOOL)supports4K;
+ (BOOL)supports120;
+ (CGSize)sizeForQuality:(SwarmQuality)quality away:(BOOL)away;
/// The screen's native pixels in landscape, even (encoders need even sizes) and within what the
/// stream carries: 4096 a side, and 1080p's pixel count on devices that don't decode 4K.
+ (CGSize)deviceScreenSize;
/// "iPhone" or "iPad", for the screen choice's label.
+ (NSString*)deviceKind;
/// "2532 × 1170".
+ (NSString*)describeSize:(CGSize)size;
/// Moonlight's default bitrate (kbps) for a size and frame rate.
+ (NSInteger)defaultBitrateForWidth:(NSInteger)width height:(NSInteger)height fps:(NSInteger)fps;
/// Bitrate cap (kbps) on automatic bitrate while away from home.
+ (NSInteger)awayBitrateCap;

/// Quality and automatic bitrate, decided at the moment the stream starts.
+ (void)applyToConfig:(StreamConfiguration*)config host:(TemporaryHost*)host;

@end

/// The phone's own vibration standing in for the controller's rumble when playing on touch controls.
@interface SwarmPhoneRumble : NSObject
+ (void)setLowFreq:(unsigned short)low highFreq:(unsigned short)high;
+ (void)stop;
@end

NS_ASSUME_NONNULL_END
