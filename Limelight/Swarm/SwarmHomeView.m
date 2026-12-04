//
//  SwarmHomeView.m
//  SwarmPlay Link
//
//  SwarmPlay Link is a fork of Moonlight for iOS (GPLv3); see LICENSE.txt.
//

#import "SwarmHomeView.h"
#import "TemporaryHost.h"
#import "TemporaryApp.h"
#import "Utils.h"

#pragma mark - One PC's card

@interface SwarmHostCard : UIView
@property (nonatomic, strong, nullable) TemporaryHost* host;   // nil: the "find your PC" card
@property (nonatomic, weak, nullable) id<SwarmHomeDelegate> delegate;
@property (nonatomic, strong, nullable) NSNumber* demoReach;
- (instancetype)initWithHost:(nullable TemporaryHost*)host delegate:(nullable id<SwarmHomeDelegate>)delegate;
- (void)refresh;
- (void)setBusyText:(nullable NSString*)text progress:(float)progress cancellable:(BOOL)cancellable;
@end

@implementation SwarmHostCard {
    CAGradientLayer* _gradient;
    CAGradientLayer* _sheen;
    UIImageView* _art;
    UIView* _artGlow;
    UILabel* _name;
    UIView* _dot;
    UILabel* _status;
    UIActivityIndicatorView* _statusSpinner;
    UILabel* _detail;
    UIProgressView* _progress;
    UIButton* _play;
    UIButton* _more;
    NSString* _busyText;
    BOOL _busyCancellable;
    SwarmReach _lastReach;
    BOOL _hasReach;
}

static NSArray<NSArray<UIColor*>*>* SwarmCardPalettes(void) {
    static NSArray* palettes;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        UIColor* (^rgb)(int) = ^UIColor* (int v) {
            return [UIColor colorWithRed:((v >> 16) & 0xff) / 255.0 green:((v >> 8) & 0xff) / 255.0 blue:(v & 0xff) / 255.0 alpha:1];
        };
        palettes = @[
            @[rgb(0x2448b8), rgb(0x0b1b52)],
            @[rgb(0x4a34b0), rgb(0x140c4d)],
            @[rgb(0x116f96), rgb(0x072a47)],
            @[rgb(0x6d2fa0), rgb(0x220b40)],
        ];
    });
    return palettes;
}

- (instancetype)initWithHost:(TemporaryHost*)host delegate:(id<SwarmHomeDelegate>)delegate {
    if ((self = [super initWithFrame:CGRectZero])) {
        _host = host;
        _delegate = delegate;
        [self build];
        [self refresh];
    }
    return self;
}

- (void)build {
    self.layer.cornerRadius = 30;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.shadowColor = [UIColor blackColor].CGColor;
    self.layer.shadowOpacity = 0.45;
    self.layer.shadowRadius = 24;
    self.layer.shadowOffset = CGSizeMake(0, 14);

    UIView* clip = [[UIView alloc] init];
    clip.translatesAutoresizingMaskIntoConstraints = NO;
    clip.layer.cornerRadius = 30;
    clip.layer.cornerCurve = kCACornerCurveContinuous;
    clip.layer.masksToBounds = YES;
    clip.layer.borderWidth = 1;
    clip.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.10].CGColor;
    clip.userInteractionEnabled = NO;
    [self addSubview:clip];

    NSArray<UIColor*>* palette = SwarmCardPalettes()[_host != nil ? (_host.uuid.hash % SwarmCardPalettes().count) : 0];
    _gradient = [CAGradientLayer layer];
    _gradient.colors = @[(id)palette[0].CGColor, (id)palette[1].CGColor];
    _gradient.startPoint = CGPointMake(0, 0);
    _gradient.endPoint = CGPointMake(1, 1);
    [clip.layer addSublayer:_gradient];

    _sheen = [CAGradientLayer layer];
    _sheen.type = kCAGradientLayerRadial;
    _sheen.colors = @[(id)[UIColor colorWithWhite:1 alpha:0.22].CGColor, (id)[UIColor colorWithWhite:1 alpha:0].CGColor];
    _sheen.startPoint = CGPointMake(0.5, 0.5);
    _sheen.endPoint = CGPointMake(1, 1);
    [clip.layer addSublayer:_sheen];

    // The artwork: SwarmPlay's logo in a soft glow, where PlayStation Remote Play shows the console.
    _artGlow = [[UIView alloc] init];
    _artGlow.translatesAutoresizingMaskIntoConstraints = NO;
    _artGlow.backgroundColor = [UIColor colorWithWhite:1 alpha:0.06];
    _artGlow.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.10].CGColor;
    _artGlow.layer.borderWidth = 1;
    [clip addSubview:_artGlow];

    _art = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"SwarmLogo"]];
    _art.translatesAutoresizingMaskIntoConstraints = NO;
    _art.contentMode = UIViewContentModeScaleAspectFit;
    _art.alpha = 0.95;
    [clip addSubview:_art];

    _name = [[UILabel alloc] init];
    _name.translatesAutoresizingMaskIntoConstraints = NO;
    _name.font = [SwarmUI fontOfSize:30 weight:UIFontWeightHeavy];
    _name.textColor = [UIColor whiteColor];
    _name.adjustsFontSizeToFitWidth = YES;
    _name.minimumScaleFactor = 0.6;
    [self addSubview:_name];

    _dot = [[UIView alloc] init];
    _dot.translatesAutoresizingMaskIntoConstraints = NO;
    _dot.layer.cornerRadius = 5;
    [self addSubview:_dot];

    _statusSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _statusSpinner.translatesAutoresizingMaskIntoConstraints = NO;
    _statusSpinner.color = [UIColor whiteColor];
    _statusSpinner.hidesWhenStopped = YES;
    _statusSpinner.transform = CGAffineTransformMakeScale(0.75, 0.75);
    [self addSubview:_statusSpinner];

    _status = [[UILabel alloc] init];
    _status.translatesAutoresizingMaskIntoConstraints = NO;
    _status.font = [SwarmUI fontOfSize:16 weight:UIFontWeightSemibold];
    _status.textColor = [UIColor whiteColor];
    _status.adjustsFontSizeToFitWidth = YES;
    _status.minimumScaleFactor = 0.75;
    [self addSubview:_status];

    _detail = [[UILabel alloc] init];
    _detail.translatesAutoresizingMaskIntoConstraints = NO;
    _detail.font = [SwarmUI fontOfSize:14 weight:UIFontWeightMedium];
    _detail.textColor = [SwarmUI dim];
    _detail.numberOfLines = 2;
    [self addSubview:_detail];

    _progress = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    _progress.translatesAutoresizingMaskIntoConstraints = NO;
    _progress.progressTintColor = [UIColor whiteColor];
    _progress.trackTintColor = [UIColor colorWithWhite:1 alpha:0.18];
    _progress.layer.cornerRadius = 2;
    _progress.clipsToBounds = YES;
    _progress.hidden = YES;
    [self addSubview:_progress];

    _play = [SwarmUI primaryButtonWithTitle:SwarmL(@"Play") symbol:@"play.fill"];
    [_play addTarget:self action:@selector(playTapped) forControlEvents:UIControlEventPrimaryActionTriggered];
    [self addSubview:_play];

    _more = [UIButton buttonWithType:UIButtonTypeSystem];
    _more.translatesAutoresizingMaskIntoConstraints = NO;
    _more.backgroundColor = [UIColor colorWithWhite:1 alpha:0.14];
    _more.tintColor = [UIColor whiteColor];
    _more.layer.cornerRadius = 26;
    [_more setImage:[UIImage systemImageNamed:@"ellipsis" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightBold]] forState:UIControlStateNormal];
    [_more addTarget:self action:@selector(moreTapped) forControlEvents:UIControlEventPrimaryActionTriggered];
    _more.accessibilityLabel = SwarmL(@"More");
    [self addSubview:_more];

    const CGFloat inset = 28;
    [NSLayoutConstraint activateConstraints:@[
        [clip.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [clip.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [clip.topAnchor constraintEqualToAnchor:self.topAnchor],
        [clip.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],

        [_artGlow.centerYAnchor constraintEqualToAnchor:self.centerYAnchor constant:-6],
        [_artGlow.centerXAnchor constraintEqualToAnchor:self.trailingAnchor constant:-inset - 4 - 70],
        [_artGlow.widthAnchor constraintEqualToConstant:150],
        [_artGlow.heightAnchor constraintEqualToConstant:150],
        [_art.centerXAnchor constraintEqualToAnchor:_artGlow.centerXAnchor],
        [_art.centerYAnchor constraintEqualToAnchor:_artGlow.centerYAnchor],
        [_art.widthAnchor constraintEqualToConstant:96],
        [_art.heightAnchor constraintEqualToConstant:65],

        [_name.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:inset],
        [_name.topAnchor constraintEqualToAnchor:self.topAnchor constant:inset - 2],
        [_name.trailingAnchor constraintLessThanOrEqualToAnchor:_artGlow.leadingAnchor constant:-12],

        [_dot.leadingAnchor constraintEqualToAnchor:_name.leadingAnchor constant:1],
        [_dot.centerYAnchor constraintEqualToAnchor:_status.centerYAnchor],
        [_dot.widthAnchor constraintEqualToConstant:10],
        [_dot.heightAnchor constraintEqualToConstant:10],
        [_statusSpinner.centerXAnchor constraintEqualToAnchor:_dot.centerXAnchor],
        [_statusSpinner.centerYAnchor constraintEqualToAnchor:_dot.centerYAnchor],

        [_status.leadingAnchor constraintEqualToAnchor:_dot.trailingAnchor constant:10],
        [_status.topAnchor constraintEqualToAnchor:_name.bottomAnchor constant:8],
        [_status.trailingAnchor constraintLessThanOrEqualToAnchor:_artGlow.leadingAnchor constant:-12],

        [_detail.leadingAnchor constraintEqualToAnchor:_name.leadingAnchor],
        [_detail.topAnchor constraintEqualToAnchor:_status.bottomAnchor constant:6],
        [_detail.trailingAnchor constraintLessThanOrEqualToAnchor:_artGlow.leadingAnchor constant:-12],

        [_play.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:inset],
        [_play.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-inset + 4],
        [_play.heightAnchor constraintEqualToConstant:52],
        [_play.widthAnchor constraintGreaterThanOrEqualToConstant:180],
        [_play.trailingAnchor constraintLessThanOrEqualToAnchor:_more.leadingAnchor constant:-12],

        [_more.leadingAnchor constraintEqualToAnchor:_play.trailingAnchor constant:12],
        [_more.centerYAnchor constraintEqualToAnchor:_play.centerYAnchor],
        [_more.widthAnchor constraintEqualToConstant:52],
        [_more.heightAnchor constraintEqualToConstant:52],

        [_progress.leadingAnchor constraintEqualToAnchor:_play.leadingAnchor],
        [_progress.trailingAnchor constraintEqualToAnchor:_more.trailingAnchor],
        [_progress.bottomAnchor constraintEqualToAnchor:_play.topAnchor constant:-14],
        [_progress.heightAnchor constraintEqualToConstant:4],
    ]];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _gradient.frame = self.bounds;
    _sheen.frame = CGRectMake(self.bounds.size.width * 0.35, -self.bounds.size.height * 0.6,
                              self.bounds.size.width * 1.1, self.bounds.size.height * 1.4);
    [CATransaction commit];
    _artGlow.layer.cornerRadius = _artGlow.bounds.size.width / 2;
    self.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.bounds cornerRadius:30].CGPath;
    // Narrow cards (small iPhones) drop the artwork before the words.
    BOOL roomy = self.bounds.size.width > 430;
    _artGlow.hidden = !roomy;
    _art.hidden = !roomy;
}

- (SwarmReach)currentReach {
    if (_demoReach != nil) {
        return (SwarmReach)[_demoReach integerValue];
    }
    return [SwarmNet reachForHost:_host];
}

- (NSString*)runningAppName {
    NSString* current = _host.currentGame;
    if (current.length == 0 || [current isEqualToString:@"0"]) {
        return nil;
    }
    for (TemporaryApp* app in _host.appList) {
        if ([app.id isEqualToString:current]) {
            return app.name;
        }
    }
    return nil;
}

- (void)setPlayTitle:(NSString*)title symbol:(NSString*)symbol busy:(BOOL)busy {
    UIButtonConfiguration* config = _play.configuration;
    if ([config.title isEqualToString:title] && config.showsActivityIndicator == busy) {
        return;
    }
    config.title = title;
    config.showsActivityIndicator = busy;
    if (!busy && symbol != nil) {
        config.image = [UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightBold]];
    }
    [UIView transitionWithView:_play duration:0.2 options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction animations:^{
        self->_play.configuration = config;
    } completion:nil];
}

- (void)setStatus:(NSString*)status color:(UIColor*)color spinning:(BOOL)spinning detail:(NSString*)detail {
    if (![_status.text isEqualToString:status]) {
        [UIView transitionWithView:_status duration:0.25 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{
            self->_status.text = status;
        } completion:nil];
    }
    _dot.backgroundColor = color;
    _dot.hidden = spinning;
    if (spinning) {
        [_statusSpinner startAnimating];
    }
    else {
        [_statusSpinner stopAnimating];
    }
    if (![_detail.text isEqualToString:detail]) {
        _detail.text = detail;
    }
}

- (void)refresh {
    if (_host == nil) {
        _name.text = SwarmL(@"Let's find your PC");
        [self setStatus:SwarmL(@"Looking on your Wi-Fi…") color:[SwarmUI dim] spinning:YES
                 detail:SwarmL(@"On the PC, open SwarmPlay → Settings → Remote play. It shows up here by itself.")];
        [self setPlayTitle:SwarmL(@"Add PC") symbol:@"plus" busy:NO];
        _more.hidden = YES;
        return;
    }

    _name.text = _host.name.length > 0 ? _host.name : SwarmL(@"Your PC");
    _more.hidden = NO;

    SwarmReach reach = [self currentReach];
    NSString* running = [self runningAppName];
    NSString* status;
    NSString* detail;
    UIColor* color;
    NSString* button;
    NSString* symbol;
    BOOL spinning = NO;

    switch (reach) {
        case SwarmReachHome:
            status = SwarmL(@"At home");
            color = [SwarmUI green];
            detail = running != nil ? [NSString stringWithFormat:SwarmL(@"Playing now: %@"), running] : SwarmL(@"Ready. Play opens SwarmPlay straight away.");
            button = SwarmL(@"Play");
            symbol = @"play.fill";
            break;
        case SwarmReachAwayTailscale:
            status = SwarmL(@"Away from home · via Tailscale");
            color = [SwarmUI accent];
            detail = running != nil ? [NSString stringWithFormat:SwarmL(@"Playing now: %@"), running] : SwarmL(@"Reached through Tailscale, with a lighter picture for the internet.");
            button = SwarmL(@"Play");
            symbol = @"play.fill";
            break;
        case SwarmReachAway:
            status = SwarmL(@"Away from home");
            color = [SwarmUI accent];
            detail = running != nil ? [NSString stringWithFormat:SwarmL(@"Playing now: %@"), running] : SwarmL(@"Reached over the internet, with a lighter picture.");
            button = SwarmL(@"Play");
            symbol = @"play.fill";
            break;
        case SwarmReachOffHome:
            status = SwarmL(@"Off");
            color = [UIColor colorWithWhite:1 alpha:0.45];
            detail = (_host.mac.length > 0 && ![_host.mac isEqualToString:@"00:00:00:00:00:00"])
                ? SwarmL(@"Play turns it on over your Wi-Fi first.")
                : SwarmL(@"Turn it on, and SwarmPlay Link learns how to wake it next time.");
            button = SwarmL(@"Turn on and play");
            symbol = @"power";
            break;
        case SwarmReachTailscaleOff:
            status = SwarmL(@"Away from home · Tailscale is off");
            color = [SwarmUI amber];
            detail = SwarmL(@"Turn on the Tailscale app on this iPhone to reach it.");
            button = SwarmL(@"Turn on Tailscale");
            symbol = @"lock.shield";
            break;
        case SwarmReachUnreachable:
            status = SwarmL(@"Not reachable");
            color = [SwarmUI red];
            detail = SwarmL(@"It may be off or asleep. It can only be turned on from home.");
            button = SwarmL(@"Try again");
            symbol = @"arrow.clockwise";
            break;
        case SwarmReachNotPaired:
            status = SwarmL(@"Not paired yet");
            color = [SwarmUI amber];
            detail = SwarmL(@"Pair once: type the code this iPhone shows into SwarmPlay.");
            button = SwarmL(@"Pair");
            symbol = @"link";
            break;
        case SwarmReachLooking:
        default:
            status = SwarmL(@"Looking for it…");
            color = [SwarmUI dim];
            spinning = YES;
            detail = SwarmL(@"Checking your home network and Tailscale.");
            button = SwarmL(@"Play");
            symbol = @"play.fill";
            break;
    }

    if (_busyText != nil) {
        [self setStatus:status color:color spinning:spinning detail:detail];
        [self setPlayTitle:_busyText symbol:nil busy:YES];
        _play.userInteractionEnabled = NO;
        return;
    }

    [self setStatus:status color:color spinning:spinning detail:detail];
    [self setPlayTitle:button symbol:symbol busy:NO];
    _play.userInteractionEnabled = YES;

    if (_hasReach && reach != _lastReach && (reach == SwarmReachHome || reach == SwarmReachAwayTailscale || reach == SwarmReachAway)) {
        // It just came online: a small bounce on the Play button.
        _play.transform = CGAffineTransformMakeScale(0.92, 0.92);
        [UIView animateWithDuration:0.5 delay:0 usingSpringWithDamping:0.5 initialSpringVelocity:0.8 options:UIViewAnimationOptionAllowUserInteraction animations:^{
            self->_play.transform = CGAffineTransformIdentity;
        } completion:nil];
    }
    _lastReach = reach;
    _hasReach = YES;
}

- (void)setBusyText:(NSString*)text progress:(float)progress cancellable:(BOOL)cancellable {
    _busyText = [text copy];
    _busyCancellable = cancellable;
    UIImageSymbolConfiguration* symbolConfig = [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightBold];
    if (text != nil && cancellable) {
        [_more setImage:[UIImage systemImageNamed:@"xmark" withConfiguration:symbolConfig] forState:UIControlStateNormal];
        _more.accessibilityLabel = SwarmL(@"Cancel");
    }
    else {
        [_more setImage:[UIImage systemImageNamed:@"ellipsis" withConfiguration:symbolConfig] forState:UIControlStateNormal];
        _more.accessibilityLabel = SwarmL(@"More");
    }
    BOOL showBar = text != nil && progress >= 0;
    if (showBar) {
        if (_progress.hidden) {
            _progress.alpha = 0;
            _progress.hidden = NO;
            [_progress setProgress:0 animated:NO];
            [UIView animateWithDuration:0.25 animations:^{ self->_progress.alpha = 1; }];
        }
        [_progress setProgress:MIN(progress, 1.0f) animated:YES];
    }
    else {
        _progress.hidden = YES;
    }
    [self refresh];
}

- (void)playTapped {
    [SwarmUI tapFeedback];
    if (_host == nil) {
        [_delegate swarmHomeAddPC];
    }
    else if (_busyText == nil) {
        [_delegate swarmHomePlay:_host];
    }
}

- (void)moreTapped {
    [SwarmUI tapFeedback];
    if (_host == nil) {
        return;
    }
    if (_busyText != nil && _busyCancellable) {
        [_delegate swarmHomeCancel:_host];
    }
    else if (_busyText == nil) {
        [_delegate swarmHomeMore:_host sourceView:_more];
    }
}

@end

#pragma mark - Home

@interface SwarmHomeView () <UIScrollViewDelegate>
@end

@implementation SwarmHomeView {
    CAGradientLayer* _background;
    CAGradientLayer* _glow;
    UIView* _header;
    UIImageView* _logo;
    UILabel* _title;
    UIButton* _addButton;
    UIButton* _settingsButton;
    UIScrollView* _pager;
    UIPageControl* _pageControl;
    NSMutableArray<SwarmHostCard*>* _cards;
    NSArray<NSString*>* _cardKeys;
    NSTimer* _timer;
    NSString* _busyUuid;
    NSString* _busyText;
    float _busyProgress;
    BOOL _busyCancellable;
    BOOL _appeared;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _cards = [NSMutableArray array];
        _cardKeys = @[];

        _background = [SwarmUI backgroundGradient];
        [self.layer addSublayer:_background];

        _glow = [CAGradientLayer layer];
        _glow.type = kCAGradientLayerRadial;
        _glow.colors = @[(id)[[SwarmUI accent] colorWithAlphaComponent:0.20].CGColor, (id)[[SwarmUI accent] colorWithAlphaComponent:0].CGColor];
        _glow.startPoint = CGPointMake(0.5, 0.5);
        _glow.endPoint = CGPointMake(1, 1);
        [self.layer addSublayer:_glow];

        _header = [[UIView alloc] init];
        [self addSubview:_header];

        _logo = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"SwarmLogo"]];
        _logo.contentMode = UIViewContentModeScaleAspectFit;
        [_header addSubview:_logo];

        _title = [[UILabel alloc] init];
        _title.text = @"SwarmPlay Link";
        _title.font = [SwarmUI fontOfSize:20 weight:UIFontWeightBold];
        _title.textColor = [UIColor whiteColor];
        [_header addSubview:_title];

        _addButton = [self headerButton:@"plus" label:SwarmL(@"Add PC") action:@selector(addTapped)];
        _settingsButton = [self headerButton:@"gearshape.fill" label:SwarmL(@"Settings") action:@selector(settingsTapped)];

        _pager = [[UIScrollView alloc] init];
        _pager.pagingEnabled = YES;
        _pager.clipsToBounds = NO;
        _pager.showsHorizontalScrollIndicator = NO;
        _pager.delaysContentTouches = NO;
        _pager.decelerationRate = UIScrollViewDecelerationRateFast;
        _pager.delegate = self;
        [self addSubview:_pager];

        _pageControl = [[UIPageControl alloc] init];
        _pageControl.hidesForSinglePage = YES;
        _pageControl.currentPageIndicatorTintColor = [UIColor whiteColor];
        _pageControl.pageIndicatorTintColor = [UIColor colorWithWhite:1 alpha:0.3];
        _pageControl.userInteractionEnabled = NO;
        [self addSubview:_pageControl];

        [self setHosts:@[]];
    }
    return self;
}

- (UIButton*)headerButton:(NSString*)symbol label:(NSString*)label action:(SEL)action {
    UIButton* button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.tintColor = [UIColor whiteColor];
    button.backgroundColor = [UIColor colorWithWhite:1 alpha:0.12];
    button.layer.cornerRadius = 21;
    button.accessibilityLabel = label;
    [button setImage:[UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
    [button addTarget:self action:action forControlEvents:UIControlEventPrimaryActionTriggered];
    [_header addSubview:button];
    return button;
}

- (void)addTapped {
    [SwarmUI tapFeedback];
    [_delegate swarmHomeAddPC];
}

- (void)settingsTapped {
    [SwarmUI tapFeedback];
    [_delegate swarmHomeSettings];
}

- (void)setDelegate:(id<SwarmHomeDelegate>)delegate {
    _delegate = delegate;
    for (SwarmHostCard* card in _cards) {
        card.delegate = delegate;
    }
}

- (void)setDemoReach:(NSDictionary<NSString*, NSNumber*>*)demoReach {
    _demoReach = [demoReach copy];
    for (SwarmHostCard* card in _cards) {
        card.demoReach = card.host != nil ? _demoReach[card.host.uuid] : nil;
        [card refresh];
    }
}

- (void)setHosts:(NSArray<TemporaryHost*>*)hosts {
    NSArray* sorted = [hosts sortedArrayUsingComparator:^NSComparisonResult(TemporaryHost* a, TemporaryHost* b) {
        BOOL pa = a.pairState == PairStatePaired, pb = b.pairState == PairStatePaired;
        if (pa != pb) {
            return pa ? NSOrderedAscending : NSOrderedDescending;
        }
        return [a compareName:b];
    }];

    NSMutableArray* keys = [NSMutableArray array];
    for (TemporaryHost* host in sorted) {
        [keys addObject:host.uuid ?: [NSString stringWithFormat:@"%p", host]];
    }
    if (sorted.count == 0) {
        [keys addObject:@"empty"];
    }

    if ([keys isEqualToArray:_cardKeys]) {
        // Same PCs: just their objects may be new ones (discovery hands out fresh copies).
        for (NSUInteger i = 0; i < sorted.count; i++) {
            _cards[i].host = sorted[i];
            [_cards[i] refresh];
        }
        return;
    }

    _cardKeys = keys;
    for (SwarmHostCard* card in _cards) {
        [card removeFromSuperview];
    }
    [_cards removeAllObjects];

    if (sorted.count == 0) {
        [_cards addObject:[[SwarmHostCard alloc] initWithHost:nil delegate:_delegate]];
    }
    for (TemporaryHost* host in sorted) {
        SwarmHostCard* card = [[SwarmHostCard alloc] initWithHost:host delegate:_delegate];
        card.demoReach = _demoReach[host.uuid];
        if (_busyUuid != nil && [host.uuid isEqualToString:_busyUuid]) {
            // Keep a running wake-up visible across a host list refresh.
            [card setBusyText:_busyText progress:_busyProgress cancellable:_busyCancellable];
        }
        [_cards addObject:card];
    }
    for (SwarmHostCard* card in _cards) {
        [card refresh];
        [_pager addSubview:card];
    }
    _pageControl.numberOfPages = _cards.count;
    [self setNeedsLayout];
    [self layoutIfNeeded];
    if (_appeared) {
        [self animateCardsIn];
    }
}

- (SwarmHostCard*)cardForHost:(TemporaryHost*)host {
    for (SwarmHostCard* card in _cards) {
        if (card.host != nil && [card.host.uuid isEqualToString:host.uuid]) {
            return card;
        }
    }
    return nil;
}

- (void)setBusyHost:(TemporaryHost*)host text:(NSString*)text progress:(float)progress cancellable:(BOOL)cancellable {
    if (_busyUuid != nil && ![_busyUuid isEqualToString:host.uuid]) {
        [self clearBusy];
    }
    _busyUuid = host.uuid;
    _busyText = [text copy];
    _busyProgress = progress;
    _busyCancellable = cancellable;
    [[self cardForHost:host] setBusyText:text progress:progress cancellable:cancellable];
}

- (void)clearBusy {
    for (SwarmHostCard* card in _cards) {
        [card setBusyText:nil progress:-1 cancellable:NO];
    }
    _busyUuid = nil;
    _busyText = nil;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.bounds;
    UIEdgeInsets safe = self.safeAreaInsets;

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _background.frame = b;
    _glow.frame = CGRectMake(-b.size.width * 0.3, -b.size.height * 0.8, b.size.width * 1.2, b.size.height * 1.6);
    [CATransaction commit];

    CGFloat side = MAX(MAX(safe.left, safe.right), 20);
    CGFloat top = MAX(safe.top, 10);
    CGFloat bottom = MAX(safe.bottom, 10);

    _header.frame = CGRectMake(side, top, b.size.width - 2 * side, 44);
    CGFloat logoH = 26, logoW = logoH * 120.0 / 81.0;
    _logo.frame = CGRectMake(0, (44 - logoH) / 2, logoW, logoH);
    [_title sizeToFit];
    _title.frame = CGRectMake(logoW + 10, (44 - _title.bounds.size.height) / 2, _title.bounds.size.width, _title.bounds.size.height);
    _settingsButton.frame = CGRectMake(_header.bounds.size.width - 42, 1, 42, 42);
    _addButton.frame = CGRectMake(_header.bounds.size.width - 42 - 10 - 42, 1, 42, 42);

    BOOL dots = _cards.count > 1;
    CGFloat areaTop = CGRectGetMaxY(_header.frame) + 10;
    CGFloat areaBottom = b.size.height - bottom - (dots ? 26 : 6);
    CGFloat areaH = MAX(areaBottom - areaTop, 200);
    CGFloat cardH = MIN(areaH, 340);
    CGFloat cardW = MIN(b.size.width - 2 * side - (dots ? 40 : 0), 640);
    cardW = MAX(cardW, 260);
    CGFloat spacing = 18;

    // A page is one card plus the gap, centered, so the next card peeks in from the side.
    CGFloat pageW = cardW + spacing;
    _pager.frame = CGRectMake((b.size.width - pageW) / 2, areaTop + (areaH - cardH) / 2, pageW, cardH);
    for (NSUInteger i = 0; i < _cards.count; i++) {
        SwarmHostCard* card = _cards[i];
        CGAffineTransform t = card.transform;
        card.transform = CGAffineTransformIdentity;
        card.frame = CGRectMake(i * pageW + spacing / 2, 0, cardW, cardH);
        card.transform = t;
    }
    _pager.contentSize = CGSizeMake(pageW * _cards.count, cardH);
    _pageControl.frame = CGRectMake(0, CGRectGetMaxY(_pager.frame) + 4, b.size.width, 22);
}

// Touches beside the narrow pager still swipe the cards.
- (UIView*)hitTest:(CGPoint)point withEvent:(UIEvent*)event {
    UIView* hit = [super hitTest:point withEvent:event];
    if (hit == self && point.y >= CGRectGetMinY(_pager.frame) && point.y <= CGRectGetMaxY(_pager.frame)) {
        return _pager;
    }
    return hit;
}

- (void)scrollViewDidScroll:(UIScrollView*)scrollView {
    CGFloat pageW = scrollView.bounds.size.width;
    if (pageW <= 0) {
        return;
    }
    _pageControl.currentPage = (NSInteger)lround(scrollView.contentOffset.x / pageW);
    // Cards away from the center shrink and dim a little, like the PS5's tiles.
    CGFloat center = scrollView.contentOffset.x + pageW / 2;
    for (SwarmHostCard* card in _cards) {
        CGFloat distance = MIN(fabs(card.center.x - center) / pageW, 1);
        CGFloat scale = 1 - 0.07 * distance;
        card.transform = CGAffineTransformMakeScale(scale, scale);
        card.alpha = 1 - 0.35 * distance;
    }
}

- (void)animateCardsIn {
    NSUInteger i = 0;
    for (SwarmHostCard* card in _cards) {
        card.alpha = 0;
        card.transform = CGAffineTransformMakeTranslation(0, 40);
        [UIView animateWithDuration:0.7 delay:0.06 * i usingSpringWithDamping:0.78 initialSpringVelocity:0.4
                            options:UIViewAnimationOptionAllowUserInteraction animations:^{
            card.alpha = 1;
            card.transform = CGAffineTransformIdentity;
        } completion:^(BOOL finished) {
            [self scrollViewDidScroll:self->_pager];
        }];
        i++;
    }
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [_timer invalidate];
    _timer = nil;
    if (self.window != nil) {
        __weak SwarmHomeView* weakSelf = self;
        _timer = [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer* timer) {
            [weakSelf tick];
        }];
        if (!_appeared) {
            _appeared = YES;
            [self layoutIfNeeded];
            [self animateCardsIn];
        }
    }
}

- (void)setHidden:(BOOL)hidden {
    BOOL wasHidden = self.hidden;
    [super setHidden:hidden];
    if (wasHidden && !hidden && _appeared) {
        [self tick];
    }
}

- (void)tick {
    if (self.hidden) {
        return;
    }
    for (SwarmHostCard* card in _cards) {
        [card refresh];
    }
}

@end
