// Places the island's panel directly. The ui runner refuses origins whose frame does not reach
// into a screen's visible area, and the closed island lives entirely inside the menu bar strip,
// so it would otherwise stay wherever AppKit first put it.
#import <AppKit/AppKit.h>
#include <stdint.h>

// Moves and sizes the app's first borderless window to (x, y, w, h) in screen points with a
// bottom-left origin. Returns 1 when a window was placed.
int32_t island_place(double x, double y, double w, double h) {
    @autoreleasepool {
        for (NSWindow *win in [NSApp windows]) {
            if ((win.styleMask & NSWindowStyleMaskTitled) != 0) continue;
            NSRect want = NSMakeRect(x, y, w, h);
            if (!NSEqualRects(win.frame, want)) [win setFrame:want display:YES animate:NO];
            return 1;
        }
    }
    return 0;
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
