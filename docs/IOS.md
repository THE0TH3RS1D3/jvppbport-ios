# iPhone and iPad version

> **Status: written but not yet run.** This port was made without a Mac or an
> iOS device at hand. The platform code follows the Android version closely and
> the generated pieces (the assembly conversion, the gMain aliases, the icon)
> were run and checked on Linux, but nothing has been compiled with Apple's
> toolchain or started on an iPhone yet. Expect to fix a build error or two on
> the first try, and please report what you find.

## What it is

The same game and the same touch controls as the Android version: the table
at the top, a cabinet strip under it with two round flipper buttons and a pause
button, swipes to tilt, tap or swipe in the menus, a BACK button in the top left
corner. Options → PINBALL KEYS → TOUCH still picks BUTTONS / PLAIN / ZONES / OFF.
Controllers (MFi, Xbox, PlayStation) work through SDL; the game's rumble uses the
phone's haptic motor (Core Haptics) or the controller's.

iOS specifics:

* The picture is laid out inside the **safe area**, so the notch, the Dynamic
  Island and the home indicator never cover the table or the buttons.
* Portrait only, full screen, on iPhone and iPad.
* The **ROM** is chosen with the Files document picker (CHOOSE ROM FILE).
* The save, settings and log are in the app's **Documents** folder, shown in the
  Files app under *On My iPhone → JVPPBPort* (`jvppbport.sav` is a normal GBA save).
* When the app is interrupted (Home, Control Center, a call) the game is saved
  and paused, as on Android. SAVE AND QUIT in the pause menu ends the app.

## Building (on a Mac)

You need Xcode (or its command line tools: `xcode-select --install`), `python3`
and `cmake` (`brew install cmake`). No ROM and no Xcode project are needed.

```sh
make ios          # device:     build-JVPPBPort-ios/JVPPBPort.app
make ios-sim      # simulator:  build-JVPPBPort-ios-sim/JVPPBPort.app
make ios-ipa      # build-JVPPBPort-ios/JVPPBPort.ipa
```

The first build downloads SDL3's source (checked by its SHA-256) and builds it
as a shared library. Settings: `BUNDLE_ID=com.you.jvppbport`, `MIN_IOS=14.0`.

### Running it

* **Simulator:** `xcrun simctl boot "iPhone 15"` (once), then
  `xcrun simctl install booted build-JVPPBPort-ios-sim/JVPPBPort.app` and
  `xcrun simctl launch booted com.jvppbport.ios`. Put the ROM on the simulator
  by dragging it onto the simulator window (it lands in Files).
* **Your own device:** sign with your Apple ID's development certificate:
  `make ios SIGN="Apple Development: Your Name (TEAMID)" PROFILE=/path/to.mobileprovision BUNDLE_ID=<the profile's id>`,
  then install with `xcrun devicectl device install app --device <id> build-JVPPBPort-ios/JVPPBPort.app`
  (Xcode 15 or later). Free accounts need the app re-signed every 7 days.
* **Sideloading tools** (AltStore, SideStore, Sideloadly): give them the `.ipa`
  from `make ios-ipa`; they sign it themselves. Everything inside the app,
  including the three `.dylib` files, gets signed.

## How it differs from the other versions

| | Android | iOS |
|---|---|---|
| Table pictures at first start | `fork()`ed copies of the app | two extra copies of the game, `libjvppbjob0/1.dylib`, loaded with `dlopen` on threads (iOS has no `fork()`); each has its own variables, so it plays the table like a new process. Settings reach them through `PortGetenv` (`portenv.c`), not the environment |
| Game data layouts (`gen/*.s`) | used as they are | rewritten for Apple's assembler by `tools/machogen.py`; gMain and its aliases come from a small program run on the Mac |
| SDL3 | `libSDL3.so` | `libSDL3.dylib` in the app's `Frameworks` folder, shared by the app and the jobs |
| File picker, haptics, folders | Java activity | `src/ios.m` |
| Back key | closes the app on the main menu | none (iOS has no Back) |

Everything marked `#ifdef __ANDROID__` that is really "a phone" (touch layout,
saving in the background, no wallpaper) is now `#ifdef PORT_MOBILE`, defined
for Android and iOS by `include/jvppbport_plat.h`, which the Makefiles include
into every file.

## If the build or the first start fails

* `Makefile.ios` is the place for compiler flags; the assembly rewrite is
  `tools/machogen.py`. A link error naming `_gMain_...` or a `.zerofill`
  assembler error points there.
* "can't load .../Frameworks/libjvppbjob0.dylib" in `jvppbport.log` (in Files):
  the app wasn't signed with its Frameworks, or `dlopen` is blocked on that
  install route.
* With no table pictures (setup says so in the log) the game still runs; Field
  Select and bonus stages just show without them.
* Send `jvppbport.log` along with the device and iOS version.
