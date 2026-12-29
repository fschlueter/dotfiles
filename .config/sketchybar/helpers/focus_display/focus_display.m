// Makes a display without windows the active one (the one with the active menu bar) by focusing an invisible 1x1
// window there: sketchybar draws popups only on the active display. When this ends, macOS gives the focus back.
// Usage: focus_display built-in|main    runs until it loses the focus or is killed
#import <Cocoa/Cocoa.h>

@interface Window : NSWindow
@end
@implementation Window
- (BOOL)canBecomeKeyWindow { return YES; }
@end

int main(int argc, char** argv) {
  @autoreleasepool {
    NSScreen* screen = NSScreen.screens.firstObject; // the main display
    if (argc > 1 && strcmp(argv[1], "built-in") == 0)
      for (NSScreen* s in NSScreen.screens)
        if (CGDisplayIsBuiltin([s.deviceDescription[@"NSScreenNumber"] unsignedIntValue])) screen = s;
    NSApplication* app = NSApplication.sharedApplication;
    app.activationPolicy = NSApplicationActivationPolicyRegular; // an accessory app does not activate the menu bar
    NSRect frame = NSMakeRect(NSMidX(screen.frame), NSMidY(screen.frame), 1, 1);
    Window* window = [[Window alloc] initWithContentRect:frame styleMask:NSWindowStyleMaskBorderless
                                                 backing:NSBackingStoreBuffered defer:NO];
    window.backgroundColor = NSColor.clearColor;
    window.opaque = NO;
    [NSNotificationCenter.defaultCenter addObserverForName:NSApplicationDidResignActiveNotification object:nil queue:nil
                                                usingBlock:^(NSNotification* n) { exit(0); }];
    [window makeKeyAndOrderFront:nil];
    [app activateIgnoringOtherApps:YES];
    [app run];
  }
}
