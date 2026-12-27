#import <AppKit/AppKit.h>
#import "Drop.h"
int main(void) {
    @autoreleasepool {
        for (int i = 16; i <= 512; i *= 2)
            if (i != 64)
                for (int j = 1; j <= 2; j++) {
                    NSBitmapImageRep *rep =
                        [NSBitmapImageRep imageRepWithData:drop(i * j, YES).TIFFRepresentation];
                    NSString *file = [NSString
                        stringWithFormat:@"build/Drop.iconset/icon_%dx%d%@.png", i, i, j == 1 ? @"" : @"@2x"];
                    if (![[rep representationUsingType:NSBitmapImageFileTypePNG
                                            properties:@{}] writeToFile:file atomically:YES])
                        return 1;
                }
    }
}
