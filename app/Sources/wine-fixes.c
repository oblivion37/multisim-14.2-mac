// Multisim 14.2 for Mac
// Copyright (C) 2026  the Multisim 14.2 for Mac contributors
// GNU General Public License, version 3 or later. See the LICENSE file.
//
// A small library for the Wine on macOS 15 and 26. setup.sh and Multisim.swift load
// it into every Windows program that they start.

#include <CoreFoundation/CoreFoundation.h>
#include <VideoToolbox/VideoToolbox.h>
#include <dlfcn.h>

// 1. The name. This Wine is not inside an app of its own, so macOS shows Multisim
// under its file name, "wine", in the Dock and in the menu bar. There is no official
// function to change that. If one of these does not exist in some version of macOS,
// the name stays what it is.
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

// 2. The start. Before its first window, Wine asks whether this Mac can record video.
// To answer that, macOS checks the signature of all of Wine, 5 GB, and that every
// time. Multisim records no video, so the answer is no.
static OSStatus no_video(CFAllocatorRef allocator, int32_t width, int32_t height, CMVideoCodecType codec,
                         CFDictionaryRef encoder, CFDictionaryRef source, CFAllocatorRef data,
                         VTCompressionOutputCallback output, void *context, VTCompressionSessionRef *session) {
    if (session) *session = NULL;
    return kVTCouldNotFindVideoEncoderErr;
}

// The linker puts the first one in place of the second.
__attribute__((used, section("__DATA,__interpose"))) static const struct {
    const void *mine, *original;
} replace_video = {no_video, VTCompressionSessionCreate};
