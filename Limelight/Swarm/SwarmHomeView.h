//
//  SwarmHomeView.h
//  SwarmPlay Link
//
//  The home screen, like PlayStation Remote Play and Steam Link: one big card per PC with where it
//  is (at home, away through Tailscale, off) and one Play button that goes straight into SwarmPlay.
//

#import <UIKit/UIKit.h>
#import "SwarmUI.h"

@class TemporaryHost;

NS_ASSUME_NONNULL_BEGIN

@protocol SwarmHomeDelegate <NSObject>
- (void)swarmHomePlay:(TemporaryHost*)host;
- (void)swarmHomeMore:(TemporaryHost*)host sourceView:(UIView*)view;
- (void)swarmHomeCancel:(TemporaryHost*)host;
- (void)swarmHomeAddPC;
- (void)swarmHomeSettings;
@end

@interface SwarmHomeView : UIView

@property (nonatomic, weak, nullable) id<SwarmHomeDelegate> delegate;

/// The PCs to show; paired ones first.
- (void)setHosts:(NSArray<TemporaryHost*>*)hosts;

/// A card working on something: waking the PC, starting SwarmPlay. progress < 0 spins without a bar.
- (void)setBusyHost:(TemporaryHost*)host text:(NSString*)text progress:(float)progress cancellable:(BOOL)cancellable;
- (void)clearBusy;

/// For CI's screenshots: fixed states per host uuid, no polling.
@property (nonatomic, copy, nullable) NSDictionary<NSString*, NSNumber*>* demoReach;

@end

NS_ASSUME_NONNULL_END
