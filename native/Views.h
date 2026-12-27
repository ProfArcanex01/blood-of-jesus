// Keep stable accessibility elements between samples. Only change their values.
@interface Canvas : NSView
@end
@implementation Canvas
- (BOOL)isFlipped {
    return YES;
}
- (BOOL)mouseDownCanMoveWindow {
    return YES;
}
@end
static NSColor *accent(void) {
    return [NSColor
          colorWithName:@"Blood"
        dynamicProvider:^NSColor *(NSAppearance *a) {
            BOOL dark =
                [[a bestMatchFromAppearancesWithNames:@[ NSAppearanceNameDarkAqua, NSAppearanceNameAqua ]]
                    isEqual:NSAppearanceNameDarkAqua];
            return dark ? [NSColor colorWithRed:1 green:.40 blue:.45 alpha:1]
                        : [NSColor colorWithRed:.71 green:.04 blue:.16 alpha:1];
        }];
}
static NSColor *ink(U l) {
    if (l == 0)
        return NSColor.systemGreenColor;
    if (l == 1 || l == 2)
        return NSColor.systemOrangeColor;
    if (l > 5)
        return NSColor.secondaryLabelColor;
    return accent();
}
static NSTextField *textAt(NSView *v, NSString *s, int x, int y, int w, int h, int pt, CGFloat weight) {
    NSTextField *t = [NSTextField wrappingLabelWithString:s];
    t.frame = NSMakeRect(x, y, w, h);
    t.font = [NSFont systemFontOfSize:pt weight:weight];
    t.lineBreakMode = NSLineBreakByWordWrapping;
    [v addSubview:t];
    return t;
}
static NSButton *button(NSView *v, NSString *name, NSString *icon, id target, SEL action, int x, int y,
                        int w) {
    NSButton *b = [NSButton buttonWithTitle:name target:target action:action];
    if (icon) {
        b.image = [NSImage imageWithSystemSymbolName:icon accessibilityDescription:nil];
        b.imagePosition = NSImageOnly;
        b.bordered = NO;
        b.toolTip = name;
    }
    b.accessibilityLabel = name;
    b.frame = NSMakeRect(x, y, w, 28);
    [v addSubview:b];
    return b;
}
static void update(NSTextField *t, NSString *s) {
    if (![s isEqual:t.stringValue])
        t.stringValue = s;
}
@interface Meter : NSView
@property NSView *fill;
@end
@implementation Meter
- (instancetype)initWithFrame:(NSRect)r {
    if ((self = [super initWithFrame:r])) {
        self.wantsLayer = YES;
        self.layer.cornerRadius = 3;
        _fill = [[NSView alloc] initWithFrame:NSZeroRect];
        _fill.wantsLayer = YES;
        _fill.layer.cornerRadius = 3;
        [self addSubview:_fill];
    }
    return self;
}
- (void)setRatio:(double)ratio level:(U)level {
    [self.effectiveAppearance performAsCurrentDrawingAppearance:^{
        self.layer.backgroundColor = NSColor.quaternaryLabelColor.CGColor;
        self.fill.layer.backgroundColor = ink(level).CGColor;
    }];
    NSRect r = self.bounds;
    r.size.width *= fmax(0, fmin(1, ratio));
    if (NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion || !self.fill.frame.size.width)
        self.fill.frame = r;
    else if (!NSEqualRects(r, self.fill.frame))
        [NSAnimationContext
            runAnimationGroup:^(NSAnimationContext *ctx) {
                ctx.duration = .22;
                self.fill.animator.frame = r;
            }
            completionHandler:nil];
}
@end
@interface Resource : NSObject
@property NSTextField *level, *value, *fact, *tip;
@property NSButton *expand;
@property Meter *bar;
@end
@implementation Resource
- (instancetype)initAt:(int)y kind:(int)k view:(NSView *)v owner:(id)owner {
    if ((self = [super init])) {
        NSBox *divider = [NSBox new];
        divider.boxType = NSBoxSeparator;
        divider.frame = NSMakeRect(20, y, 400, 1);
        [v addSubview:divider];
        NSImageView *icon = [NSImageView imageViewWithImage:[NSImage imageWithSystemSymbolName:symbols[k]
                                                                      accessibilityDescription:nil]];
        icon.frame = NSMakeRect(20, y + 12, 19, 19);
        icon.contentTintColor = accent();
        [v addSubview:icon];
        textAt(v, names[k], 45, y + 11, 78, 21, 15, NSFontWeightSemibold);
        _level = textAt(v, @"", 124, y + 13, 266, 20, 13, NSFontWeightMedium);
        _level.alignment = NSTextAlignmentRight;
        _expand =
            button(v, k == 2 ? @"Refresh storage" : F(@"Show %@ details", names[k]),
                   k == 2 ? @"arrow.clockwise" : @"chevron.down", owner, @selector(details:), 394, y + 7, 30);
        _expand.tag = k;
        _value = textAt(v, @"", 20, y + 35, 400, 22, 15, NSFontWeightMedium);
        _bar = [[Meter alloc] initWithFrame:NSMakeRect(20, y + 61, 400, 6)];
        [v addSubview:_bar];
        _fact = textAt(v, @"", 20, y + 74, 404, 19, 12, NSFontWeightRegular);
        _fact.textColor = NSColor.secondaryLabelColor;
        _tip = textAt(v, @"", 20, y + 94, 400, 34, 12, NSFontWeightRegular);
    }
    return self;
}
@end
