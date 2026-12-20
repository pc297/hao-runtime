#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#include <stdio.h>

@interface HaoWindowProbe : NSWindow
@end

@implementation HaoWindowProbe
@end

int main(void)
{
    @autoreleasepool {
        setbuf(stdout, NULL);

        Class cls = objc_lookUpClass("HaoWindowProbe");
        printf("Guest window class: %p\n", cls);

        if (!cls) {
            puts("FAIL: Window subclass not registered");
            return 2;
        }

        printf("Superclass: %s\n",
               class_getName(class_getSuperclass(cls)));

        NSApplication *app = [NSApplication sharedApplication];
        [app setActivationPolicy:NSApplicationActivationPolicyRegular];

        NSWindow *window = [[HaoWindowProbe alloc]
            initWithContentRect:NSMakeRect(200, 200, 640, 480)
            styleMask:NSWindowStyleMaskTitled |
                      NSWindowStyleMaskClosable |
                      NSWindowStyleMaskResizable
            backing:NSBackingStoreBuffered
            defer:NO];

        printf("Window: %p\n", window);

        [window setTitle:@"ARM64 hao-runtime Window Test"];
        [window makeKeyAndOrderFront:nil];
        [app activateIgnoringOtherApps:YES];

        puts("Entering AppKit event loop");
        [app run];
    }
    return 0;
}
