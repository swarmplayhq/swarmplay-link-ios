//
//  SwarmSheets.m
//  SwarmPlay Link
//
//  SwarmPlay Link is a fork of Moonlight for iOS (GPLv3); see LICENSE.txt.
//

#import "SwarmSheets.h"
#import "SwarmUI.h"

#pragma mark - Panel

@implementation SwarmPanelViewController {
    UIView* _panel;
    UIScrollView* _scroll;
}

- (instancetype)init {
    if ((self = [super initWithNibName:nil bundle:nil])) {
        self.modalPresentationStyle = UIModalPresentationOverFullScreen;
        self.modalTransitionStyle = UIModalTransitionStyleCrossDissolve;
        _stack = [[UIStackView alloc] init];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];

    UIVisualEffectView* blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark]];
    blur.frame = self.view.bounds;
    blur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:blur];

    UIView* dim = [[UIView alloc] initWithFrame:self.view.bounds];
    dim.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    dim.backgroundColor = [[SwarmUI deep] colorWithAlphaComponent:0.55];
    [self.view addSubview:dim];

    _panel = [[UIView alloc] init];
    _panel.translatesAutoresizingMaskIntoConstraints = NO;
    _panel.backgroundColor = [SwarmUI ink];
    _panel.layer.cornerRadius = 28;
    _panel.layer.cornerCurve = kCACornerCurveContinuous;
    _panel.layer.borderWidth = 1;
    _panel.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.10].CGColor;
    _panel.layer.shadowColor = [UIColor blackColor].CGColor;
    _panel.layer.shadowOpacity = 0.5;
    _panel.layer.shadowRadius = 30;
    _panel.layer.shadowOffset = CGSizeMake(0, 16);
    [self.view addSubview:_panel];

    _scroll = [[UIScrollView alloc] init];
    _scroll.translatesAutoresizingMaskIntoConstraints = NO;
    _scroll.showsVerticalScrollIndicator = NO;
    _scroll.alwaysBounceVertical = NO;
    [_panel addSubview:_scroll];

    _stack.translatesAutoresizingMaskIntoConstraints = NO;
    _stack.axis = UILayoutConstraintAxisVertical;
    _stack.alignment = UIStackViewAlignmentCenter;
    _stack.spacing = 12;
    [_scroll addSubview:_stack];

    UILayoutGuide* safe = self.view.safeAreaLayoutGuide;
    NSLayoutConstraint* fitHeight = [_scroll.heightAnchor constraintEqualToAnchor:_stack.heightAnchor];
    fitHeight.priority = UILayoutPriorityDefaultHigh;
    NSLayoutConstraint* preferredWidth = [_panel.widthAnchor constraintEqualToConstant:540];
    preferredWidth.priority = UILayoutPriorityDefaultHigh;

    [NSLayoutConstraint activateConstraints:@[
        [_panel.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_panel.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        preferredWidth,
        [_panel.leadingAnchor constraintGreaterThanOrEqualToAnchor:safe.leadingAnchor constant:16],
        [_panel.trailingAnchor constraintLessThanOrEqualToAnchor:safe.trailingAnchor constant:-16],
        [_panel.topAnchor constraintGreaterThanOrEqualToAnchor:safe.topAnchor constant:12],
        [_panel.bottomAnchor constraintLessThanOrEqualToAnchor:safe.bottomAnchor constant:-12],

        [_scroll.leadingAnchor constraintEqualToAnchor:_panel.leadingAnchor],
        [_scroll.trailingAnchor constraintEqualToAnchor:_panel.trailingAnchor],
        [_scroll.topAnchor constraintEqualToAnchor:_panel.topAnchor constant:24],
        [_scroll.bottomAnchor constraintEqualToAnchor:_panel.bottomAnchor constant:-22],
        fitHeight,

        [_stack.leadingAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.leadingAnchor constant:28],
        [_stack.trailingAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.trailingAnchor constant:-28],
        [_stack.topAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.topAnchor],
        [_stack.bottomAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.bottomAnchor],
        [_stack.widthAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.widthAnchor constant:-56],
    ]];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    _panel.transform = CGAffineTransformMakeScale(0.92, 0.92);
    _panel.alpha = 0;
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [UIView animateWithDuration:0.5 delay:0 usingSpringWithDamping:0.75 initialSpringVelocity:0.5 options:0 animations:^{
        self->_panel.transform = CGAffineTransformIdentity;
        self->_panel.alpha = 1;
    } completion:nil];
}

- (UILabel*)addTitle:(NSString*)text {
    UILabel* label = [[UILabel alloc] init];
    label.text = text;
    label.font = [SwarmUI fontOfSize:24 weight:UIFontWeightHeavy];
    label.textColor = [UIColor whiteColor];
    label.textAlignment = NSTextAlignmentCenter;
    label.numberOfLines = 0;
    [_stack addArrangedSubview:label];
    [label.widthAnchor constraintEqualToAnchor:_stack.widthAnchor].active = YES;
    return label;
}

- (UILabel*)addBody:(NSString*)text {
    UILabel* label = [[UILabel alloc] init];
    label.text = text;
    label.font = [SwarmUI fontOfSize:15 weight:UIFontWeightMedium];
    label.textColor = [SwarmUI dim];
    label.textAlignment = NSTextAlignmentCenter;
    label.numberOfLines = 0;
    [_stack addArrangedSubview:label];
    [label.widthAnchor constraintEqualToAnchor:_stack.widthAnchor].active = YES;
    return label;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    return UIInterfaceOrientationMaskLandscape;
}

@end

#pragma mark - PIN

@implementation SwarmPinViewController {
    NSString* _pin;
    NSString* _hostName;
    void (^_onCancel)(void);
}

- (instancetype)initWithPIN:(NSString*)pin hostName:(NSString*)hostName onCancel:(void (^)(void))onCancel {
    if ((self = [super init])) {
        _pin = [pin copy];
        _hostName = [hostName copy];
        _onCancel = [onCancel copy];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    [self addTitle:_hostName.length > 0 ? [NSString stringWithFormat:SwarmL(@"Pair with %@"), _hostName] : SwarmL(@"Pair with your PC")];

    // The PIN, big and spaced out, each digit on its own key like the PS5's code screens.
    UIStackView* digits = [[UIStackView alloc] init];
    digits.axis = UILayoutConstraintAxisHorizontal;
    digits.spacing = 12;
    for (NSUInteger i = 0; i < _pin.length; i++) {
        UILabel* digit = [[UILabel alloc] init];
        digit.translatesAutoresizingMaskIntoConstraints = NO;
        digit.text = [_pin substringWithRange:NSMakeRange(i, 1)];
        digit.font = [UIFont monospacedDigitSystemFontOfSize:46 weight:UIFontWeightHeavy];
        digit.textColor = [SwarmUI navy];
        digit.textAlignment = NSTextAlignmentCenter;
        digit.backgroundColor = [UIColor whiteColor];
        digit.layer.cornerRadius = 16;
        digit.layer.cornerCurve = kCACornerCurveContinuous;
        digit.layer.masksToBounds = YES;
        [NSLayoutConstraint activateConstraints:@[
            [digit.widthAnchor constraintEqualToConstant:64],
            [digit.heightAnchor constraintEqualToConstant:78],
        ]];
        [digits addArrangedSubview:digit];
    }
    digits.accessibilityLabel = _pin;
    [self.stack addArrangedSubview:digits];
    [self.stack setCustomSpacing:18 afterView:self.stack.arrangedSubviews.firstObject];
    [self.stack setCustomSpacing:18 afterView:digits];

    [self addBody:SwarmL(@"Type it in SwarmPlay on the PC: Settings → Remote play → Pair a device.")];

    UIButton* cancel = [SwarmUI secondaryButtonWithTitle:SwarmL(@"Cancel") symbol:nil];
    [cancel addTarget:self action:@selector(cancelTapped) forControlEvents:UIControlEventPrimaryActionTriggered];
    [self.stack addArrangedSubview:cancel];
    [cancel.heightAnchor constraintEqualToConstant:48].active = YES;
    [cancel.widthAnchor constraintGreaterThanOrEqualToConstant:160].active = YES;
}

- (void)cancelTapped {
    [SwarmUI tapFeedback];
    void (^onCancel)(void) = _onCancel;
    _onCancel = nil;
    if (onCancel != nil) {
        onCancel();
    }
}

@end

#pragma mark - Tailscale

@implementation SwarmTailscaleViewController {
    NSString* _hostName;
    void (^_onRetry)(void);
}

static NSString* const kTailscaleAppStore = @"https://apps.apple.com/app/tailscale/id1470499037";

- (instancetype)initWithHostName:(NSString*)hostName onRetry:(void (^)(void))onRetry {
    if ((self = [super init])) {
        _hostName = [hostName copy];
        _onRetry = [onRetry copy];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    UIImageView* icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"lock.shield.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:40 weight:UIImageSymbolWeightBold]]];
    icon.tintColor = [SwarmUI accent];
    [self.stack addArrangedSubview:icon];

    [self addTitle:SwarmL(@"Turn on Tailscale to play away from home")];
    NSString* name = _hostName.length > 0 ? _hostName : SwarmL(@"your PC");
    [self addBody:[NSString stringWithFormat:SwarmL(@"Away from home, SwarmPlay Link reaches %@ through Tailscale. Apps installed outside the App Store can't bring their own VPN, so the official Tailscale app has to be installed and on, signed in to the same account as the PC."), name]];

    UIStackView* row = [[UIStackView alloc] init];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 12;
    row.distribution = UIStackViewDistributionFillEqually;

    UIButton* open = [SwarmUI primaryButtonWithTitle:SwarmL(@"Open Tailscale") symbol:@"arrow.up.forward.app"];
    [open addTarget:self action:@selector(openTapped) forControlEvents:UIControlEventPrimaryActionTriggered];
    [row addArrangedSubview:open];

    UIButton* retry = [SwarmUI secondaryButtonWithTitle:SwarmL(@"Try again") symbol:@"arrow.clockwise"];
    [retry addTarget:self action:@selector(retryTapped) forControlEvents:UIControlEventPrimaryActionTriggered];
    [row addArrangedSubview:retry];
    [self.stack addArrangedSubview:row];
    [row.heightAnchor constraintEqualToConstant:50].active = YES;
    [row.widthAnchor constraintEqualToAnchor:self.stack.widthAnchor].active = YES;
    [self.stack setCustomSpacing:18 afterView:self.stack.arrangedSubviews[self.stack.arrangedSubviews.count - 2]];

    UIButton* later = [UIButton buttonWithType:UIButtonTypeSystem];
    [later setTitle:SwarmL(@"Not now") forState:UIControlStateNormal];
    later.titleLabel.font = [SwarmUI fontOfSize:15 weight:UIFontWeightSemibold];
    later.tintColor = [SwarmUI dim];
    [later addTarget:self action:@selector(laterTapped) forControlEvents:UIControlEventPrimaryActionTriggered];
    [self.stack addArrangedSubview:later];
}

- (void)openTapped {
    [SwarmUI tapFeedback];
    // The Tailscale app when it's installed, its App Store page when it isn't.
    UIApplication* app = [UIApplication sharedApplication];
    [app openURL:[NSURL URLWithString:@"tailscale://"] options:@{} completionHandler:^(BOOL success) {
        if (!success) {
            [app openURL:[NSURL URLWithString:kTailscaleAppStore] options:@{} completionHandler:nil];
        }
    }];
}

- (void)retryTapped {
    [SwarmUI tapFeedback];
    void (^onRetry)(void) = _onRetry;
    _onRetry = nil;
    [self dismissViewControllerAnimated:YES completion:^{
        if (onRetry != nil) {
            onRetry();
        }
    }];
}

- (void)laterTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

@end
