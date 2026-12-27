// Native controls edit a validated Blood configuration. Checkbox changes apply
// immediately. Numeric changes only commit after the entire set passes validation.
- (void)settings:(id)sender {
    [self openTab:0];
}
- (void)preview:(id)sender {
    [self openTab:2];
}
- (void)openTab:(int)index {
    if (!options) {
        options = [[NSPanel alloc] initWithContentRect:NSMakeRect(0, 0, 564, 536)
                                             styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable
                                               backing:NSBackingStoreBuffered
                                                 defer:NO];
        options.title = @"Blood of Jesus Settings";
        options.releasedWhenClosed = NO;
        options.hidesOnDeactivate = NO;
        options.level = NSFloatingWindowLevel;
        [options center];
        tabs =
            [NSSegmentedControl segmentedControlWithLabels:@[ @"Notifications", @"Thresholds", @"Test alert" ]
                                              trackingMode:NSSegmentSwitchTrackingSelectOne
                                                    target:self
                                                    action:@selector(change:)];
        tabs.frame = NSMakeRect(64, 491, 436, 32);
        [options.contentView addSubview:tabs];
    }
    tabs.selectedSegment = index;
    [self change:nil];
    [NSApp activate];
    [options makeKeyAndOrderFront:nil];
}
- (void)change:(id)sender {
    [page removeFromSuperview];
    page = [[Canvas alloc] initWithFrame:NSMakeRect(0, 0, 564, 484)];
    [options.contentView addSubview:page];
    notice = textAt(page, @"", 22, 404, 520, 40, 13, NSFontWeightMedium);
    notice.textColor = accent();
    button(page, @"Done", nil, self, @selector(done:), 451, 444, 94).keyEquivalent = @"\r";
    if (tabs.selectedSegment == 0)
        [self notificationsPage];
    else if (tabs.selectedSegment == 1)
        [self rulesPage];
    else
        [self testPage];
}
- (void)done:(id)b {
    if (tabs.selectedSegment == 1 && ![self save:nil])
        return;
    [options close];
}
- (void)permissionText {
    notice.stringValue =
        denied ? @"Access denied. On-screen warnings stay active. Open Notification Settings to allow alerts."
        : authorized ? @"macOS allows banners. Snooze and quiet hours also mute speech."
                     : @"Banners are unavailable. On-screen warnings stay active.";
}
- (void)notificationsPage {
    textAt(page,
           @"Get a warning when resources run low and one update when they recover. Alerts never include "
           @"process names.",
           22, 8, 515, 42, 14, NSFontWeightRegular);
    NSArray *titles = @[
        @"CPU", @"Memory", @"Storage", @"Use humor", @"Enable macOS notifications",
        @"Speak alerts locally when sound is allowed", @"Quiet hours"
    ];
    int x[] = {22, 164, 310, 22, 22, 22, 22}, y[] = {90, 90, 90, 124, 54, 158, 199};
    for (int i = 0; i < 7; i++) {
        NSButton *b = [NSButton checkboxWithTitle:titles[i] target:self action:@selector(check:)];
        b.tag = i;
        b.frame = NSMakeRect(x[i], y[i], i < 3 ? 132 : 404, 24);
        b.state = [prefs boolForKey:keys[i]];
        [page addSubview:b];
    }
    fromMenu = [self hourAt:157 key:@"From"];
    untilMenu = [self hourAt:290 key:@"Until"];
    textAt(page, @"to", 259, 202, 28, 20, 13, 0);
    button(page,
           [prefs doubleForKey:@"Snooze"] > NSDate.date.timeIntervalSince1970
               ? @"End snooze"
               : F(@"Snooze for %llu min", c[18]),
           nil, self, @selector(snooze:), 16, 241, 217);
    button(page, @"Notification Settings…", nil, self, @selector(systemSettings:), 239, 241, 231);
    NSButton *login = [NSButton checkboxWithTitle:@"Open at login" target:self action:@selector(login:)];
    login.state = SMAppService.mainAppService.status == SMAppServiceStatusEnabled;
    login.frame = NSMakeRect(22, 286, 300, 25);
    [page addSubview:login];
    char chip[128] = {0};
    size_t size = sizeof chip;
    sysctlbyname("machdep.cpu.brand_string", chip, &size, NULL, 0);
    textAt(page,
           F(@"%s  ·  %.0f GiB RAM  ·  %@\nMonitoring continues while the panel is closed.", chip,
             snap.total / GiB, NSProcessInfo.processInfo.operatingSystemVersionString),
           22, 329, 520, 64, 13, 0);
    [self permissionText];
    button(page, @"Restore defaults", nil, self, @selector(restore:), 16, 444, 155);
}
- (NSPopUpButton *)hourAt:(int)x key:(NSString *)key {
    NSPopUpButton *p = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(x, 196, 95, 30)];
    for (int i = 0; i < 24; i++)
        [p addItemWithTitle:F(@"%02d:00", i)];
    [p selectItemAtIndex:[prefs integerForKey:key]];
    p.accessibilityLabel = key;
    p.target = self;
    p.action = @selector(hours:);
    [page addSubview:p];
    return p;
}
- (void)hours:(NSPopUpButton *)p {
    NSString *key = p == fromMenu ? @"From" : @"Until";
    if (fromMenu.indexOfSelectedItem == untilMenu.indexOfSelectedItem) {
        [p selectItemAtIndex:[prefs integerForKey:key]];
        notice.stringValue = @"Choose different start and end hours.";
        return;
    }
    [prefs setInteger:p.indexOfSelectedItem forKey:key];
    [self permissionText];
    [self silence];
}
- (void)silence {
    if (![self canSend] || ![prefs boolForKey:@"Speech"])
        [voice stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
    if (panel.visible)
        [self render:NO];
}
- (void)check:(NSButton *)b {
    [prefs setBool:b.state forKey:keys[b.tag]];
    if (b.tag == 4 && b.state) {
        UNUserNotificationCenter *channel = center;
        [channel requestAuthorizationWithOptions:UNAuthorizationOptionAlert | UNAuthorizationOptionSound
                               completionHandler:^(BOOL granted, NSError *error) {
                                   dispatch_async(dispatch_get_main_queue(), ^{
                                       [self permission];
                                   });
                               }];
    }
    [self silence];
}
- (void)login:(NSButton *)b {
    NSError *error = nil;
    SMAppService *service = SMAppService.mainAppService;
    if (b.state)
        [service registerAndReturnError:&error];
    else
        [service unregisterAndReturnError:&error];
    b.state = service.status == SMAppServiceStatusEnabled;
    notice.stringValue = error.localizedDescription
                             ?: service.status == SMAppServiceStatusRequiresApproval
                                ? @"Approve Blood of Jesus in System Settings → Login Items."
                                : @"Login preference updated.";
}
- (void)snooze:(NSButton *)b {
    double now = NSDate.date.timeIntervalSince1970;
    BOOL active = [prefs doubleForKey:@"Snooze"] > now;
    [prefs setDouble:active ? 0 : now + c[18] * 60 forKey:@"Snooze"];
    [self silence];
    [self change:nil];
}
- (void)rulesPage {
    NSArray *titles = @[
        @"CPU temptation (%)", @"CPU warning (%)", @"CPU critical (%)", @"CPU severe (%)",
        @"Recover below (%)", @"CPU hold (s)", @"CPU recovery (s)", @"Memory warning (s)",
        @"Memory severe (s)", @"Memory recovery (s)", @"Free space temptation (%)", @"Free space warning (%)",
        @"Free space critical (%)", @"Free space severe (%)", @"Recover above (%)",
        @"CPU and RAM interval (s)", @"Storage interval (s)", @"Reminder (min)", @"Snooze (min)"
    ];
    fields = [NSMutableArray array];
    for (int i = 0; i < 19; i++) {
        int x = 22 + 272 * (i / 10), y = 9 + 35 * (i % 10);
        textAt(page, titles[i], x, y + 3, 188, 24, 13, 0);
        NSTextField *field = [NSTextField textFieldWithString:F(@"%llu", c[i])];
        field.frame = NSMakeRect(x + 187, y, 61, 24);
        field.accessibilityLabel = titles[i];
        field.tag = i;
        [page addSubview:field];
        [fields addObject:field];
    }
    textAt(page,
           @"Use positive whole numbers. CPU thresholds rise and free space thresholds fall. Critical memory "
           @"pressure always triggers immediately.",
           22, 366, 520, 38, 12, 0);
    button(page, @"Restore defaults", nil, self, @selector(restore:), 16, 444, 155);
    button(page, @"Apply", nil, self, @selector(apply:), 327, 444, 115);
}
- (void)apply:(id)sender {
    [self save:sender];
}
- (BOOL)save:(id)sender {
    U candidate[19] = {0};
    NSMutableArray *values = [NSMutableArray array];
    for (NSTextField *f in fields) {
        NSString *s = f.stringValue;
        if (s.length > 5 ||
            [s rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"0123456789"]
                                           .invertedSet]
                    .location != NSNotFound) {
            notice.stringValue = @"Enter up to five digits per setting.";
            return NO;
        }
        candidate[f.tag] = s.integerValue;
        [values addObject:@(s.integerValue)];
    }
    boj_margins(SLICE(c), SLICE(candidate));
    for (int i = 0; i < 19; i++)
        values[i] = @(candidate[i]);
    if (!boj_valid(SLICE(candidate))) {
        notice.stringValue = @"Check threshold order and recovery margins. Max intervals are 60 s for CPU, "
                             @"3600 s for storage and 1440 min for reminders or snooze.";
        return NO;
    }
    if (memcmp(c, candidate, sizeof c)) {
        for (int i = 0; i < 19; i++)
            fields[i].stringValue = [values[i] stringValue];
        memcpy(c, candidate, sizeof c);
        [prefs setObject:values forKey:@"Rules"];
        [self wake:nil];
    }
    notice.stringValue = @"Saved on this Mac.";
    return YES;
}
- (void)restore:(id)sender {
    boj_defaults(SLICE(c));
    [prefs removeObjectForKey:@"Rules"];
    if (tabs.selectedSegment == 0) {
        for (int i = 0; i < 7; i++)
            [prefs removeObjectForKey:keys[i]];
        for (NSString *key in @[ @"Snooze", @"From", @"Until" ])
            [prefs removeObjectForKey:key];
    }
    [self silence];
    [self wake:nil];
    [self change:nil];
    notice.stringValue = @"Defaults restored. Login and macOS permissions are unchanged.";
}
- (void)testPage {
    textAt(page, @"Preview a simulated reading", 22, 22, 512, 30, 20, NSFontWeightSemibold);
    textAt(page,
           @"These examples use the default thresholds. They don’t change live readings, incidents or "
           @"cooldowns.",
           22, 63, 517, 52, 14, 0);
    kindMenu = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(20, 123, 176, 30)];
    levelMenu = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(205, 123, 316, 30)];
    for (int i = 0; i < 3; i++)
        [kindMenu addItemWithTitle:names[i]];
    for (int i = 0; i < 6; i++)
        [levelMenu addItemWithTitle:label(i)];
    [levelMenu selectItemAtIndex:4];
    [kindMenu selectItemAtIndex:2];
    kindMenu.accessibilityLabel = @"Resource";
    levelMenu.accessibilityLabel = @"Severity";
    for (NSPopUpButton *p in @[ kindMenu, levelMenu ]) {
        [page addSubview:p];
        p.target = self;
        p.action = @selector(demo:);
    }
    about = textAt(page, @"", 22, 183, 510, 142, 16, NSFontWeightMedium);
    button(page, @"Send test notification", nil, self, @selector(demo:), 17, 330, 230);
    [self demo:nil];
}
- (void)demo:(id)sender {
    int k = (int)kindMenu.indexOfSelectedItem;
    U l = levelMenu.indexOfSelectedItem;
    uint8_t buf[120] = {0};
    boj_example(k, l, SLICE(buf));
    BOOL send = [sender isKindOfClass:NSButton.class] && sender != kindMenu && sender != levelMenu;
    if (send)
        testsDemo[k][l]++;
    NSString *body = F(@"%@ · %@\n%s. %@", names[k], label(l), buf,
                       line(k, l, testsDemo[k][l], [prefs boolForKey:@"Humor"]));
    about.stringValue = F(@"Test · %@ ", body);
    notice.stringValue =
        [self canSend] ? @"" : @"Preview only. Check notification access, quiet hours and snooze.";
    if (send && [self canSend]) {
        [self notify:body test:YES];
        notice.stringValue = @"Test submitted to macOS.";
    }
}
