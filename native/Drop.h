// One vector mark for the system status item and all Finder icon sizes.
static NSImage *drop(CGFloat size, BOOL app) {
    return [NSImage
         imageWithSize:NSMakeSize(size, size)
               flipped:NO
        drawingHandler:^BOOL(NSRect bounds) {
            NSAffineTransform *t = [NSAffineTransform transform];
            [t scaleBy:size / 100];
            [t concat];
            if (app) {
                [[NSColor colorWithRed:.16 green:.035 blue:.08 alpha:1] setFill];
                [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(5, 5, 90, 90) xRadius:21
                                                 yRadius:21] fill];
                NSAffineTransform *s = [NSAffineTransform transform];
                [s translateXBy:14 yBy:14];
                [s scaleBy:.72];
                [s concat];
            }
            NSBezierPath *p = [NSBezierPath bezierPath];
            [p moveToPoint:NSMakePoint(50, 98)];
            [p curveToPoint:NSMakePoint(87, 39)
                controlPoint1:NSMakePoint(61, 80)
                controlPoint2:NSMakePoint(87, 57)];
            [p curveToPoint:NSMakePoint(13, 39)
                controlPoint1:NSMakePoint(87, -10)
                controlPoint2:NSMakePoint(13, -10)];
            [p curveToPoint:NSMakePoint(50, 98)
                controlPoint1:NSMakePoint(13, 57)
                controlPoint2:NSMakePoint(39, 80)];
            [[[NSGradient alloc] initWithStartingColor:[NSColor colorWithRed:1 green:.19 blue:.26 alpha:1]
                                           endingColor:[NSColor colorWithRed:.72 green:0 blue:.13
                                                                       alpha:1]] drawInBezierPath:p
                                                                                            angle:-90];
            [NSColor.whiteColor setFill];
            NSRectFill(NSMakeRect(44, 18, 12, 50));
            NSRectFill(NSMakeRect(30, 45, 40, 11));
            return YES;
        }];
}
