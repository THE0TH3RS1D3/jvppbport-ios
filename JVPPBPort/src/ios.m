// JVPPBPort: the iPhone and iPad app's own side, in Objective-C: the document
// picker for the ROM, the phone's haptic motor for the game's rumble, and the
// app's Documents folder. (The counterpart of android.c and the Java activity
// on Android.) Only the app itself has this file; the table job images
// (gamedata.c) get the empty versions in iosjob.c, so the Objective-C classes
// exist once.
#ifdef PORT_IOS
#import <AudioToolbox/AudioToolbox.h>
#import <CoreHaptics/CoreHaptics.h>
#import <UIKit/UIKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <stdio.h>
#include <string.h>
#include <SDL3/SDL.h>
#include "jvppbport.h"

// The name the picker gives its copy of the chosen file (in the app's
// temporary folder), and the only file PortIOSPickedFileDone deletes.
#define PICKED_NAME @"jvppbport-rom.gba"

void PortIOSDocumentsDir(char *out, size_t size)
{
    out[0] = '\0';
    @autoreleasepool
    {
        NSArray<NSString *> *dirs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);

        if (dirs.count > 0)
            snprintf(out, size, "%s", dirs[0].fileSystemRepresentation);
    }
}

// ---- The ROM picker ----

@interface PortRomPicker : NSObject <UIDocumentPickerDelegate>
@end

@implementation PortRomPicker

// The picker made its own copy of the file (asCopy), in the app's folders.
// It is copied once more under a name of ours, and handed to the setup screen
// as a dropped file, as the Android version does (setup.c takes both the same
// way). Nothing is read here: the ROM is checked there.
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls
{
    NSURL *url = urls.firstObject;
    NSString *dest = [NSTemporaryDirectory() stringByAppendingPathComponent:PICKED_NAME];
    NSFileManager *files = [NSFileManager defaultManager];
    NSError *error = nil;
    SDL_Event event;
    BOOL scoped;

    if (!url)
        return;
    scoped = [url startAccessingSecurityScopedResource];  // (a no-op for a copy; harmless)
    [files removeItemAtPath:dest error:nil];
    if (![files copyItemAtURL:url toURL:[NSURL fileURLWithPath:dest] error:&error])
    {
        fprintf(stderr, "JVPPBPort: can't copy the picked file: %s\n", error.localizedDescription.UTF8String);
        if (scoped)
            [url stopAccessingSecurityScopedResource];
        return;
    }
    if (scoped)
        [url stopAccessingSecurityScopedResource];
    SDL_zero(event);
    event.type = SDL_EVENT_DROP_FILE;
    event.drop.data = SDL_strdup(dest.fileSystemRepresentation);  // SDL frees it
    SDL_PushEvent(&event);
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller
{
}

@end

static PortRomPicker *sRomPicker;  // (the picker's delegate is a weak reference)

static UIViewController *TopViewController(void)
{
    UIWindow *window = nil;
    UIViewController *controller;

    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes)
    {
        if (![scene isKindOfClass:[UIWindowScene class]] || scene.activationState != UISceneActivationStateForegroundActive)
            continue;
        for (UIWindow *candidate in ((UIWindowScene *)scene).windows)
        {
            if (candidate.isKeyWindow)
                window = candidate;
        }
    }
    if (!window)
    {
        for (UIScene *scene in UIApplication.sharedApplication.connectedScenes)
        {
            if ([scene isKindOfClass:[UIWindowScene class]] && ((UIWindowScene *)scene).windows.count > 0)
                window = ((UIWindowScene *)scene).windows.firstObject;
        }
    }
    controller = window.rootViewController;
    while (controller.presentedViewController)
        controller = controller.presentedViewController;
    return controller;
}

static void ShowPicker(void)
{
    UIViewController *top = TopViewController();
    UIDocumentPickerViewController *picker;

    if (!top)
    {
        fprintf(stderr, "JVPPBPort: no screen to show the file picker on\n");
        return;
    }
    // Every file (a .gba has no system type of its own).
    picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[ UTTypeData ] asCopy:YES];
    if (!sRomPicker)
        sRomPicker = [[PortRomPicker alloc] init];
    picker.delegate = sRomPicker;
    picker.allowsMultipleSelection = NO;
    [top presentViewController:picker animated:YES completion:nil];
}

// Opens the document picker. The answer comes later, as SDL_EVENT_DROP_FILE.
void PortIOSPickRom(void)
{
    if ([NSThread isMainThread])
        ShowPicker();
    else
        dispatch_async(dispatch_get_main_queue(), ^{ ShowPicker(); });
}

// Deletes the copy made by the picker once the setup screen has read it.
void PortIOSPickedFileDone(const char *path)
{
    size_t len = strlen(path), name = strlen(PICKED_NAME.UTF8String);

    if (len > name && strcmp(path + len - name, PICKED_NAME.UTF8String) == 0)
        remove(path);
}

// ---- Rumble ----
//
// The game's rumble (see PortRumble in pad.c): on until told off, and told
// "on" again every second while it lasts. Core Haptics where the device has
// it (iPhones from the 8 on); the plain vibration (a short buzz, nothing on an
// iPad) where it doesn't.

static CHHapticEngine *sEngine;
static id<CHHapticPatternPlayer> sPlayer;

static void HapticsOff(void)
{
    [sPlayer stopAtTime:0 error:nil];
    sPlayer = nil;
}

static void HapticsOn(void)
{
    NSError *error = nil;
    CHHapticEventParameter *strength, *sharpness;
    CHHapticEvent *event;
    CHHapticPattern *pattern;
    id<CHHapticPatternPlayer> player;

    if (!CHHapticEngine.capabilitiesForHardware.supportsHaptics)
    {
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate);
        return;
    }
    if (!sEngine)
    {
        sEngine = [[CHHapticEngine alloc] initAndReturnError:&error];
        if (!sEngine)
            return;
        sEngine.playsHapticsOnly = YES;
        sEngine.stoppedHandler = ^(CHHapticEngineStoppedReason reason) {
            sPlayer = nil;
        };
        sEngine.resetHandler = ^{
            [sEngine startAndReturnError:nil];
        };
    }
    if (![sEngine startAndReturnError:&error])
        return;
    strength = [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticIntensity value:1.0f];
    sharpness = [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticSharpness value:0.4f];
    event = [[CHHapticEvent alloc] initWithEventType:CHHapticEventTypeHapticContinuous
                                          parameters:@[ strength, sharpness ]
                                        relativeTime:0
                                            duration:2.0];  // as long as the controller rumble lasts (RUMBLE_MS)
    pattern = [[CHHapticPattern alloc] initWithEvents:@[ event ] parameters:@[] error:&error];
    if (!pattern)
        return;
    player = [sEngine createPlayerWithPattern:pattern error:&error];
    if (!player)
        return;
    HapticsOff();
    sPlayer = player;
    [sPlayer startAtTime:0 error:&error];
}

void PortIOSVibrate(int on)
{
    if (on)
        HapticsOn();
    else
        HapticsOff();
}
#endif
