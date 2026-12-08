<p align="center">
  <img src="Resources/AppIcon.png" width="160" alt="EdgeSwipe icon">
</p>

<h1 align="center">EdgeSwipe</h1>

<p align="center">Turn the edges of your Mac trackpad into sliders for volume, brightness, keyboard light and video seeking.</p>

<p align="center">
  <a href="https://github.com/trollord/EdgeSwipe/releases/latest"><b>Download the latest .dmg</b></a>
</p>

---

## What it does

Put one finger in an edge strip of the trackpad and slide along that edge:

| Edge   | Swipe        | Controls                          |
|--------|--------------|-----------------------------------|
| Right  | up / down    | Volume                            |
| Left   | up / down    | Display brightness                |
| Top    | left / right | Keyboard backlight                |
| Bottom | left / right | Seek video back / forward         |

- Normal trackpad use is untouched. A swipe only takes over after your finger moves a little along the edge's direction, so taps still click, two fingers still scroll, and swipes that start in the middle just move the pointer.
- Palm rejection: an edge swipe can't start within 0.75s of a key press, and a contact that rests still in an edge strip is ignored, so palms brushing the trackpad while you type don't change anything.
- In a corner, the direction you move decides: up/down in the top-right corner is volume, left/right is keyboard light.
- The pointer stays still during an edge swipe, and a small overlay shows the current level.
- Seeking sends ← / → arrow keys to the front app. That works in YouTube and most web players, Netflix in the browser and IINA. Players that use other keys (VLC, QuickTime) won't seek correctly.

EdgeSwipe runs only while it is open. There is no login item. Quit it from the menu-bar icon.

## Install

1. Download `EdgeSwipe-x.y.z.dmg` from [Releases](https://github.com/trollord/EdgeSwipe/releases/latest).
2. Open the DMG and drag **EdgeSwipe** into **Applications**.
3. Open EdgeSwipe. The app isn't notarized by Apple, so the first launch is blocked:
   - Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to the EdgeSwipe message, then confirm.
   - Or run `xattr -dr com.apple.quarantine /Applications/EdgeSwipe.app` in Terminal and open it again.
4. When asked, allow EdgeSwipe in **System Settings → Privacy & Security → Accessibility**. It's needed for seeking and for keeping the pointer still while you swipe. Volume and brightness work without it.

From 1.1.1 on, every release is signed with the same certificate, so the Accessibility permission carries over when you update. If you're coming from 1.0.0 or 1.1.0, remove EdgeSwipe from the Accessibility list and add it again once.

## Requirements

- macOS 14 Sonoma or later, Apple Silicon or Intel
- A built-in MacBook trackpad or a Magic Trackpad
- Display brightness controls the built-in display. Keyboard light needs a backlit MacBook keyboard.

Swiping the top edge switches off **Adjust keyboard brightness in low light** (System Settings → Keyboard). While that setting is on, macOS ignores manual changes in a bright room. Turn it back on there whenever you like.

## Build from source

Requires the Xcode Command Line Tools (`xcode-select --install`).

```sh
git clone https://github.com/trollord/EdgeSwipe.git
cd EdgeSwipe
./build.sh install   # build a universal app and install it to /Applications
./build.sh dmg       # build build/EdgeSwipe-<version>.dmg
./build.sh           # build only, into build/EdgeSwipe.app
```

Run `scripts/make-signing-cert.sh` once first. It creates a local self-signed "EdgeSwipe Signing" certificate, and every build is signed with it, so macOS keeps the Accessibility permission across rebuilds. Without it, builds are signed ad-hoc and you'll have to re-grant Accessibility after each one.

Regenerate the app icon with `scripts/make-icon.sh`.

## How it works

| File | Role |
|------|------|
| `Sources/EdgeSwipe/Multitouch.swift` | Reads raw finger positions from the private `MultitouchSupport` framework |
| `Sources/EdgeSwipe/GestureEngine.swift` | Edge zones, direction lock and per-frame deltas |
| `Sources/EdgeSwipe/Controls.swift` | Volume (CoreAudio), display brightness (`DisplayServices`), keyboard light (`CoreBrightness`), arrow keys |
| `Sources/EdgeSwipe/CursorGuard.swift` | Event tap that holds the pointer still during a swipe |
| `Sources/EdgeSwipe/HUD.swift` | Level overlay |
| `Sources/EdgeSwipe/AppDelegate.swift` | Menu-bar app and wiring |

Tuning lives in a few constants: zone sizes in `ZoneLayout` (`GestureEngine.swift`), and `verticalGain`, `horizontalGain` and `seekStep` in `AppDelegate.swift`.

EdgeSwipe uses private Apple frameworks, so it can't ship on the Mac App Store and a future macOS update could break it.

## License

[MIT](LICENSE) © 2026 ByteLights
