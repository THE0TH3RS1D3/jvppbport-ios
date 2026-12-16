// JVPPBPort: which kind of system this is built for, as two macros. Included
// into every file by the Makefile (-include), so it can be tested anywhere.
//
//   PORT_IOS     iPhone and iPad (also the iOS simulator)
//   PORT_MOBILE  a phone or tablet: Android or iOS. The things both have:
//                the whole screen is the window, fingers instead of a mouse,
//                the app is paused and saved when it leaves the screen, no
//                wallpaper, no portable mode. What only Android has (its Java
//                side, the Back key) is still tested with __ANDROID__.
#ifndef GUARD_JVPPBPORT_PLAT_H
#define GUARD_JVPPBPORT_PLAT_H

#ifdef __APPLE__
#include <TargetConditionals.h>
#if TARGET_OS_IOS
#define PORT_IOS 1
#endif
#endif

#if defined(__ANDROID__) || defined(PORT_IOS)
#define PORT_MOBILE 1
#endif

#endif // GUARD_JVPPBPORT_PLAT_H
