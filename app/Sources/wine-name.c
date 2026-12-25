// Multisim 14.2 for Mac
// Copyright (C) 2026  the Multisim 14.2 for Mac contributors
// GNU General Public License, version 3 or later. See the LICENSE file.
//
// The Wine for macOS 15 and 26 is not inside an app of its own, so macOS shows
// Multisim under its file name, "wine", in the Dock and in the menu bar. This small
// library is loaded into it and says "Multisim 14.2" instead.

#include <CoreFoundation/CoreFoundation.h>
#include <dlfcn.h>

// macOS has no official function for this. If one of these does not exist in some
// version of macOS, the name stays what it is.
static void rename_program(CFNotificationCenterRef center, void *observer, CFNotificationName name,
                           const void *object, CFDictionaryRef details) {
    CFTypeRef (*current)(void) = dlsym(RTLD_DEFAULT, "_LSGetCurrentApplicationASN");
    OSStatus (*set)(int, CFTypeRef, CFStringRef, CFTypeRef, CFDictionaryRef *) =
        dlsym(RTLD_DEFAULT, "_LSSetApplicationInformationItem");
    CFStringRef *display_name = dlsym(RTLD_DEFAULT, "_kLSDisplayNameKey");
    CFTypeRef program = current ? current() : NULL;
    if (program && set && display_name) set(-2, program, *display_name, CFSTR("Multisim 14.2"), NULL);
}

// Only a program that shows windows ever hears this.
__attribute__((constructor)) static void wait_for_start(void) {
    CFNotificationCenterAddObserver(CFNotificationCenterGetLocalCenter(), NULL, rename_program,
                                    CFSTR("NSApplicationDidFinishLaunchingNotification"), NULL,
                                    CFNotificationSuspensionBehaviorDeliverImmediately);
}
