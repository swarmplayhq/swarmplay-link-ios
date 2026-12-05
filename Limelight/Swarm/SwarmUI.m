//
//  SwarmUI.m
//  SwarmPlay Link
//
//  SwarmPlay Link is a fork of Moonlight for iOS (GPLv3); see LICENSE.txt.
//

@import CoreHaptics;

#import "SwarmUI.h"
#import "TemporaryHost.h"
#import "StreamConfiguration.h"
#import "WakeOnLanManager.h"
#import "Utils.h"

#import <VideoToolbox/VideoToolbox.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <arpa/inet.h>
#include <netinet/in.h>
#include <sys/socket.h>
#include <unistd.h>

static UIColor* SwarmRGB(int rgb) {
    return [UIColor colorWithRed:((rgb >> 16) & 0xff) / 255.0
                           green:((rgb >> 8) & 0xff) / 255.0
                            blue:(rgb & 0xff) / 255.0
                           alpha:1];
}

@implementation SwarmUI

+ (UIColor*)navy { return SwarmRGB(0x0b1b52); }
+ (UIColor*)deep { return SwarmRGB(0x050a1c); }
+ (UIColor*)ink { return SwarmRGB(0x08102b); }
+ (UIColor*)accent { return SwarmRGB(0x8fb6ff); }
+ (UIColor*)green { return SwarmRGB(0x4ade80); }
+ (UIColor*)amber { return SwarmRGB(0xfbbf24); }
+ (UIColor*)red { return SwarmRGB(0xf87171); }
+ (UIColor*)dim { return [UIColor colorWithWhite:1 alpha:0.62]; }

+ (UIFont*)fontOfSize:(CGFloat)size weight:(UIFontWeight)weight {
    UIFont* font = [UIFont systemFontOfSize:size weight:weight];
    UIFontDescriptor* rounded = [font.fontDescriptor fontDescriptorWithDesign:UIFontDescriptorSystemDesignRounded];
    return rounded != nil ? [UIFont fontWithDescriptor:rounded size:size] : font;
}

+ (void)tapFeedback {
    if (![SwarmSettings haptics]) {
        return;
    }
    UIImpactFeedbackGenerator* generator = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [generator impactOccurred];
}

+ (void)successFeedback {
    if (![SwarmSettings haptics]) {
        return;
    }
    UINotificationFeedbackGenerator* generator = [[UINotificationFeedbackGenerator alloc] init];
    [generator notificationOccurred:UINotificationFeedbackTypeSuccess];
}

+ (UIButton*)buttonWithTitle:(NSString*)title symbol:(NSString*)symbol filled:(BOOL)filled {
    UIButtonConfiguration* config = filled ? [UIButtonConfiguration filledButtonConfiguration]
                                           : [UIButtonConfiguration tintedButtonConfiguration];
    config.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    config.baseBackgroundColor = filled ? [UIColor whiteColor] : [UIColor colorWithWhite:1 alpha:0.9];
    config.baseForegroundColor = filled ? [SwarmUI navy] : [UIColor whiteColor];
    if (symbol != nil) {
        UIImageSymbolConfiguration* symbolConfig = [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightBold];
        config.image = [UIImage systemImageNamed:symbol withConfiguration:symbolConfig];
        config.imagePadding = 8;
    }
    config.contentInsets = NSDirectionalEdgeInsetsMake(12, 22, 12, 22);
    config.title = title;
    UIFont* font = [SwarmUI fontOfSize:17 weight:UIFontWeightBold];
    config.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id>* (NSDictionary<NSAttributedStringKey, id>* attributes) {
        NSMutableDictionary* updated = [attributes mutableCopy];
        updated[NSFontAttributeName] = font;
        return updated;
    };
    UIButton* button = [UIButton buttonWithConfiguration:config primaryAction:nil];
    button.translatesAutoresizingMaskIntoConstraints = NO;
    // A soft press, like SwarmPlay's tiles.
    [button addTarget:[SwarmUI class] action:@selector(pressDown:) forControlEvents:UIControlEventTouchDown | UIControlEventTouchDragEnter];
    [button addTarget:[SwarmUI class] action:@selector(pressUp:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel | UIControlEventTouchDragExit];
    return button;
}

+ (void)pressDown:(UIView*)view {
    [UIView animateWithDuration:0.12 delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction animations:^{
        view.transform = CGAffineTransformMakeScale(0.96, 0.96);
    } completion:nil];
}

+ (void)pressUp:(UIView*)view {
    [UIView animateWithDuration:0.35 delay:0 usingSpringWithDamping:0.55 initialSpringVelocity:0.8 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction animations:^{
        view.transform = CGAffineTransformIdentity;
    } completion:nil];
}

+ (UIButton*)primaryButtonWithTitle:(NSString*)title symbol:(NSString*)symbol {
    return [self buttonWithTitle:title symbol:symbol filled:YES];
}

+ (UIButton*)secondaryButtonWithTitle:(NSString*)title symbol:(NSString*)symbol {
    UIButton* button = [self buttonWithTitle:title symbol:symbol filled:NO];
    UIButtonConfiguration* config = button.configuration;
    config.baseBackgroundColor = [UIColor colorWithWhite:1 alpha:0.9];
    config.background.backgroundColor = [UIColor colorWithWhite:1 alpha:0.12];
    config.baseForegroundColor = [UIColor whiteColor];
    button.configuration = config;
    return button;
}

+ (CAGradientLayer*)backgroundGradient {
    CAGradientLayer* g = [CAGradientLayer layer];
    g.colors = @[(id)[SwarmUI navy].CGColor, (id)[SwarmUI deep].CGColor];
    g.startPoint = CGPointMake(0, 0);
    g.endPoint = CGPointMake(1, 1);
    return g;
}

@end

#pragma mark - Network

static BOOL SwarmParseIPv4(NSString* address, in_addr_t* out) {
    if (address == nil) {
        return NO;
    }
    struct in_addr a;
    if (inet_pton(AF_INET, [address UTF8String], &a) != 1) {
        return NO;
    }
    *out = ntohl(a.s_addr);
    return YES;
}

static NSString* SwarmBareAddress(NSString* addressPort) {
    if (addressPort.length == 0) {
        return nil;
    }
    return [Utils addressPortStringToAddress:addressPort];
}

@implementation SwarmNet

+ (BOOL)isTailnetAddress:(NSString*)addressPort {
    NSString* address = SwarmBareAddress(addressPort);
    if (address == nil) {
        return NO;
    }
    in_addr_t v4;
    if (SwarmParseIPv4(address, &v4)) {
        return (v4 & 0xFFC00000) == 0x64400000; // 100.64.0.0/10
    }
    NSString* lower = [address lowercaseString];
    if ([lower hasPrefix:@"fd7a:115c:a1e0:"]) {
        return YES;
    }
    // MagicDNS names
    return [lower hasSuffix:@".ts.net"];
}

+ (BOOL)phoneHasTailnet {
    struct ifaddrs* list = NULL;
    if (getifaddrs(&list) != 0) {
        return NO;
    }
    BOOL found = NO;
    for (struct ifaddrs* it = list; it != NULL && !found; it = it->ifa_next) {
        if (it->ifa_addr == NULL || it->ifa_name == NULL || (it->ifa_flags & IFF_UP) == 0) {
            continue;
        }
        if (strncmp(it->ifa_name, "utun", 4) != 0) {
            continue;
        }
        if (it->ifa_addr->sa_family == AF_INET) {
            in_addr_t v4 = ntohl(((struct sockaddr_in*)it->ifa_addr)->sin_addr.s_addr);
            if ((v4 & 0xFFC00000) == 0x64400000) {
                found = YES;
            }
        }
        else if (it->ifa_addr->sa_family == AF_INET6) {
            const uint8_t* b = ((struct sockaddr_in6*)it->ifa_addr)->sin6_addr.s6_addr;
            if (b[0] == 0xfd && b[1] == 0x7a && b[2] == 0x11 && b[3] == 0x5c && b[4] == 0xa1 && b[5] == 0xe0) {
                found = YES;
            }
        }
    }
    freeifaddrs(list);
    return found;
}

/// Calls block with (address, netmask) for each IPv4 address on the phone's Wi-Fi / Ethernet.
+ (void)forEachLanAddress:(void (^)(in_addr_t addr, in_addr_t mask, BOOL* stop))block {
    struct ifaddrs* list = NULL;
    if (getifaddrs(&list) != 0) {
        return;
    }
    BOOL stop = NO;
    for (struct ifaddrs* it = list; it != NULL && !stop; it = it->ifa_next) {
        if (it->ifa_addr == NULL || it->ifa_netmask == NULL || it->ifa_name == NULL) {
            continue;
        }
        if ((it->ifa_flags & IFF_UP) == 0 || (it->ifa_flags & IFF_LOOPBACK) != 0) {
            continue;
        }
        if (strncmp(it->ifa_name, "en", 2) != 0 || it->ifa_addr->sa_family != AF_INET) {
            continue;
        }
        in_addr_t addr = ntohl(((struct sockaddr_in*)it->ifa_addr)->sin_addr.s_addr);
        in_addr_t mask = ntohl(((struct sockaddr_in*)it->ifa_netmask)->sin_addr.s_addr);
        if ((addr & 0xFFFF0000) == 0xA9FE0000) {
            continue; // link-local, no real network
        }
        block(addr, mask, &stop);
    }
    freeifaddrs(list);
}

+ (BOOL)isOnPhoneLan:(NSString*)addressPort {
    in_addr_t target;
    if (!SwarmParseIPv4(SwarmBareAddress(addressPort), &target)) {
        return NO;
    }
    __block BOOL inside = NO;
    [self forEachLanAddress:^(in_addr_t addr, in_addr_t mask, BOOL* stop) {
        if (mask != 0 && (addr & mask) == (target & mask)) {
            inside = YES;
            *stop = YES;
        }
    }];
    return inside;
}

+ (NSString*)tailnetAddressForHost:(TemporaryHost*)host {
    for (NSString* address in @[host.externalAddress ?: @"", host.address ?: @"", host.ipv6Address ?: @""]) {
        if ([self isTailnetAddress:address]) {
            return address;
        }
    }
    return nil;
}

+ (BOOL)isPrivateAddress:(NSString*)addressPort {
    in_addr_t v4;
    if (!SwarmParseIPv4(SwarmBareAddress(addressPort), &v4)) {
        return NO;
    }
    return (v4 & 0xFF000000) == 0x0A000000 ||   // 10/8
           (v4 & 0xFFF00000) == 0xAC100000 ||   // 172.16/12
           (v4 & 0xFFFF0000) == 0xC0A80000;     // 192.168/16
}

+ (BOOL)isAwayHost:(TemporaryHost*)host {
    NSString* active = host.activeAddress;
    if (active.length == 0) {
        return NO;
    }
    if ([self isTailnetAddress:active]) {
        return YES;
    }
    NSString* bare = SwarmBareAddress(active);
    NSString* local = SwarmBareAddress(host.localAddress);
    if (local != nil && [bare isEqualToString:local]) {
        return NO;
    }
    if ([self isOnPhoneLan:active] || [self isPrivateAddress:active]) {
        return NO;
    }
    return YES;
}

+ (SwarmReach)reachForHost:(TemporaryHost*)host {
    switch (host.state) {
        case StateOnline:
            if (host.pairState == PairStateUnpaired) {
                return SwarmReachNotPaired;
            }
            if ([self isTailnetAddress:host.activeAddress]) {
                return SwarmReachAwayTailscale;
            }
            return [self isAwayHost:host] ? SwarmReachAway : SwarmReachHome;

        case StateOffline:
            if ([self isOnPhoneLan:host.localAddress]) {
                return SwarmReachOffHome;
            }
            if ([self tailnetAddressForHost:host] != nil && ![self phoneHasTailnet]) {
                return SwarmReachTailscaleOff;
            }
            return SwarmReachUnreachable;

        case StateUnknown:
        default:
            return SwarmReachLooking;
    }
}

+ (void)sendMagicPacket:(NSData*)payload toIPv4:(in_addr_t)target broadcast:(BOOL)broadcast {
    int sock = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
    if (sock < 0) {
        return;
    }
    if (broadcast) {
        int on = 1;
        setsockopt(sock, SOL_SOCKET, SO_BROADCAST, &on, sizeof(on));
    }
    static const unsigned short ports[] = { 9, 7, 47009 };
    for (size_t i = 0; i < sizeof(ports) / sizeof(*ports); i++) {
        struct sockaddr_in sin;
        memset(&sin, 0, sizeof(sin));
        sin.sin_len = sizeof(sin);
        sin.sin_family = AF_INET;
        sin.sin_port = htons(ports[i]);
        sin.sin_addr.s_addr = htonl(target);
        long err = sendto(sock, payload.bytes, payload.length, 0, (struct sockaddr*)&sin, sizeof(sin));
        Log(LOG_I, @"SwarmPlay Link: WoL to %08x:%u returned %ld", target, ports[i], err);
    }
    close(sock);
}

+ (void)wakeHost:(TemporaryHost*)host {
    NSString* mac = [host.mac stringByReplacingOccurrencesOfString:@":" withString:@""];
    if (mac.length != 12) {
        return;
    }
    // Moonlight's own Wake-on-LAN: every known address and the global broadcast.
    [WakeOnLanManager wakeHost:host];

    NSData* macBytes = [Utils hexToBytes:mac];
    if (macBytes.length != 6) {
        return;
    }
    NSMutableData* payload = [NSMutableData dataWithCapacity:102];
    uint8_t ff = 0xFF;
    for (int i = 0; i < 6; i++) {
        [payload appendBytes:&ff length:1];
    }
    for (int i = 0; i < 16; i++) {
        [payload appendData:macBytes];
    }

    // This network's own broadcast address (the one routers forward to sleeping network cards),
    // and the PC's address directly, which works while the phone still remembers its MAC.
    [self forEachLanAddress:^(in_addr_t addr, in_addr_t mask, BOOL* stop) {
        [self sendMagicPacket:payload toIPv4:(addr | ~mask) broadcast:YES];
    }];
    in_addr_t local;
    if (SwarmParseIPv4(SwarmBareAddress(host.localAddress), &local)) {
        [self sendMagicPacket:payload toIPv4:local broadcast:NO];
    }
}

@end

#pragma mark - Settings

static NSString* const kSwarmQuality = @"SwarmQuality";
static NSString* const kSwarmAutoBitrate = @"SwarmAutoBitrate";
static NSString* const kSwarmHaptics = @"SwarmHaptics";

@implementation SwarmSettings

+ (void)initialize {
    if (self == [SwarmSettings class]) {
        [[NSUserDefaults standardUserDefaults] registerDefaults:@{
            kSwarmQuality: @(SwarmQualityAutomatic),
            kSwarmAutoBitrate: @YES,
            kSwarmHaptics: @YES,
        }];
    }
}

+ (SwarmQuality)quality {
    NSInteger q = [[NSUserDefaults standardUserDefaults] integerForKey:kSwarmQuality];
    if (q < SwarmQualityAutomatic || q > SwarmQualityDevice) {
        return SwarmQualityAutomatic;
    }
    return (SwarmQuality)q;
}

+ (void)setQuality:(SwarmQuality)quality {
    [[NSUserDefaults standardUserDefaults] setInteger:quality forKey:kSwarmQuality];
}

+ (BOOL)autoBitrate {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kSwarmAutoBitrate];
}

+ (void)setAutoBitrate:(BOOL)on {
    [[NSUserDefaults standardUserDefaults] setBool:on forKey:kSwarmAutoBitrate];
}

+ (BOOL)haptics {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kSwarmHaptics];
}

+ (void)setHaptics:(BOOL)on {
    [[NSUserDefaults standardUserDefaults] setBool:on forKey:kSwarmHaptics];
    if (!on) {
        [SwarmPhoneRumble stop];
    }
}

+ (BOOL)supports4K {
    // Recent enough devices: the ones that decode HEVC (A9 or later).
    return VTIsHardwareDecodeSupported(kCMVideoCodecType_HEVC);
}

+ (BOOL)supports120 {
    return [UIScreen mainScreen].maximumFramesPerSecond > 62;
}

+ (CGSize)sizeForQuality:(SwarmQuality)quality away:(BOOL)away {
    switch (quality) {
        case SwarmQuality720:
            return CGSizeMake(1280, 720);
        case SwarmQuality1080:
            return CGSizeMake(1920, 1080);
        case SwarmQuality1440:
            return CGSizeMake(2560, 1440);
        case SwarmQuality4K:
            return [self supports4K] ? CGSizeMake(3840, 2160) : CGSizeMake(1920, 1080);
        case SwarmQualityDevice:
            return [self deviceScreenSize];
        case SwarmQualityAutomatic:
        default:
            // Like PlayStation Remote Play: full HD at home, a lighter 720p over the internet.
            return away ? CGSizeMake(1280, 720) : CGSizeMake(1920, 1080);
    }
}

+ (CGSize)deviceScreenSize {
    // nativeBounds is the panel in portrait whichever way the device is held: 1170 × 2532 on an
    // iPhone 12. The stream is landscape.
    CGSize native = [UIScreen mainScreen].nativeBounds.size;
    double width = MAX(native.width, native.height);
    double height = MIN(native.width, native.height);
    if (width < 1 || height < 1) {
        return CGSizeMake(1920, 1080);
    }

    // Like Moonlight's custom resolutions, at most 4096 a side: H.264's limit, and past it
    // StreamManager turns older GameStream GPUs away. The shape stays the screen's.
    const double maxSide = 4096;
    double scale = MIN(1.0, MIN(maxSide / width, maxSide / height));
    // A device that doesn't decode 4K gets 4K's fallback, 1080p's pixel count, in its own shape.
    if (![self supports4K]) {
        scale = MIN(scale, sqrt((1920.0 * 1080.0) / (width * height)));
    }
    NSInteger w = (NSInteger)floor(width * scale);
    NSInteger h = (NSInteger)floor(height * scale);

    // Moonlight's minimum, and even numbers for the encoder.
    w = MAX(w, 256) & ~(NSInteger)1;
    h = MAX(h, 256) & ~(NSInteger)1;
    return CGSizeMake(w, h);
}

+ (NSString*)deviceKind {
    return [UIDevice currentDevice].userInterfaceIdiom == UIUserInterfaceIdiomPad ? @"iPad" : @"iPhone";
}

+ (NSString*)describeSize:(CGSize)size {
    return [NSString stringWithFormat:@"%ld × %ld", (long)size.width, (long)size.height];
}

+ (NSInteger)defaultBitrateForWidth:(NSInteger)width height:(NSInteger)height fps:(NSInteger)fps {
    // Moonlight's (and Moonlight Qt's) default bitrate table.
    float frameRateFactor = (fps <= 60 ? fps : (sqrtf(fps / 60.f) * 60.f)) / 30.f;
    struct { NSInteger pixels; float factor; } table[] = {
        { 640 * 360, 1 },
        { 854 * 480, 2 },
        { 1280 * 720, 5 },
        { 1920 * 1080, 10 },
        { 2560 * 1440, 20 },
        { 3840 * 2160, 40 },
    };
    const int count = sizeof(table) / sizeof(*table);
    NSInteger pixels = width * height;
    float resolutionFactor = table[count - 1].factor;
    for (int i = 0; i < count; i++) {
        if (pixels <= table[i].pixels) {
            if (i == 0 || pixels == table[i].pixels) {
                resolutionFactor = table[i].factor;
            }
            else {
                resolutionFactor = ((float)(pixels - table[i - 1].pixels) / (table[i].pixels - table[i - 1].pixels)) *
                    (table[i].factor - table[i - 1].factor) + table[i - 1].factor;
            }
            break;
        }
    }
    NSInteger kbps = (NSInteger)roundf(resolutionFactor * frameRateFactor) * 1000;
    return MAX(1000, MIN(kbps, 100000));
}

+ (NSInteger)awayBitrateCap {
    // What most home uploads and mobile networks carry without stutter.
    return 12000;
}

+ (void)applyToConfig:(StreamConfiguration*)config host:(TemporaryHost*)host {
    BOOL away = [SwarmNet isAwayHost:host];
    CGSize size = [self sizeForQuality:[self quality] away:away];
    config.width = (int)size.width;
    config.height = (int)size.height;
    if ([self autoBitrate]) {
        NSInteger kbps = [self defaultBitrateForWidth:config.width height:config.height fps:config.frameRate];
        if (away) {
            kbps = MIN(kbps, [self awayBitrateCap]);
        }
        config.bitRate = (int)kbps;
    }
    Log(LOG_I, @"SwarmPlay Link: %@ stream %dx%d@%d, %d kbps%@", away ? @"away" : @"home",
        config.width, config.height, config.frameRate, config.bitRate,
        [self quality] == SwarmQualityDevice ? @" (this device's screen)" : @"");
}

@end

#pragma mark - Phone rumble

@implementation SwarmPhoneRumble

static dispatch_queue_t rumbleQueue(void) {
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        queue = dispatch_queue_create("SwarmPhoneRumble", DISPATCH_QUEUE_SERIAL);
    });
    return queue;
}

static CHHapticEngine* rumbleEngine;
static id<CHHapticAdvancedPatternPlayer> rumblePlayer;
static BOOL rumblePlaying;

+ (void)resetLocked {
    rumblePlayer = nil;
    rumblePlaying = NO;
    rumbleEngine = nil;
}

+ (BOOL)ensurePlayerLocked {
    NSError* error = nil;
    if (rumbleEngine == nil) {
        if (!CHHapticEngine.capabilitiesForHardware.supportsHaptics) {
            return NO;
        }
        rumbleEngine = [[CHHapticEngine alloc] initAndReturnError:&error];
        if (rumbleEngine == nil) {
            Log(LOG_W, @"SwarmPlay Link: no haptic engine: %@", error);
            return NO;
        }
        rumbleEngine.playsHapticsOnly = YES;
        rumbleEngine.stoppedHandler = ^(CHHapticEngineStoppedReason reason) {
            dispatch_async(rumbleQueue(), ^{
                [SwarmPhoneRumble resetLocked];
            });
        };
        rumbleEngine.resetHandler = ^{
            dispatch_async(rumbleQueue(), ^{
                [SwarmPhoneRumble resetLocked];
            });
        };
        if (![rumbleEngine startAndReturnError:&error]) {
            Log(LOG_W, @"SwarmPlay Link: haptic engine didn't start: %@", error);
            rumbleEngine = nil;
            return NO;
        }
    }
    if (rumblePlayer == nil) {
        CHHapticEventParameter* intensity = [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticIntensity value:1.0f];
        CHHapticEventParameter* sharpness = [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticSharpness value:0.3f];
        CHHapticEvent* event = [[CHHapticEvent alloc] initWithEventType:CHHapticEventTypeHapticContinuous
                                                             parameters:@[intensity, sharpness]
                                                           relativeTime:0
                                                               duration:30];
        CHHapticPattern* pattern = [[CHHapticPattern alloc] initWithEvents:@[event] parameters:@[] error:&error];
        if (pattern == nil) {
            return NO;
        }
        rumblePlayer = [rumbleEngine createAdvancedPlayerWithPattern:pattern error:&error];
        if (rumblePlayer == nil) {
            return NO;
        }
        rumblePlayer.loopEnabled = YES;
        rumblePlaying = NO;
    }
    return YES;
}

+ (void)setLowFreq:(unsigned short)low highFreq:(unsigned short)high {
    if (![SwarmSettings haptics]) {
        return;
    }
    float amplitude = MAX(low, high) / 65535.0f;
    dispatch_async(rumbleQueue(), ^{
        NSError* error = nil;
        if (amplitude < 0.02f) {
            if (rumblePlaying) {
                [rumblePlayer stopAtTime:CHHapticTimeImmediate error:&error];
                rumblePlaying = NO;
            }
            return;
        }
        if (![SwarmPhoneRumble ensurePlayerLocked]) {
            return;
        }
        CHHapticDynamicParameter* param = [[CHHapticDynamicParameter alloc] initWithParameterID:CHHapticDynamicParameterIDHapticIntensityControl
                                                                                          value:amplitude
                                                                                   relativeTime:0];
        [rumblePlayer sendParameters:@[param] atTime:CHHapticTimeImmediate error:&error];
        if (!rumblePlaying) {
            if ([rumblePlayer startAtTime:CHHapticTimeImmediate error:&error]) {
                rumblePlaying = YES;
            }
            else {
                [SwarmPhoneRumble resetLocked];
            }
        }
    });
}

+ (void)stop {
    dispatch_async(rumbleQueue(), ^{
        if (rumblePlaying) {
            [rumblePlayer stopAtTime:CHHapticTimeImmediate error:nil];
        }
        if (rumbleEngine != nil) {
            [rumbleEngine stopWithCompletionHandler:nil];
        }
        [SwarmPhoneRumble resetLocked];
    });
}

@end
