import AppKit
import ApplicationServices

final class AppDelegate: NSObject, NSApplicationDelegate, GestureEngineDelegate, NSMenuDelegate {
    private let defaults = UserDefaults.standard
    private let engine = GestureEngine()
    private let cursorGuard = CursorGuard()
    private let hud = HUD()
    private var multitouch: Multitouch?
    private var statusItem: NSStatusItem!
    private var permissionTimer: Timer?
    private var seekRemainder: Float = 0
    private var seekCount = 0
    private var startCursor: CGPoint = .zero

    private let verticalGain: Float = 1.25
    private let horizontalGain: Float = 1.0
    private let seekStep: Float = 0.06
    private let typingCooldown: TimeInterval = 0.75

    private var isEnabled: Bool {
        get { defaults.object(forKey: "enabled") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "enabled") }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        engine.delegate = self
        engine.canStart = { [weak self] in
            guard let self else { return true }
            return ProcessInfo.processInfo.systemUptime - self.cursorGuard.lastKeyPress > self.typingCooldown
        }
        setUpStatusItem()
        requestAccessibility()
        multitouch = Multitouch()
        applyEnabled()
    }

    func applicationWillTerminate(_ notification: Notification) {
        multitouch?.end()
    }

    private func applyEnabled() {
        if isEnabled {
            multitouch?.begin { [weak self] touches in self?.handle(touches) }
        } else {
            multitouch?.end()
            engine.reset()
        }
        statusItem.button?.appearsDisabled = !isEnabled
    }

    private func handle(_ touches: [Touch]) {
        let wasEngaged = engine.isEngaged
        engine.process(touches)
        if !wasEngaged && engine.isEngaged {
            startCursor = CursorGuard.currentLocation
        }
        if cursorGuard.isPinned { cursorGuard.hold() }
    }

    func gestureBegan(_ zone: Zone) {
        seekRemainder = 0
        seekCount = 0
        if zone == .top { KeyboardBrightness.takeManualControl() }
        if cursorGuard.isInstalled { cursorGuard.pin(at: startCursor) }
    }

    func gesture(_ zone: Zone, moved delta: Float) {
        switch zone {
        case .right:
            let current = SystemVolume.value ?? 0
            let level = SystemVolume.set(current + delta * verticalGain) ?? current
            hud.show(symbol: volumeSymbol(level), level: level, text: percent(level))

        case .left:
            let current = DisplayBrightness.value ?? 0
            let level = DisplayBrightness.set(current + delta * verticalGain) ?? current
            hud.show(symbol: "sun.max.fill", level: level, text: percent(level))

        case .top:
            let current = KeyboardBrightness.value ?? 0
            let level = KeyboardBrightness.set(current + delta * horizontalGain, commit: false) ?? current
            hud.show(symbol: "light.max", level: level, text: percent(level))

        case .bottom:
            seekRemainder += delta
            while abs(seekRemainder) >= seekStep {
                let forward = seekRemainder > 0
                KeyPoster.tap(forward ? KeyPoster.rightArrow : KeyPoster.leftArrow)
                seekRemainder -= forward ? seekStep : -seekStep
                seekCount += forward ? 1 : -1
            }
            let symbol = seekCount >= 0 ? "goforward" : "gobackward"
            hud.show(symbol: symbol, level: nil, text: seekCount == 0 ? "0" : String(format: "%+d", seekCount))
        }
    }

    func gestureEnded(_ zone: Zone) {
        cursorGuard.release()
        if zone == .top, let level = KeyboardBrightness.value {
            KeyboardBrightness.set(level, commit: true)
        }
    }

    private func volumeSymbol(_ level: Float) -> String {
        switch level {
        case 0: return "speaker.slash.fill"
        case ..<0.34: return "speaker.wave.1.fill"
        case ..<0.67: return "speaker.wave.2.fill"
        default: return "speaker.wave.3.fill"
        }
    }

    private func percent(_ level: Float) -> String {
        "\(Int((level * 100).rounded()))%"
    }

    private func requestAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        if AXIsProcessTrustedWithOptions(options) {
            cursorGuard.install()
            return
        }
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] timer in
            guard let self, AXIsProcessTrusted() else { return }
            timer.invalidate()
            self.permissionTimer = nil
            self.cursorGuard.install()
        }
    }

    private func setUpStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = MenuBarIcon.make()
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let toggle = NSMenuItem(title: "Enabled", action: #selector(toggleEnabled), keyEquivalent: "")
        toggle.state = isEnabled ? .on : .off
        toggle.target = self
        menu.addItem(toggle)
        menu.addItem(.separator())

        for (title, symbol) in [
            ("Right edge ↕  Volume", "speaker.wave.2"),
            ("Left edge ↕  Display brightness", "sun.max"),
            ("Top edge ↔  Keyboard brightness", "light.max"),
            ("Bottom edge ↔  Seek video", "goforward"),
        ] {
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            item.isEnabled = false
            menu.addItem(item)
        }
        menu.addItem(.separator())

        if multitouch == nil {
            let item = NSMenuItem(title: "Trackpad unavailable", action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        }

        if !AXIsProcessTrusted() {
            let item = NSMenuItem(title: "Grant Accessibility (needed for seek)…", action: #selector(openAccessibility), keyEquivalent: "")
            item.target = self
            menu.addItem(item)
        }

        menu.addItem(.separator())

        menu.addItem(NSMenuItem(title: "Quit EdgeSwipe", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    @objc private func toggleEnabled() {
        isEnabled.toggle()
        applyEnabled()
    }

    @objc private func openAccessibility() {
        requestAccessibility()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
