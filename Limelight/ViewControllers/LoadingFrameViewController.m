//
//  LoadingFrameViewController.m
//  Moonlight
//
//  Created by Diego Waxemberg on 2/24/15.
//  Copyright (c) 2015 Moonlight Stream. All rights reserved.
//

#import "LoadingFrameViewController.h"

@implementation LoadingFrameViewController {
    BOOL presented;
};

- (void)viewDidLoad {
    [super viewDidLoad];
    // SwarmPlay Link: the whole screen while it connects, as Steam Link shows, its logo over the
    // spinner and what it's doing under it.
    self.view.backgroundColor = [UIColor colorWithRed:0x08/255.0 green:0x10/255.0 blue:0x2b/255.0 alpha:1];
    if (@available(iOS 13.0, *)) {
        self.loadingSpinner.activityIndicatorViewStyle = UIActivityIndicatorViewStyleLarge;
    }
    self.loadingSpinner.color = [UIColor whiteColor];

    UIImageView* logo = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"SwarmLogo"]];
    logo.contentMode = UIViewContentModeScaleAspectFit;
    logo.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:logo];

    UILabel* label = [[UILabel alloc] init];
    BOOL pt = [[[NSLocale preferredLanguages] firstObject] hasPrefix:@"pt"];
    label.text = pt ? @"Conectando ao SwarmPlay…" : @"Connecting to SwarmPlay…";
    label.textColor = [UIColor colorWithWhite:1 alpha:0.75];
    label.font = [UIFont systemFontOfSize:17 weight:UIFontWeightMedium];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:label];

    self.loadingSpinner.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [logo.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [logo.bottomAnchor constraintEqualToAnchor:self.loadingSpinner.topAnchor constant:-36],
        [logo.widthAnchor constraintEqualToConstant:120],
        [logo.heightAnchor constraintEqualToConstant:81],
        [self.loadingSpinner.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [self.loadingSpinner.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:30],
        [label.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [label.topAnchor constraintEqualToAnchor:self.loadingSpinner.bottomAnchor constant:24],
    ]];
}

- (UIViewController*) activeViewController {
    UIViewController *topController = [UIApplication sharedApplication].keyWindow.rootViewController;
    
    while (topController.presentedViewController) {
        topController = topController.presentedViewController;
    }
    
    return topController;
}

- (void)showLoadingFrame:(void (^)(void))completion {
    if (!presented) {
        Log(LOG_I, @"Loading frame presenting start");
        presented = YES;
        [[self activeViewController] presentViewController:self animated:NO completion:^{
            Log(LOG_I, @"Loading frame presenting complete");
            if (completion) {
                completion();
            }
        }];
    }
    else if (completion) {
        Log(LOG_E, @"Loading frame already shown!");
        completion();
    }
}

- (void)dismissLoadingFrame:(void (^)(void))completion {
    if (presented) {
        Log(LOG_I, @"Loading frame hiding start");
        [self dismissViewControllerAnimated:NO completion:^{
            Log(LOG_I, @"Loading frame hiding complete");
            
            // Since presented is set to NO here rather than
            // immediately in dismissLoadingFrame, we may
            // falsely avoid displaying the loading frame if
            // a dismiss is in progress while attempting to show
            // the frame. That's preferable to crashing due to
            // displaying the same VC twice though.
            //
            // This scenario can happen if the app is suspended
            // while the dismiss is in progress then on resume
            // it attempts to display it again before the dismiss
            // completes. It can be reproduced by rapidly pressing
            // Home and switching back to Moonlight while in the app grid.
            // It reproduces more easily if the VC transitions are animated.
            self->presented = NO;
            
            if (completion) {
                completion();
            }
        }];
    }
    else if (completion) {
        completion();
    }
}

- (BOOL)isShown {
    return presented;
}

@end
