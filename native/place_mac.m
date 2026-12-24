// Places the island's panel directly. The ui runner refuses origins whose frame does not reach
// into a screen's visible area, and the closed island lives entirely inside the menu bar strip,
// so it would otherwise stay wherever AppKit first put it.
#import <AppKit/AppKit.h>
#import <ServiceManagement/ServiceManagement.h>
#include <stdint.h>

static NSWindow *island_window(void) {
    for (NSWindow *win in [NSApp windows]) {
        if ((win.styleMask & NSWindowStyleMaskTitled) == 0) return win;
    }
    return nil;
}

// Moves and sizes the app's first borderless window to (x, y, w, h) in screen points with a
// bottom-left origin. Returns 1 when a window was placed.
int32_t island_place(double x, double y, double w, double h) {
    @autoreleasepool {
        NSWindow *win = island_window();
        if (!win) return 0;
        NSRect want = NSMakeRect(x, y, w, h);
        if (!NSEqualRects(win.frame, want)) [win setFrame:want display:YES animate:NO];
        return 1;
    }
}

// Frame of the screen with the menu bar (x, y, w, h), its menu-bar/notch height, the notch
// width (0 without one) and the notch's centre x. Returns 7 on success.
int32_t island_main_screen(double *out, size_t n) {
    if (!out || n < 7) return -1;
    @autoreleasepool {
        NSArray<NSScreen *> *screens = [NSScreen screens];
        if (screens.count == 0) return -1;
        NSScreen *s = screens[0];
        NSRect f = s.frame;
        NSRect v = s.visibleFrame;
        double top = (f.origin.y + f.size.height) - (v.origin.y + v.size.height);
        double notch = 0;
        double mid = f.origin.x + f.size.width / 2;
        if (@available(macOS 12.0, *)) {
            if (s.safeAreaInsets.top > 0) {
                top = s.safeAreaInsets.top;
                NSRect l = s.auxiliaryTopLeftArea;
                NSRect r = s.auxiliaryTopRightArea;
                notch = f.size.width - l.size.width - r.size.width;
                // The housing is not always exactly centred; wrap it, not the screen's middle.
                mid = f.origin.x + l.size.width + notch / 2;
            }
        }
        out[0] = f.origin.x;
        out[1] = f.origin.y;
        out[2] = f.size.width;
        out[3] = f.size.height;
        out[4] = top;
        out[5] = notch;
        out[6] = mid;
    }
    return 7;
}

// The ui runner opens HUD windows that refuse keyboard focus. While the island is open it must
// accept typing. mode 0: refuse focus and hand it back to the app the user was in; 1: accept it
// on click; 2: take it now. Returns 1 when the window took the mode.
int32_t island_focus(int32_t mode) {
    @autoreleasepool {
        NSWindow *win = island_window();
        if (!win || ![win respondsToSelector:NSSelectorFromString(@"setAllowsKey:")]) return 0;
        BOOL was_key = win.isKeyWindow;
        [win setValue:@(mode > 0) forKey:@"allowsKey"];
        if (mode == 2) [win makeKeyWindow];
        if (mode == 0 && was_key) {
            // Ordering out is what makes AppKit return key status to the active app's window.
            [win orderOut:nil];
            [win orderFrontRegardless];
        }
        return 1;
    }
}

// Decodes the image file at `path` into `side` x `side` RGBA texels. Returns 1 on success.
int32_t island_image(const uint8_t *path, size_t path_n, uint8_t *out, size_t out_n, int32_t side) {
    if (side <= 0 || out_n < (size_t)side * (size_t)side * 4) return 0;
    @autoreleasepool {
        NSString *p = [[NSString alloc] initWithBytes:path length:path_n encoding:NSUTF8StringEncoding];
        NSImage *img = p ? [[NSImage alloc] initWithContentsOfFile:p] : nil;
        CGImageRef cg = [img CGImageForProposedRect:NULL context:nil hints:nil];
        if (!cg) return 0;
        CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
        CGContextRef ctx = CGBitmapContextCreate(out, (size_t)side, (size_t)side, 8, (size_t)side * 4, rgb,
                                                 (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
        CGColorSpaceRelease(rgb);
        if (!ctx) return 0;
        CGContextSetInterpolationQuality(ctx, kCGInterpolationHigh);
        CGContextDrawImage(ctx, CGRectMake(0, 0, side, side), cg);
        CGContextRelease(ctx);
        return 1;
    }
}

// 1 when the user asked macOS to reduce motion.
int32_t island_calm(void) { return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion; }

int32_t island_copy(const uint8_t *text, size_t n) {
    @autoreleasepool {
        NSString *s = [[NSString alloc] initWithBytes:text length:n encoding:NSUTF8StringEncoding];
        if (!s) return 0;
        [NSPasteboard.generalPasteboard clearContents];
        return [NSPasteboard.generalPasteboard setString:s forType:NSPasteboardTypeString];
    }
}

// Start at login. want: 1 on, 0 off, -1 only ask. Returns 1 on, 0 off, -1 when this isn't an
// installed app or macOS refused.
int32_t island_login(int32_t want) {
    @autoreleasepool {
        if (![NSBundle.mainBundle.bundlePath hasSuffix:@".app"]) return -1;
        SMAppService *app = SMAppService.mainAppService;
        NSError *err = nil;
        if (want == 1 && app.status != SMAppServiceStatusEnabled && ![app registerAndReturnError:&err]) return -1;
        if (want == 0 && app.status == SMAppServiceStatusEnabled && ![app unregisterAndReturnError:&err]) return -1;
        return app.status == SMAppServiceStatusEnabled;
    }
}
