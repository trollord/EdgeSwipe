# EdgeSwipe

macOS menu-bar app (LSUIElement, no Dock icon) that turns trackpad edge strips into sliders. One finger must start inside an edge strip, then slide along it:

| Edge   | Swipe | Action                | Backend |
|--------|-------|-----------------------|---------|
| Right  | ↕     | Volume                | CoreAudio `kAudioHardwareServiceDeviceProperty_VirtualMainVolume` on default output, auto mute/unmute at 0 |
| Left   | ↕     | Display brightness    | private `DisplayServices` (`DisplayServicesGet/SetBrightness`), built-in display only |
| Top    | ↔     | Keyboard backlight    | private `CoreBrightness` `KeyboardBrightnessClient` |
| Bottom | ↔     | Seek video            | posts ← / → arrow key events to the front app |

Public repo: https://github.com/trollord/EdgeSwipe (MIT, © 2026 ByteLights). Releases ship a universal (arm64 + x86_64) DMG, macOS 14+.

## Layout

- `Sources/EdgeSwipe/Multitouch.swift`: raw touches from private `MultitouchSupport` via `dlopen`/`dlsym`. The finger struct is 96 bytes: identifier at offset 16, state at 20, normalized x/y at 32/36 (y = 0 is the bottom). States 3 and 4 mean touching. Frames are dispatched to the main queue and everything runs on main.
- `Sources/EdgeSwipe/GestureEngine.swift`: phases idle → tracking → active (or ignored until all fingers lift). The axis locks after `lockDistance` of movement, with x scaled by `aspectRatio`. Corners resolve by direction. More than one finger cancels.
- `Sources/EdgeSwipe/Controls.swift`: `SystemVolume`, `DisplayBrightness`, `KeyboardBrightness`, `KeyPoster`.
- `Sources/EdgeSwipe/CursorGuard.swift`: one session `CGEventTap` that drops mouse-move/drag events and warps the cursor to its start point while a swipe is active. It also records the last real keyDown for palm rejection.
- `Sources/EdgeSwipe/HUD.swift`: non-activating overlay panel, joins all Spaces and full-screen apps.
- `Sources/EdgeSwipe/MenuBarIcon.swift`: menu-bar template icon drawn in code.
- `Sources/EdgeSwipe/AppDelegate.swift`: wiring, menu, tuning constants.
- `scripts/make-icon.swift` + `make-icon.sh`: render `Resources/AppIcon.png` and `AppIcon.icns` from code.
- `scripts/make-signing-cert.sh`: creates the self-signed "EdgeSwipe Signing" certificate.

## Tuning knobs

- Zone size: `ZoneLayout.edgeWidth` 0.13 and `edgeHeight` 0.18
- `GestureEngine`: `lockDistance` 0.035, `axisBias` 1.3, `restTimeout` 0.8s (a contact resting in an edge counts as a palm)
- `AppDelegate`: `verticalGain` 1.25, `horizontalGain` 1.0, `seekStep` 0.06 (one arrow press per 6% of width), `typingCooldown` 0.75s (no swipe starts this soon after a key press)

## Build and release

Only the Xcode Command Line Tools are installed (no Xcode). SwiftPM is used with Swift 6 tools and Swift 5 language mode.

```sh
./build.sh install   # universal build, sign, copy to /Applications, relaunch
./build.sh dmg       # build/EdgeSwipe-<version>.dmg (app + /Applications symlink)
./build.sh           # build only, into build/EdgeSwipe.app
```

Release checklist:
1. Bump `CFBundleShortVersionString` and `CFBundleVersion` in `Resources/Info.plist`.
2. Update the README if behaviour changed.
3. Run `./build.sh dmg` and verify with `codesign -dr -`: the requirement must say `certificate root = H"..."`, not a cdhash.
4. Commit, push `main`, then `gh release create vX.Y.Z build/EdgeSwipe-X.Y.Z.dmg` with user-facing notes (what changed, update steps, new-install steps).

## Gotchas learned the hard way

- **Accessibility keeps re-prompting:** an ad-hoc signature makes macOS key the permission to the cdhash, so every rebuild loses it. `build.sh` signs with the "EdgeSwipe Signing" certificate, which gives a stable requirement (identifier + certificate root). If the certificate is missing it falls back to ad-hoc and prints a warning. `tccutil reset Accessibility com.bytelights.edgeswipe` clears stale entries.
- **"Not trusted" certificate:** the certificate shows `CSSMERR_TP_NOT_TRUSTED` in `find-identity`. codesign still signs with it and TCC accepts it; trusting it isn't needed.
- **Homebrew OpenSSL p12 files:** they fail `security import` with "MAC verification failed". Use `/usr/bin/openssl` (LibreSSL), or the legacy flags `-certpbe PBE-SHA1-3DES -keypbe PBE-SHA1-3DES -macalg sha1`.
- **iCloud xattrs:** Desktop is synced by iCloud, which adds `com.apple.FinderInfo` and fileprovider xattrs, and those break `codesign --strict`. `build.sh` assembles and signs in a `mktemp` dir and copies out with `ditto`.
- **Relaunch race:** `open` right after `pkill` fails with -600, so `build.sh` sleeps 1s after the kill.
- **Keyboard backlight ignores sets:** while auto-brightness is on and the ambient light sensor reports `saturated` (bright room), sets are ignored. `KeyboardBrightness.takeManualControl()` turns auto off at the start of a top swipe. The keyboard ID comes from `copyKeyboardBacklightIDs` (a large number, not 0 or 1). The setter is `setBrightness:fadeSpeed:commit:forKeyboard:`, with commit=true on gesture end.
- **App's own arrow keys:** posted arrow keys are tagged with `eventSourceUserData = KeyPoster.marker` so the typing cooldown ignores them.
- **Seeking support:** arrow keys work in YouTube, web players, Netflix web and IINA, but not VLC or QuickTime.
- **No login item:** this is by design. The user wants the app to run only while it is opened.

## Verifying

- Controls can be checked from the CLI by compiling `Sources/EdgeSwipe/Controls.swift` with a tiny `main.swift` in the scratchpad that reads each value and writes it back unchanged.
- Gestures, the HUD and the menu-bar icon need the user's hands on the trackpad. Screen capture isn't permitted from the terminal, so ask the user to confirm.

## Conventions

- No code comments; explain in chat instead.
- Commits are authored as the configured git user (`bytelights`). No `Co-Authored-By: Claude` or other Claude attribution in commits, PRs or release notes.
- Push and release only when the user asks; they test locally first, then say "push".
