#import <AppKit/AppKit.h>
#import <UserNotifications/UserNotifications.h>
#import <ServiceManagement/ServiceManagement.h>
#import <mach/mach.h>
#import <mach/mach_time.h>
#import <sys/sysctl.h>
#import <sys/mount.h>
#import <libproc.h>
#import "core.h"
#import "Drop.h"
typedef uint64_t U;
#define SLICE(a) a, (sizeof(a) / sizeof(*a))
static NSString *label(U level) {
    uint8_t buf[100] = {0};
    boj_label(level, SLICE(buf));
    return @((char *)buf);
}
#import <time.h>
#import <AVFoundation/AVFoundation.h>
#define F(...) [NSString stringWithFormat:__VA_ARGS__]
#define prefs NSUserDefaults.standardUserDefaults
static const double GiB = 1073741824.;
static NSString *names[] = {@"CPU", @"Memory", @"Storage"};
static NSString *symbols[] = {@"cpu", @"memorychip", @"internaldrive"};
static NSString *keys[] = {@"CPU", @"Memory", @"Storage", @"Humor", @"Alerts", @"Speech", @"Quiet"};
static NSString *line(int k, U level, U turn, BOOL humor) {
    uint8_t buf[512] = {0};
    boj_message(k, level, turn, humor, SLICE(buf));
    return @((char *)buf);
}
static U nowMs(void) { return clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1000000 + 1; }
static BOOL kernel(const char *name, void *p, size_t size) {
    size_t n = size;
    return !sysctlbyname(name, p, &n, NULL, 0) && size == n;
}
#import "Sensors.h"
#import "Views.h"
@interface Monitor : NSObject <NSApplicationDelegate, UNUserNotificationCenterDelegate, NSWindowDelegate> {
    NSStatusItem *item;
    NSPanel *panel, *options;
    Canvas *root, *page;
    Resource *rows[3];
    NSTextField *summary, *stamp, *detail, *notice, *about;
    NSButton *pin, *above, *enable;
    NSSegmentedControl *tabs;
    NSMutableArray<NSTextField *> *fields;
    NSPopUpButton *kindMenu, *levelMenu, *fromMenu, *untilMenu;
    UNUserNotificationCenter *center;
    AVSpeechSynthesizer *voice;
    BOOL authorized, sound, denied, sleeping, placing, permissionKnown;
    Snapshot snap;
    Leaders *leaders;
    U c[19], state[3][7], lastCPU, lastDisk, tone[3][6], turns[3][6], shown[3], alertsSent[3][6],
        testsDemo[3][6];
    NSTimer *timer;
    dispatch_source_t pressureEvents;
    int expanded;
    NSDate *refreshed, *diskDate;
}
@end
@implementation Monitor
- (void)applicationDidFinishLaunching:(NSNotification *)n {
    [prefs registerDefaults:@{
        @"CPU" : @YES,
        @"Memory" : @YES,
        @"Storage" : @YES,
        @"Humor" : @YES,
        @"From" : @22,
        @"Until" : @7
    }];
    boj_defaults(SLICE(c));
    NSArray *stored = [prefs arrayForKey:@"Rules"];
    if (stored.count == 19) {
        for (int i = 0; i < 19; i++)
            c[i] = [stored[i] unsignedLongLongValue];
        if (!boj_valid(SLICE(c)))
            boj_defaults(SLICE(c));
    }
    expanded = -1;
    for (int k = 0; k < 3; k++) {
        boj_reset(SLICE(state[k]));
        shown[k] = 99;
    }
    center = UNUserNotificationCenter.currentNotificationCenter;
    center.delegate = self;
    item = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    item.button.image = drop(19, NO);
    item.button.target = self;
    item.button.action = @selector(toggle:);
    item.button.accessibilityLabel = @"Blood of Jesus";
    [self makePanel];
    [self permission];
    [self sample:NO];
    [self show];
    NSNotificationCenter *ws = NSWorkspace.sharedWorkspace.notificationCenter;
    [ws addObserver:self selector:@selector(sleep:) name:NSWorkspaceWillSleepNotification object:nil];
    [ws addObserver:self selector:@selector(wake:) name:NSWorkspaceDidWakeNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self
                                           selector:@selector(display:)
                                               name:NSApplicationDidChangeScreenParametersNotification
                                             object:nil];
    // Events wake the sampler early. Read the current system-wide level rather
    // than treating a possibly coalesced event mask as a current reading.
    pressureEvents = dispatch_source_create(DISPATCH_SOURCE_TYPE_MEMORYPRESSURE, 0,
                                            DISPATCH_MEMORYPRESSURE_NORMAL | DISPATCH_MEMORYPRESSURE_WARN |
                                                DISPATCH_MEMORYPRESSURE_CRITICAL,
                                            dispatch_get_main_queue());
    __weak Monitor *weak = self;
    dispatch_source_set_event_handler(pressureEvents, ^{
        [weak sample:YES];
    });
    dispatch_resume(pressureEvents);
    [self schedule];
}
- (void)applicationWillTerminate:(NSNotification *)n {
    [timer invalidate];
    if (pressureEvents)
        dispatch_source_cancel(pressureEvents);
    [voice stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
}
- (void)applicationDidBecomeActive:(NSNotification *)n {
    if (center)
        [self permission];
}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)b {
    [self show];
    return YES;
}
- (void)schedule {
    [timer invalidate];
    U ms = nowMs();
    U delay = boj_next(ms, lastCPU, lastDisk, SLICE(c));
    timer = [NSTimer scheduledTimerWithTimeInterval:delay / 1000.
                                             target:self
                                           selector:@selector(fire:)
                                           userInfo:nil
                                            repeats:NO];
}
- (void)fire:(id)sender {
    if (!sleeping) {
        [self sample:NO];
        [self schedule];
    }
}
- (void)sleep:(id)n {
    sleeping = YES;
    [timer invalidate];
    lastCPU = lastDisk = 0;
    snap.count = 0;
    snap.hasSwap = NO;
    leaders = nil;
    for (int k = 0; k < 3; k++)
        boj_reset(SLICE(state[k]));
    [voice stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
}
- (void)wake:(id)n {
    [self sleep:nil];
    sleeping = NO;
    [self permission];
    [self fire:nil];
}
- (BOOL)canSend {
    BOOL quiet = [prefs boolForKey:@"Quiet"];
    return boj_allowed([prefs boolForKey:@"Alerts"], authorized,
                       [prefs doubleForKey:@"Snooze"] > NSDate.date.timeIntervalSince1970,
                       [NSCalendar.currentCalendar component:NSCalendarUnitHour fromDate:NSDate.date],
                       quiet ? [prefs integerForKey:@"From"] : 0, quiet ? [prefs integerForKey:@"Until"] : 0);
}
- (void)sample:(BOOL)event {
    if (sleeping)
        return;
    U ms = nowMs();
    BOOL cpu = boj_due(ms, lastCPU, c[15] * 1000), disk = boj_due(ms, lastDisk, c[16] * 1000);
    BOOL fresh[] = {cpu, cpu || event, disk};
    if (cpu) {
        readCPU(&snap);
        lastCPU = ms;
        refreshed = NSDate.date;
    }
    if (cpu || event)
        readMemory(&snap);
    if (disk) {
        readDisk(&snap);
        lastDisk = ms;
        diskDate = NSDate.date;
    }
    BOOL send = [self canSend];
    NSMutableArray *batch = [NSMutableArray array];
    if (!send && voice.speaking)
        [voice stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
    for (int k = 0; k < 3; k++) {
        if (!fresh[k])
            continue;
        U result =
            boj_tick(k, snap.value[k], ms, send && [prefs boolForKey:keys[k]], SLICE(c), SLICE(state[k]));
        if (blood_last_trap_code()) {
            boj_reset(SLICE(state[k]));
            continue;
        }
        if (k == 0 && snap.warming)
            state[k][6] = 6;
        U level = state[k][6];
        if (level != shown[k]) {
            if (level < 6)
                tone[k][level] = turns[k][level]++;
            shown[k] = level;
        }
        if (result) {
            U turn = alertsSent[k][result]++;
            [batch addObject:F(@"%@ · %@\n%@. %@", names[k], label(result), [self reading:k],
                               line(k, result, turn, [prefs boolForKey:@"Humor"]))];
        }
    }
    if (batch.count)
        [self notify:[batch componentsJoinedByString:@"\n"] test:NO];
    if (panel.visible)
        [self render:cpu];
    item.button.toolTip =
        F(@"Blood of Jesus · %@", label(boj_overall(state[0][6], state[1][6], state[2][6])));
    if (disk && [prefs boolForKey:@"Alerts"])
        [self permission];
}
- (NSString *)reading:(int)k {
    uint8_t buf[240] = {0};
    boj_reading(k, snap.value[k], k == 1 ? snap.used : snap.freeBytes,
                k == 1 ? (snap.hasRAM ? snap.total : 0) : snap.capacity, snap.warming, SLICE(buf));
    return *buf ? @((char *)buf) : @"Unavailable";
}
- (NSString *)context:(int)k {
    if (k == 0)
        return F(@"Across %lu cores   ·   100%% means all cores are busy",
                 (unsigned long)NSProcessInfo.processInfo.processorCount);
    if (k == 1) {
        uint8_t buf[240] = {0};
        boj_swap(snap.hasSwap ? snap.swap : UINT64_MAX, snap.hadSwap ? snap.previousSwap : UINT64_MAX,
                 SLICE(buf));
        return @((char *)buf);
    }
    return snap.value[2] > 10000 ? @"Startup data volume"
                                 : F(@"%.2f%% available   ·   APFS data volume   ·   %@",
                                     snap.value[2] / 100., [self time:diskDate]);
}
- (NSString *)time:(NSDate *)date {
    return [NSDateFormatter localizedStringFromDate:date
                                          dateStyle:NSDateFormatterNoStyle
                                          timeStyle:NSDateFormatterMediumStyle];
}
- (void)render:(BOOL)refresh {
    U overall = boj_overall(state[0][6], state[1][6], state[2][6]);
    update(summary, label(overall));
    summary.textColor = overall >= 2 && overall <= 4 ? accent() : NSColor.labelColor;
    for (int k = 0; k < 3; k++) {
        Resource *r = rows[k];
        U l = state[k][6];
        update(r.level, F(@"%@  %@", l == 0 ? @"✓" : l >= 6 ? @"◌" : l == 1 ? @"↗" : @"⚠︎", label(l)));
        r.level.textColor = l >= 2 && l <= 4 ? accent() : NSColor.labelColor;
        update(r.value, [self reading:k]);
        update(r.fact, [self context:k]);
        update(r.tip, line(k, l, l < 6 ? tone[k][l] : 0, [prefs boolForKey:@"Humor"]));
        double ratio = k == 0   ? snap.value[0] / 10000.
                       : k == 1 ? (snap.hasRAM ? (double)snap.used / snap.total : 0)
                                : 1 - snap.value[2] / 10000.;
        [r.bar setRatio:l > 5 && k != 1 ? 0 : ratio level:l];
    }
    if (expanded >= 0 && refresh) {
        if (!leaders)
            leaders = [Leaders new];
        NSString *list = [leaders list:expanded];
        NSMutableString *context = [NSMutableString string];
        if (expanded == 0) {
            [context appendString:@"100% per core. Multithreaded apps can exceed 100%.\n"];
            if (!snap.warming && snap.value[0] <= 10000)
                for (unsigned i = 0; i < snap.count; i++) {
                    [context appendFormat:@"%u·%@  %@", i + 1,
                                          snap.cores[i] <= 10000 ? F(@"%.0f%%", snap.cores[i] / 100.) : @"–",
                                          i % 8 == 7 ? @"\n" : @""];
                }
        } else
            [context appendString:@"RAM estimate = anonymous + wired + compressed − purgeable pages. Process "
                                  @"values use physical footprint.\n"];
        update(detail, F(@"%@\n%@", context, list));
    }
    update(stamp, F(@"Updated %@", [self time:refreshed]));
    NSString *title = denied                         ? @"Notification Settings"
                      : [prefs boolForKey:@"Alerts"] ? ([self canSend] ? @"Alerts on" : @"Alerts paused")
                                                     : @"Enable alerts";
    enable.title = title;
    enable.accessibilityLabel = title;
}
- (void)makePanel {
    panel = [[NSPanel alloc] initWithContentRect:NSMakeRect(0, 0, 440, 546)
                                       styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable
                                         backing:NSBackingStoreBuffered
                                           defer:NO];
    panel.hidesOnDeactivate = NO;
    panel.releasedWhenClosed = NO;
    panel.movableByWindowBackground = YES;
    panel.title = @"Blood of Jesus";
    panel.delegate = self;
    root = [[Canvas alloc] initWithFrame:NSMakeRect(0, 0, 440, 546)];
    panel.contentView = root;
    NSImageView *mark = [NSImageView imageViewWithImage:drop(38, NO)];
    mark.frame = NSMakeRect(16, 13, 38, 38);
    [root addSubview:mark];
    summary = textAt(root, @"", 60, 17, 284, 32, 21, NSFontWeightBold);
    pin = button(root, @"Pin to desktop", @"pin", self, @selector(mode:), 347, 16, 34);
    above = button(root, @"Keep above windows", @"square.2.layers.3d.top.filled", self, @selector(mode:), 389,
                   16, 34);
    [self mode:nil];
    for (int i = 0; i < 3; i++)
        rows[i] = [[Resource alloc] initAt:64 + i * 130 kind:i view:root owner:self];
    detail = textAt(root, @"", 20, 454, 403, 158, 12, NSFontWeightRegular);
    detail.hidden = YES;
    stamp = textAt(root, @"", 20, 465, 205, 20, 12, NSFontWeightRegular);
    stamp.textColor = NSColor.secondaryLabelColor;
    enable = button(root, @"Enable alerts", nil, self, @selector(enable:), 225, 458, 200);
    button(root, @"Settings", nil, self, @selector(settings:), 12, 502, 82).keyEquivalent = @",";
    button(root, @"Test alert", nil, self, @selector(preview:), 95, 502, 89);
    button(root, @"Activity Monitor", nil, self, @selector(activity:), 185, 502, 130);
    button(root, @"Hide", nil, self, @selector(hidePanel:), 316, 502, 58).keyEquivalent = @"w";
    button(root, @"Quit", nil, self, @selector(quit:), 375, 502, 54).keyEquivalent = @"q";
    [self display:nil];
}
- (void)mode:(NSButton *)sender {
    NSString *key = sender == pin ? @"Pinned" : @"Above";
    if (sender)
        [prefs setBool:![prefs boolForKey:key] forKey:key];
    BOOL pinned = [prefs boolForKey:@"Pinned"], floating = [prefs boolForKey:@"Above"];
    pin.image = [NSImage imageWithSystemSymbolName:pinned ? @"pin.fill" : @"pin"
                          accessibilityDescription:nil];
    above.image = [NSImage imageWithSystemSymbolName:floating ? @"square.stack.fill" : @"square.stack"
                            accessibilityDescription:nil];
    pin.contentTintColor = pinned ? accent() : NSColor.labelColor;
    above.contentTintColor = floating ? accent() : NSColor.labelColor;
    pin.accessibilityLabel = pin.toolTip = pinned ? @"Unpin from desktop" : @"Pin on all desktops";
    above.accessibilityLabel = above.toolTip = floating ? @"Use normal window level" : @"Keep above windows";
    panel.level = floating ? NSFloatingWindowLevel : NSNormalWindowLevel;
    panel.collectionBehavior =
        pinned ? NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorStationary
               : NSWindowCollectionBehaviorMoveToActiveSpace;
}
- (void)display:(id)n {
    NSString *saved = [prefs stringForKey:@"Position"];
    NSRect r = panel.frame;
    NSRect area = NSScreen.mainScreen.visibleFrame;
    r.origin = saved ? NSPointFromString(saved)
                     : NSMakePoint(NSMaxX(area) - r.size.width - 16, NSMaxY(area) - r.size.height - 16);
    for (NSScreen *s in NSScreen.screens)
        if (NSPointInRect(NSMakePoint(NSMidX(r), NSMidY(r)), s.visibleFrame)) {
            area = s.visibleFrame;
            break;
        }
    r.origin.x = MAX(NSMinX(area), MIN(r.origin.x, NSMaxX(area) - r.size.width));
    r.origin.y = MIN(NSMaxY(area) - r.size.height, MAX(NSMinY(area), r.origin.y));
    placing = YES;
    [panel setFrameOrigin:r.origin];
    placing = NO;
}
- (void)windowDidMove:(NSNotification *)n {
    if (n.object == panel && !placing && panel.visible)
        [prefs setObject:NSStringFromPoint(panel.frame.origin) forKey:@"Position"];
}
- (void)windowWillClose:(NSNotification *)n {
    if (n.object == panel) {
        leaders = nil;
        detail.stringValue = @"";
    }
}
- (void)show {
    [self display:nil];
    [self render:YES];
    [NSApp activate];
    [panel makeKeyAndOrderFront:nil];
}
// The explicit Hide command also works when macOS covers the traffic lights
// during screen sharing. Use the same target and action as the status button.
- (void)hidePanel:(id)sender {
    if (panel.visible)
        [NSApp sendAction:item.button.action to:item.button.target from:item.button];
}
- (void)toggle:(id)sender {
    if (panel.visible)
        [panel close];
    else
        [self show];
}
- (void)quit:(id)sender {
    [NSApp terminate:nil];
}
- (void)activity:(id)sender {
    NSURL *url =
        [NSWorkspace.sharedWorkspace URLForApplicationWithBundleIdentifier:@"com.apple.ActivityMonitor"];
    if (url)
        [NSWorkspace.sharedWorkspace openURL:url];
}
- (void)details:(NSButton *)b {
    if (b.tag == 2) {
        lastDisk = 0;
        [self fire:nil];
        return;
    }
    int old = expanded;
    expanded = old == b.tag ? -1 : (int)b.tag;
    leaders = nil;
    detail.stringValue = @"";
    int diff = ((expanded >= 0) - (old >= 0)) * 159;
    detail.hidden = expanded < 0;
    for (int k = 0; k < 2; k++) {
        rows[k].expand.image =
            [NSImage imageWithSystemSymbolName:k == expanded ? @"chevron.up" : @"chevron.down"
                      accessibilityDescription:nil];
        rows[k].expand.accessibilityLabel = rows[k].expand.toolTip =
            F(@"%@ %@ details", k == expanded ? @"Hide" : @"Show", names[k]);
    }
    for (NSView *v in root.subviews)
        if (v.frame.origin.y >= 458)
            [v setFrameOrigin:NSMakePoint(v.frame.origin.x, v.frame.origin.y + diff)];
    NSRect r = panel.frame;
    r.origin.y -= diff;
    r.size.height += diff;
    placing = YES;
    [panel setFrame:r display:YES];
    placing = NO;
    [self display:nil];
    [self render:YES];
}
- (void)permission {
    UNUserNotificationCenter *channel = center;
    [channel getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *s) {
        dispatch_async(dispatch_get_main_queue(), ^{
            BOOL first = !self->permissionKnown;
            self->permissionKnown = YES;
            self->denied = s.authorizationStatus == UNAuthorizationStatusDenied;
            self->authorized = s.authorizationStatus == UNAuthorizationStatusAuthorized &&
                               s.alertSetting == UNNotificationSettingEnabled;
            self->sound = s.soundSetting == UNNotificationSettingEnabled;
            if (first && [self canSend] && !self->sleeping) {
                self->lastDisk = 0;
                [self fire:nil];
            }
            if (self->panel.visible)
                [self render:NO];
            if (self->options.visible && self->tabs.selectedSegment == 0)
                [self permissionText];
        });
    }];
}
- (void)enable:(id)sender {
    if (denied) {
        [self systemSettings:nil];
        return;
    }
    if ([prefs boolForKey:@"Alerts"]) {
        [self settings:nil];
        return;
    }
    [self settings:nil];
}
- (void)systemSettings:(id)sender {
    [NSWorkspace.sharedWorkspace
        openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.Notifications-Settings.extension?"
                                     @"id=local.arcane.BloodOfJesus"]];
}
- (void)userNotificationCenter:(UNUserNotificationCenter *)c
       willPresentNotification:(UNNotification *)n
         withCompletionHandler:(void (^)(UNNotificationPresentationOptions))done {
    done([self canSend] ? UNNotificationPresentationOptionBanner | UNNotificationPresentationOptionList
                        : UNNotificationPresentationOptionNone);
}
- (void)notify:(NSString *)body test:(BOOL)test {
    if (![self canSend])
        return;
    UNMutableNotificationContent *content = [UNMutableNotificationContent new];
    content.title = test ? @"Test · Blood of Jesus" : @"Blood of Jesus";
    content.body = body;
    UNUserNotificationCenter *channel = center;
    NSString *identifier = NSUUID.UUID.UUIDString;
    [channel addNotificationRequest:[UNNotificationRequest requestWithIdentifier:identifier
                                                                         content:content
                                                                         trigger:nil]
              withCompletionHandler:^(NSError *err) {
                  if (err)
                      dispatch_async(dispatch_get_main_queue(), ^{
                          [self permission];
                          if (test && self->tabs.selectedSegment == 2)
                              self->notice.stringValue =
                                  @"macOS could not post the test. Check Notification Settings.";
                      });
                  else if (test)
                      dispatch_after(
                          dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
                              [UNUserNotificationCenter.currentNotificationCenter
                                  getDeliveredNotificationsWithCompletionHandler:^(
                                      NSArray<UNNotification *> *items) {
                                      for (UNNotification *n in items)
                                          if ([n.request.identifier isEqual:identifier]) {
                                              dispatch_async(dispatch_get_main_queue(), ^{
                                                  if (self->tabs.selectedSegment == 2)
                                                      self->notice.stringValue =
                                                          @"Test delivered to Notification Center.";
                                              });
                                          }
                                  }];
                          });
              }];
    if (boj_speak(YES, [prefs boolForKey:@"Speech"], sound)) {
        if (!voice)
            voice = [AVSpeechSynthesizer new];
        [voice stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
        [voice
            speakUtterance:[AVSpeechUtterance speechUtteranceWithString:test ? F(@"Test. %@", body) : body]];
    }
}
#import "Settings.h"
@end
int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        __attribute__((objc_precise_lifetime)) Monitor *monitor = [Monitor new];
        NSApp.delegate = monitor;
        [NSApp run];
    }
}
