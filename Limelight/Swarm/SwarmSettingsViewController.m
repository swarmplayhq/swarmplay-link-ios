//
//  SwarmSettingsViewController.m
//  SwarmPlay Link
//
//  SwarmPlay Link is a fork of Moonlight for iOS (GPLv3); see LICENSE.txt.
//

#import "SwarmSettingsViewController.h"
#import "SwarmUI.h"
#import "DataManager.h"
#import "TemporarySettings.h"
#import "OnScreenControls.h"

#import <VideoToolbox/VideoToolbox.h>
#import <AVFoundation/AVFoundation.h>

#pragma mark - Saving

/// Reads the stored settings, lets the block change them, and saves them all back.
static void SwarmSaveSettings(void (^mutate)(TemporarySettings* s)) {
    DataManager* dataMan = [[DataManager alloc] init];
    TemporarySettings* s = [dataMan getSettings];
    mutate(s);
    [dataMan saveSettingsWithBitrate:[s.bitrate integerValue]
                           framerate:[s.framerate integerValue]
                              height:[s.height integerValue]
                               width:[s.width integerValue]
                         audioConfig:[s.audioConfig integerValue] > 0 ? [s.audioConfig integerValue] : 2
                    onscreenControls:[s.onscreenControls integerValue]
                       optimizeGames:s.optimizeGames
                     multiController:s.multiController
                     swapABXYButtons:s.swapABXYButtons
                           audioOnPC:s.playAudioOnPC
                      preferredCodec:s.preferredCodec
                      useFramePacing:s.useFramePacing
                           enableHdr:s.enableHdr
                      btMouseSupport:s.btMouseSupport
                   absoluteTouchMode:s.absoluteTouchMode
                        statsOverlay:s.statsOverlay];
}

static TemporarySettings* SwarmCurrentSettings(void) {
    return [[[DataManager alloc] init] getSettings];
}

static BOOL SwarmSupportsHEVC(void) {
    return VTIsHardwareDecodeSupported(kCMVideoCodecType_HEVC);
}

static BOOL SwarmSupportsAV1(void) {
#if defined(__IPHONE_16_0)
    return VTIsHardwareDecodeSupported(kCMVideoCodecType_AV1);
#else
    return NO;
#endif
}

static BOOL SwarmSupportsHDR(void) {
    return SwarmSupportsHEVC() && (AVPlayer.availableHDRModes & AVPlayerHDRModeHDR10) != 0;
}

static const int SwarmBitrateTable[] = {
    500, 1000, 1500, 2000, 2500, 3000, 4000, 5000, 6000, 7000, 8000, 9000, 10000, 12000, 15000,
    18000, 20000, 30000, 40000, 50000, 60000, 70000, 80000, 100000, 120000, 150000,
};
static const int SwarmBitrateCount = sizeof(SwarmBitrateTable) / sizeof(*SwarmBitrateTable);

static int SwarmBitrateIndex(NSInteger kbps) {
    for (int i = 0; i < SwarmBitrateCount; i++) {
        if (kbps <= SwarmBitrateTable[i]) {
            return i;
        }
    }
    return SwarmBitrateCount - 1;
}

#pragma mark - Rows

@interface SwarmRow : NSObject
@property (nonatomic, copy) NSString* title;
@property (nonatomic, copy, nullable) NSString* symbol;
@property (nonatomic, copy, nullable) NSString* (^value)(void);
@property (nonatomic, copy, nullable) BOOL (^isOn)(void);
@property (nonatomic, copy, nullable) void (^toggled)(BOOL on);
@property (nonatomic, copy, nullable) void (^tapped)(void);
@property (nonatomic, copy, nullable) BOOL (^checked)(void);
@property (nonatomic) BOOL bitrateSlider;
@property (nonatomic) BOOL disabled;
+ (instancetype)rowWithTitle:(NSString*)title symbol:(nullable NSString*)symbol;
@end

@implementation SwarmRow
+ (instancetype)rowWithTitle:(NSString*)title symbol:(NSString*)symbol {
    SwarmRow* row = [[SwarmRow alloc] init];
    row.title = title;
    row.symbol = symbol;
    return row;
}
@end

@interface SwarmSection : NSObject
@property (nonatomic, copy, nullable) NSString* header;
@property (nonatomic, copy, nullable) NSString* footer;
@property (nonatomic, copy) NSArray<SwarmRow*>* rows;
+ (instancetype)header:(nullable NSString*)header footer:(nullable NSString*)footer rows:(NSArray<SwarmRow*>*)rows;
@end

@implementation SwarmSection
+ (instancetype)header:(NSString*)header footer:(NSString*)footer rows:(NSArray<SwarmRow*>*)rows {
    SwarmSection* section = [[SwarmSection alloc] init];
    section.header = header;
    section.footer = footer;
    section.rows = rows;
    return section;
}
@end

#pragma mark - Base table

@interface SwarmTableViewController : UITableViewController
@property (nonatomic, copy) NSArray<SwarmSection*>* sections;
- (NSArray<SwarmSection*>*)buildSections;
- (void)rebuild;
@end

@implementation SwarmTableViewController

- (instancetype)init {
    return [super initWithStyle:UITableViewStyleInsetGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.backgroundColor = [SwarmUI ink];
    self.tableView.separatorColor = [UIColor colorWithWhite:1 alpha:0.08];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 52;
    [self rebuild];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    // Coming back from a choice: show what was picked.
    [self rebuild];
}

- (NSArray<SwarmSection*>*)buildSections {
    return @[];
}

- (void)rebuild {
    self.sections = [self buildSections];
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView*)tableView {
    return self.sections.count;
}

- (NSInteger)tableView:(UITableView*)tableView numberOfRowsInSection:(NSInteger)section {
    return self.sections[section].rows.count;
}

- (NSString*)tableView:(UITableView*)tableView titleForHeaderInSection:(NSInteger)section {
    return self.sections[section].header;
}

- (NSString*)tableView:(UITableView*)tableView titleForFooterInSection:(NSInteger)section {
    return self.sections[section].footer;
}

- (void)tableView:(UITableView*)tableView willDisplayHeaderView:(UIView*)view forSection:(NSInteger)section {
    if ([view isKindOfClass:[UITableViewHeaderFooterView class]]) {
        ((UITableViewHeaderFooterView*)view).textLabel.textColor = [SwarmUI accent];
    }
}

- (void)tableView:(UITableView*)tableView willDisplayFooterView:(UIView*)view forSection:(NSInteger)section {
    if ([view isKindOfClass:[UITableViewHeaderFooterView class]]) {
        ((UITableViewHeaderFooterView*)view).textLabel.textColor = [UIColor colorWithWhite:1 alpha:0.5];
    }
}

- (UITableViewCell*)tableView:(UITableView*)tableView cellForRowAtIndexPath:(NSIndexPath*)indexPath {
    SwarmRow* row = self.sections[indexPath.section].rows[indexPath.row];
    UITableViewCell* cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    cell.backgroundColor = [UIColor colorWithWhite:1 alpha:0.06];
    cell.textLabel.text = row.title;
    cell.textLabel.textColor = row.disabled ? [UIColor colorWithWhite:1 alpha:0.35] : [UIColor whiteColor];
    cell.textLabel.font = [SwarmUI fontOfSize:17 weight:UIFontWeightMedium];
    cell.textLabel.numberOfLines = 0;
    cell.detailTextLabel.textColor = [SwarmUI dim];
    cell.detailTextLabel.font = [SwarmUI fontOfSize:16 weight:UIFontWeightRegular];
    if (row.symbol != nil) {
        cell.imageView.image = [UIImage systemImageNamed:row.symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightSemibold]];
        cell.imageView.tintColor = [SwarmUI accent];
    }
    UIView* selected = [[UIView alloc] init];
    selected.backgroundColor = [[SwarmUI accent] colorWithAlphaComponent:0.18];
    cell.selectedBackgroundView = selected;

    if (row.bitrateSlider) {
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.text = nil;
        [self buildBitrateSliderInCell:cell];
    }
    else if (row.toggled != nil) {
        UISwitch* toggle = [[UISwitch alloc] init];
        toggle.onTintColor = [SwarmUI accent];
        toggle.on = row.isOn != nil && row.isOn();
        toggle.enabled = !row.disabled;
        toggle.tag = indexPath.section * 1000 + indexPath.row;
        [toggle addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = toggle;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    else if (row.checked != nil) {
        cell.accessoryType = row.checked() ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
        cell.tintColor = [SwarmUI accent];
    }
    else if (row.tapped != nil) {
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    else {
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    if (row.value != nil) {
        cell.detailTextLabel.text = row.value();
    }
    return cell;
}

- (void)buildBitrateSliderInCell:(UITableViewCell*)cell {
    UILabel* label = [[UILabel alloc] init];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.font = [SwarmUI fontOfSize:16 weight:UIFontWeightSemibold];
    label.textColor = [UIColor whiteColor];
    label.tag = 77;
    UISlider* slider = [[UISlider alloc] init];
    slider.translatesAutoresizingMaskIntoConstraints = NO;
    slider.minimumValue = 0;
    slider.maximumValue = SwarmBitrateCount - 1;
    slider.minimumTrackTintColor = [SwarmUI accent];
    NSInteger kbps = [SwarmCurrentSettings().bitrate integerValue];
    slider.value = SwarmBitrateIndex(kbps);
    label.text = [NSString stringWithFormat:SwarmL(@"%.1f Mbps"), SwarmBitrateTable[SwarmBitrateIndex(kbps)] / 1000.0];
    [slider addTarget:self action:@selector(bitrateMoved:) forControlEvents:UIControlEventValueChanged];
    [slider addTarget:self action:@selector(bitrateDone:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [cell.contentView addSubview:label];
    [cell.contentView addSubview:slider];
    UILayoutGuide* m = cell.contentView.layoutMarginsGuide;
    [NSLayoutConstraint activateConstraints:@[
        [label.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
        [label.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
        [label.widthAnchor constraintEqualToConstant:96],
        [slider.leadingAnchor constraintEqualToAnchor:label.trailingAnchor constant:12],
        [slider.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
        [slider.topAnchor constraintEqualToAnchor:m.topAnchor constant:4],
        [slider.bottomAnchor constraintEqualToAnchor:m.bottomAnchor constant:-4],
    ]];
}

- (void)bitrateMoved:(UISlider*)slider {
    int index = MAX(0, MIN(SwarmBitrateCount - 1, (int)lroundf(slider.value)));
    UILabel* label = [slider.superview viewWithTag:77];
    label.text = [NSString stringWithFormat:SwarmL(@"%.1f Mbps"), SwarmBitrateTable[index] / 1000.0];
}

- (void)bitrateDone:(UISlider*)slider {
    int index = MAX(0, MIN(SwarmBitrateCount - 1, (int)lroundf(slider.value)));
    [slider setValue:index animated:YES];
    SwarmSaveSettings(^(TemporarySettings* s) {
        s.bitrate = @(SwarmBitrateTable[index]);
    });
}

- (void)switchChanged:(UISwitch*)toggle {
    NSInteger section = toggle.tag / 1000, index = toggle.tag % 1000;
    if (section >= (NSInteger)self.sections.count || index >= (NSInteger)self.sections[section].rows.count) {
        return;
    }
    SwarmRow* row = self.sections[section].rows[index];
    [SwarmUI tapFeedback];
    if (row.toggled != nil) {
        row.toggled(toggle.on);
    }
    // Rows can depend on each other (bitrate under automatic bitrate, layout under touch controls).
    dispatch_async(dispatch_get_main_queue(), ^{
        NSArray<SwarmSection*>* before = self.sections;
        NSArray<SwarmSection*>* after = [self buildSections];
        BOOL sameShape = before.count == after.count;
        for (NSUInteger i = 0; sameShape && i < before.count; i++) {
            sameShape = before[i].rows.count == after[i].rows.count;
        }
        self.sections = after;
        if (sameShape) {
            return;
        }
        [UIView transitionWithView:self.tableView duration:0.25 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{
            [self.tableView reloadData];
        } completion:nil];
    });
}

- (void)tableView:(UITableView*)tableView didSelectRowAtIndexPath:(NSIndexPath*)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    SwarmRow* row = self.sections[indexPath.section].rows[indexPath.row];
    if (row.disabled || row.tapped == nil) {
        return;
    }
    [SwarmUI tapFeedback];
    row.tapped();
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    return UIInterfaceOrientationMaskLandscape;
}

@end

#pragma mark - A list of choices

@interface SwarmChoiceViewController : SwarmTableViewController
- (instancetype)initWithTitle:(NSString*)title options:(NSArray<NSString*>*)options footer:(nullable NSString*)footer
                     selected:(NSInteger (^)(void))selected onSelect:(void (^)(NSInteger index))onSelect;
/// details: a grey value on the right of each option (an empty string for none).
- (instancetype)initWithTitle:(NSString*)title options:(NSArray<NSString*>*)options details:(nullable NSArray<NSString*>*)details
                       footer:(nullable NSString*)footer
                     selected:(NSInteger (^)(void))selected onSelect:(void (^)(NSInteger index))onSelect;
@end

@implementation SwarmChoiceViewController {
    NSArray<NSString*>* _options;
    NSArray<NSString*>* _details;
    NSInteger (^_selected)(void);
    void (^_onSelect)(NSInteger index);
    NSString* _footer;
}

- (instancetype)initWithTitle:(NSString*)title options:(NSArray<NSString*>*)options footer:(NSString*)footer
                     selected:(NSInteger (^)(void))selected onSelect:(void (^)(NSInteger index))onSelect {
    return [self initWithTitle:title options:options details:nil footer:footer selected:selected onSelect:onSelect];
}

- (instancetype)initWithTitle:(NSString*)title options:(NSArray<NSString*>*)options details:(NSArray<NSString*>*)details
                       footer:(NSString*)footer
                     selected:(NSInteger (^)(void))selected onSelect:(void (^)(NSInteger index))onSelect {
    if ((self = [super init])) {
        self.title = title;
        _options = [options copy];
        _details = [details copy];
        _footer = [footer copy];
        _selected = [selected copy];
        _onSelect = [onSelect copy];
    }
    return self;
}

- (NSArray<SwarmSection*>*)buildSections {
    NSMutableArray* rows = [NSMutableArray array];
    for (NSUInteger i = 0; i < _options.count; i++) {
        SwarmRow* row = [SwarmRow rowWithTitle:_options[i] symbol:nil];
        if (i < _details.count && _details[i].length > 0) {
            NSString* detail = _details[i];
            row.value = ^NSString* { return detail; };
        }
        NSInteger (^selected)(void) = _selected;
        void (^onSelect)(NSInteger) = _onSelect;
        __weak SwarmChoiceViewController* weakSelf = self;
        row.checked = ^BOOL {
            return selected() == (NSInteger)i;
        };
        row.tapped = ^{
            onSelect((NSInteger)i);
            [weakSelf rebuild];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [weakSelf.navigationController popViewControllerAnimated:YES];
            });
        };
        [rows addObject:row];
    }
    return @[[SwarmSection header:nil footer:_footer rows:rows]];
}

@end

#pragma mark - Advanced

@interface SwarmAdvancedSettingsViewController : SwarmTableViewController
@end

@implementation SwarmAdvancedSettingsViewController

- (instancetype)init {
    if ((self = [super init])) {
        self.title = SwarmL(@"Advanced");
    }
    return self;
}

- (void)pushChoice:(NSString*)title options:(NSArray<NSString*>*)options footer:(NSString*)footer
          selected:(NSInteger (^)(void))selected onSelect:(void (^)(NSInteger))onSelect {
    SwarmChoiceViewController* choice = [[SwarmChoiceViewController alloc] initWithTitle:title options:options footer:footer selected:selected onSelect:onSelect];
    [self.navigationController pushViewController:choice animated:YES];
}

- (NSArray<SwarmSection*>*)buildSections {
    __weak SwarmAdvancedSettingsViewController* weakSelf = self;
    TemporarySettings* current = SwarmCurrentSettings();
    NSMutableArray* sections = [NSMutableArray array];

    // Stream
    NSMutableArray* stream = [NSMutableArray array];
    SwarmRow* autoBitrate = [SwarmRow rowWithTitle:SwarmL(@"Automatic bitrate") symbol:@"speedometer"];
    autoBitrate.isOn = ^BOOL { return [SwarmSettings autoBitrate]; };
    autoBitrate.toggled = ^(BOOL on) { [SwarmSettings setAutoBitrate:on]; };
    [stream addObject:autoBitrate];
    if (![SwarmSettings autoBitrate]) {
        SwarmRow* slider = [SwarmRow rowWithTitle:@"" symbol:nil];
        slider.bitrateSlider = YES;
        [stream addObject:slider];
    }

    // Codec choices follow what this device decodes in hardware.
    NSMutableArray* codecNames = [NSMutableArray arrayWithObjects:SwarmL(@"Auto"), @"H.264", nil];
    NSMutableArray* codecValues = [NSMutableArray arrayWithObjects:@((int)CODEC_PREF_AUTO), @((int)CODEC_PREF_H264), nil];
    if (SwarmSupportsHEVC()) {
        [codecNames addObject:@"HEVC (H.265)"];
        [codecValues addObject:@((int)CODEC_PREF_HEVC)];
    }
    if (SwarmSupportsAV1()) {
        [codecNames addObject:@"AV1"];
        [codecValues addObject:@((int)CODEC_PREF_AV1)];
    }
    SwarmRow* codec = [SwarmRow rowWithTitle:SwarmL(@"Video codec") symbol:@"film"];
    codec.value = ^NSString* {
        NSUInteger i = [codecValues indexOfObject:@((int)SwarmCurrentSettings().preferredCodec)];
        return i != NSNotFound ? codecNames[i] : codecNames[0];
    };
    codec.tapped = ^{
        [weakSelf pushChoice:SwarmL(@"Video codec") options:codecNames
                      footer:SwarmL(@"Auto picks the best one your iPhone and PC both handle.")
                    selected:^NSInteger {
            NSUInteger i = [codecValues indexOfObject:@((int)SwarmCurrentSettings().preferredCodec)];
            return i != NSNotFound ? (NSInteger)i : 0;
        } onSelect:^(NSInteger index) {
            SwarmSaveSettings(^(TemporarySettings* s) {
                s.preferredCodec = (typeof(s.preferredCodec))[codecValues[index] intValue];
            });
        }];
    };
    [stream addObject:codec];

    if (SwarmSupportsHDR()) {
        SwarmRow* hdr = [SwarmRow rowWithTitle:@"HDR" symbol:@"sun.max"];
        hdr.isOn = ^BOOL { return SwarmCurrentSettings().enableHdr; };
        hdr.toggled = ^(BOOL on) { SwarmSaveSettings(^(TemporarySettings* s) { s.enableHdr = on; }); };
        [stream addObject:hdr];
    }

    SwarmRow* pacing = [SwarmRow rowWithTitle:SwarmL(@"Smoother video") symbol:@"waveform.path"];
    pacing.isOn = ^BOOL { return SwarmCurrentSettings().useFramePacing; };
    pacing.toggled = ^(BOOL on) { SwarmSaveSettings(^(TemporarySettings* s) { s.useFramePacing = on; }); };
    [stream addObject:pacing];

    SwarmRow* stats = [SwarmRow rowWithTitle:SwarmL(@"Stream statistics") symbol:@"chart.bar"];
    stats.isOn = ^BOOL { return SwarmCurrentSettings().statsOverlay; };
    stats.toggled = ^(BOOL on) { SwarmSaveSettings(^(TemporarySettings* s) { s.statsOverlay = on; }); };
    [stream addObject:stats];

    NSString* streamFooter = [SwarmSettings autoBitrate]
        ? [NSString stringWithFormat:SwarmL(@"Automatic bitrate follows the quality and frame rate, and stays under %ld Mbps away from home. Smoother video evens out frames at the cost of a little delay."), (long)([SwarmSettings awayBitrateCap] / 1000)]
        : SwarmL(@"Higher bitrates look sharper but need a faster network. Smoother video evens out frames at the cost of a little delay.");
    [sections addObject:[SwarmSection header:SwarmL(@"Stream") footer:streamFooter rows:stream]];

    // Touch
    BOOL touchOn = [current.onscreenControls integerValue] != OnScreenControlsLevelOff && !current.absoluteTouchMode;
    NSMutableArray* touch = [NSMutableArray array];
    NSArray* touchModes = @[SwarmL(@"Trackpad"), SwarmL(@"Touchscreen")];
    SwarmRow* touchMode = [SwarmRow rowWithTitle:SwarmL(@"Touch works as") symbol:@"hand.point.up.left"];
    touchMode.value = ^NSString* { return touchModes[SwarmCurrentSettings().absoluteTouchMode ? 1 : 0]; };
    touchMode.tapped = ^{
        [weakSelf pushChoice:SwarmL(@"Touch works as") options:touchModes
                      footer:SwarmL(@"Trackpad moves the PC's pointer like a laptop's. Touchscreen clicks where you tap, and hides the touch controls.")
                    selected:^NSInteger { return SwarmCurrentSettings().absoluteTouchMode ? 1 : 0; }
                    onSelect:^(NSInteger index) {
            SwarmSaveSettings(^(TemporarySettings* s) { s.absoluteTouchMode = index == 1; });
        }];
    };
    [touch addObject:touchMode];
    if (touchOn) {
        NSArray* layouts = @[SwarmL(@"Auto"), SwarmL(@"Simple"), SwarmL(@"Full")];
        SwarmRow* layout = [SwarmRow rowWithTitle:SwarmL(@"Touch controls layout") symbol:@"gamecontroller"];
        layout.value = ^NSString* {
            NSInteger level = [SwarmCurrentSettings().onscreenControls integerValue];
            return layouts[MAX(0, MIN(2, level - 1))];
        };
        layout.tapped = ^{
            [weakSelf pushChoice:SwarmL(@"Touch controls layout") options:layouts
                          footer:SwarmL(@"Auto shows only the buttons a connected controller is missing.")
                        selected:^NSInteger { return MAX(0, MIN(2, [SwarmCurrentSettings().onscreenControls integerValue] - 1)); }
                        onSelect:^(NSInteger index) {
                SwarmSaveSettings(^(TemporarySettings* s) { s.onscreenControls = @(index + 1); });
            }];
        };
        [touch addObject:layout];
    }
    [sections addObject:[SwarmSection header:SwarmL(@"Touch") footer:nil rows:touch]];

    // Controllers
    NSMutableArray* controllers = [NSMutableArray array];
    SwarmRow* multi = [SwarmRow rowWithTitle:SwarmL(@"Each controller is its own player") symbol:@"person.2"];
    multi.isOn = ^BOOL { return SwarmCurrentSettings().multiController; };
    multi.toggled = ^(BOOL on) { SwarmSaveSettings(^(TemporarySettings* s) { s.multiController = on; }); };
    [controllers addObject:multi];
    SwarmRow* swap = [SwarmRow rowWithTitle:SwarmL(@"Swap A/B and X/Y") symbol:@"arrow.left.arrow.right"];
    swap.isOn = ^BOOL { return SwarmCurrentSettings().swapABXYButtons; };
    swap.toggled = ^(BOOL on) { SwarmSaveSettings(^(TemporarySettings* s) { s.swapABXYButtons = on; }); };
    [controllers addObject:swap];
    SwarmRow* mouse = [SwarmRow rowWithTitle:SwarmL(@"Citrix X1 mouse") symbol:@"computermouse"];
    mouse.isOn = ^BOOL { return SwarmCurrentSettings().btMouseSupport; };
    mouse.toggled = ^(BOOL on) { SwarmSaveSettings(^(TemporarySettings* s) { s.btMouseSupport = on; }); };
    [controllers addObject:mouse];
    [sections addObject:[SwarmSection header:SwarmL(@"Controllers") footer:SwarmL(@"Swap A/B and X/Y matches Nintendo-style layouts.") rows:controllers]];

    // PC
    NSMutableArray* pc = [NSMutableArray array];
    SwarmRow* audio = [SwarmRow rowWithTitle:SwarmL(@"Also play sound on the PC") symbol:@"speaker.wave.2"];
    audio.isOn = ^BOOL { return SwarmCurrentSettings().playAudioOnPC; };
    audio.toggled = ^(BOOL on) { SwarmSaveSettings(^(TemporarySettings* s) { s.playAudioOnPC = on; }); };
    [pc addObject:audio];
    SwarmRow* optimize = [SwarmRow rowWithTitle:SwarmL(@"Let the PC adjust game settings") symbol:@"slider.horizontal.3"];
    optimize.isOn = ^BOOL { return SwarmCurrentSettings().optimizeGames; };
    optimize.toggled = ^(BOOL on) { SwarmSaveSettings(^(TemporarySettings* s) { s.optimizeGames = on; }); };
    [pc addObject:optimize];
    [sections addObject:[SwarmSection header:SwarmL(@"PC") footer:nil rows:pc]];

    return sections;
}

@end

#pragma mark - Settings

@interface SwarmMainSettingsTable : SwarmTableViewController
/// Quality's list of choices, ready to push.
- (UIViewController*)qualityChoice;
@end

@implementation SwarmMainSettingsTable

- (instancetype)init {
    if ((self = [super init])) {
        self.title = SwarmL(@"Settings");
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(doneTapped)];
}

- (void)doneTapped {
    [SwarmUI tapFeedback];
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)pushChoice:(NSString*)title options:(NSArray<NSString*>*)options footer:(NSString*)footer
          selected:(NSInteger (^)(void))selected onSelect:(void (^)(NSInteger))onSelect {
    SwarmChoiceViewController* choice = [[SwarmChoiceViewController alloc] initWithTitle:title options:options footer:footer selected:selected onSelect:onSelect];
    [self.navigationController pushViewController:choice animated:YES];
}

/// The qualities this device offers, in order.
static NSArray<NSNumber*>* SwarmQualityValues(void) {
    NSMutableArray* values = [NSMutableArray arrayWithObjects:@(SwarmQualityAutomatic), @(SwarmQuality720), @(SwarmQuality1080), @(SwarmQuality1440), nil];
    if ([SwarmSettings supports4K]) {
        [values addObject:@(SwarmQuality4K)];
    }
    // Last, like Moonlight's full-screen and custom sizes after its named ones.
    [values addObject:@(SwarmQualityDevice)];
    return values;
}

static NSString* SwarmQualityName(SwarmQuality quality) {
    switch (quality) {
        case SwarmQualityDevice:
            return [NSString stringWithFormat:SwarmL(@"This %@'s screen"), [SwarmSettings deviceKind]];
        case SwarmQuality720:
            return @"720p";
        case SwarmQuality1080:
            return @"1080p";
        case SwarmQuality1440:
            return @"1440p";
        case SwarmQuality4K:
            return @"4K";
        case SwarmQualityAutomatic:
        default:
            return SwarmL(@"Automatic");
    }
}

static NSInteger SwarmQualityIndex(void) {
    NSUInteger i = [SwarmQualityValues() indexOfObject:@([SwarmSettings quality])];
    return i != NSNotFound ? (NSInteger)i : 0;
}

- (UIViewController*)qualityChoice {
    NSArray<NSNumber*>* values = SwarmQualityValues();
    NSMutableArray* names = [NSMutableArray array];
    NSMutableArray* details = [NSMutableArray array];
    for (NSNumber* value in values) {
        SwarmQuality q = (SwarmQuality)[value integerValue];
        [names addObject:SwarmQualityName(q)];
        // The screen's own size, since it's no named resolution.
        [details addObject:q == SwarmQualityDevice ? [SwarmSettings describeSize:[SwarmSettings deviceScreenSize]] : @""];
    }
    NSString* footer = [NSString stringWithFormat:SwarmL(@"Automatic streams 1080p at home and a lighter 720p away from home. This %1$@'s screen streams at its exact size; if the PC's screen has another shape, the picture may show black bars, because the PC streams its own screen. Higher qualities need a faster network."),
                        [SwarmSettings deviceKind]];
    return [[SwarmChoiceViewController alloc] initWithTitle:SwarmL(@"Quality") options:names details:details footer:footer
                                                   selected:^NSInteger { return SwarmQualityIndex(); }
                                                   onSelect:^(NSInteger index) {
        SwarmQuality q = (SwarmQuality)[values[index] integerValue];
        [SwarmSettings setQuality:q];
        // Stored like Moonlight's own resolutions (a custom one, for the screen's size); the stream
        // asks for the size again when it starts.
        CGSize size = [SwarmSettings sizeForQuality:q away:NO];
        SwarmSaveSettings(^(TemporarySettings* s) {
            s.width = @((NSInteger)size.width);
            s.height = @((NSInteger)size.height);
        });
    }];
}

- (NSArray<SwarmSection*>*)buildSections {
    __weak SwarmMainSettingsTable* weakSelf = self;
    NSMutableArray* sections = [NSMutableArray array];

    // Picture
    BOOL deviceScreen = [SwarmSettings quality] == SwarmQualityDevice;
    SwarmRow* quality = [SwarmRow rowWithTitle:SwarmL(@"Quality") symbol:@"sparkles.tv"];
    quality.value = ^NSString* {
        SwarmQuality q = [SwarmSettings quality];
        // "2532 × 1170" says it in less room than the screen's name.
        return q == SwarmQualityDevice ? [SwarmSettings describeSize:[SwarmSettings deviceScreenSize]] : SwarmQualityName(q);
    };
    quality.tapped = ^{
        SwarmMainSettingsTable* strongSelf = weakSelf;
        [strongSelf.navigationController pushViewController:[strongSelf qualityChoice] animated:YES];
    };

    NSMutableArray* fpsValues = [NSMutableArray arrayWithObjects:@30, @60, nil];
    if ([SwarmSettings supports120]) {
        [fpsValues addObject:@120];
    }
    NSMutableArray* fpsNames = [NSMutableArray array];
    for (NSNumber* fps in fpsValues) {
        [fpsNames addObject:[NSString stringWithFormat:SwarmL(@"%d fps"), [fps intValue]]];
    }
    NSInteger (^fpsIndex)(void) = ^NSInteger {
        NSInteger fps = [SwarmCurrentSettings().framerate integerValue];
        NSUInteger i = [fpsValues indexOfObject:@(fps)];
        if (i == NSNotFound) {
            i = fps > 60 ? fpsValues.count - 1 : 1;
        }
        return (NSInteger)i;
    };
    SwarmRow* frameRate = [SwarmRow rowWithTitle:SwarmL(@"Frame rate") symbol:@"timer"];
    frameRate.value = ^NSString* { return fpsNames[fpsIndex()]; };
    frameRate.tapped = ^{
        [weakSelf pushChoice:SwarmL(@"Frame rate") options:fpsNames
                      footer:SwarmL(@"60 fps suits most games. 120 fps needs a ProMotion screen and a fast network.")
                    selected:fpsIndex
                    onSelect:^(NSInteger index) {
            SwarmSaveSettings(^(TemporarySettings* s) { s.framerate = fpsValues[index]; });
        }];
    };
    NSString* pictureFooter = SwarmL(@"The bitrate follows on its own. You can set it by hand in Advanced.");
    if (deviceScreen) {
        NSString* note = [NSString stringWithFormat:SwarmL(@"Streaming at this %1$@'s full screen, %2$@. If the PC's screen has another shape, you'll see black bars, because the PC streams its own screen."),
                          [SwarmSettings deviceKind], [SwarmSettings describeSize:[SwarmSettings deviceScreenSize]]];
        pictureFooter = [NSString stringWithFormat:@"%@ %@", note, pictureFooter];
    }
    [sections addObject:[SwarmSection header:SwarmL(@"Picture")
                                      footer:pictureFooter
                                        rows:@[quality, frameRate]]];

    // Controls
    SwarmRow* touch = [SwarmRow rowWithTitle:SwarmL(@"Touch controls") symbol:@"gamecontroller.fill"];
    touch.isOn = ^BOOL {
        TemporarySettings* s = SwarmCurrentSettings();
        return [s.onscreenControls integerValue] != OnScreenControlsLevelOff && !s.absoluteTouchMode;
    };
    touch.toggled = ^(BOOL on) {
        SwarmSaveSettings(^(TemporarySettings* s) {
            if (on) {
                if ([s.onscreenControls integerValue] == OnScreenControlsLevelOff) {
                    s.onscreenControls = @(OnScreenControlsLevelAuto);
                }
                s.absoluteTouchMode = NO;
            }
            else {
                s.onscreenControls = @(OnScreenControlsLevelOff);
            }
        });
    };
    SwarmRow* haptics = [SwarmRow rowWithTitle:SwarmL(@"Haptics") symbol:@"iphone.radiowaves.left.and.right"];
    haptics.isOn = ^BOOL { return [SwarmSettings haptics]; };
    haptics.toggled = ^(BOOL on) {
        [SwarmSettings setHaptics:on];
        if (on) {
            [SwarmUI tapFeedback];
        }
    };
    [sections addObject:[SwarmSection header:SwarmL(@"Controls")
                                      footer:SwarmL(@"Touch controls step aside when a controller is connected. With Haptics, the iPhone vibrates with the game while you play on touch controls.")
                                        rows:@[touch, haptics]]];

    // Advanced
    SwarmRow* advanced = [SwarmRow rowWithTitle:SwarmL(@"Advanced") symbol:@"wrench.and.screwdriver"];
    advanced.tapped = ^{
        [weakSelf.navigationController pushViewController:[[SwarmAdvancedSettingsViewController alloc] init] animated:YES];
    };
    [sections addObject:[SwarmSection header:nil footer:nil rows:@[advanced]]];

    // About
    SwarmRow* version = [SwarmRow rowWithTitle:SwarmL(@"Version") symbol:@"info.circle"];
    version.value = ^NSString* {
        return [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"";
    };
    SwarmRow* source = [SwarmRow rowWithTitle:SwarmL(@"Source code") symbol:@"chevron.left.forwardslash.chevron.right"];
    source.tapped = ^{
        [[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"https://github.com/swarmplayhq/swarmplay-link-ios"] options:@{} completionHandler:nil];
    };
    [sections addObject:[SwarmSection header:SwarmL(@"About")
                                      footer:SwarmL(@"SwarmPlay Link is based on Moonlight, by the Moonlight Stream project, and is free software under the GNU GPL v3.")
                                        rows:@[version, source]]];
    return sections;
}

@end

@implementation SwarmSettingsViewController

+ (UINavigationController*)navigationControllerWithSettings {
    SwarmMainSettingsTable* settings = [[SwarmMainSettingsTable alloc] init];
    UINavigationController* nav = [[UINavigationController alloc] initWithRootViewController:settings];
    nav.modalPresentationStyle = UIModalPresentationFormSheet;
    nav.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    UINavigationBarAppearance* appearance = [[UINavigationBarAppearance alloc] init];
    [appearance configureWithOpaqueBackground];
    appearance.backgroundColor = [SwarmUI ink];
    appearance.shadowColor = [UIColor clearColor];
    appearance.titleTextAttributes = @{NSForegroundColorAttributeName: [UIColor whiteColor],
                                       NSFontAttributeName: [SwarmUI fontOfSize:17 weight:UIFontWeightBold]};
    nav.navigationBar.standardAppearance = appearance;
    nav.navigationBar.scrollEdgeAppearance = appearance;
    nav.navigationBar.compactAppearance = appearance;
    nav.navigationBar.compactScrollEdgeAppearance = appearance;
    nav.navigationBar.tintColor = [SwarmUI accent];
    return nav;
}

+ (UINavigationController*)navigationControllerWithQuality {
    UINavigationController* nav = [self navigationControllerWithSettings];
    SwarmMainSettingsTable* settings = (SwarmMainSettingsTable*)nav.viewControllers.firstObject;
    [nav pushViewController:[settings qualityChoice] animated:NO];
    return nav;
}

+ (UINavigationController*)navigationControllerWithAdvanced {
    UINavigationController* nav = [self navigationControllerWithSettings];
    [nav pushViewController:[[SwarmAdvancedSettingsViewController alloc] init] animated:NO];
    return nav;
}

@end
