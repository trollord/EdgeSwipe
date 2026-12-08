import CoreGraphics
import Foundation

final class CursorGuard {
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var anchor: CGPoint?
    private(set) var lastKeyPress: TimeInterval = 0
    var isPinned: Bool { anchor != nil }

    var isInstalled: Bool { tap != nil }

    @discardableResult
    func install() -> Bool {
        if tap != nil { return true }
        let types: [CGEventType] = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged, .keyDown]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << CGEventMask($1.rawValue)) }
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, refcon in
                guard let refcon else { return Unmanaged.passUnretained(event) }
                let guardian = Unmanaged<CursorGuard>.fromOpaque(refcon).takeUnretainedValue()
                return guardian.handle(type, event)
            },
            userInfo: refcon
        ) else { return false }
        self.tap = tap
        let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        self.source = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        return true
    }

    func pin(at point: CGPoint) {
        anchor = point
        CGWarpMouseCursorPosition(point)
    }

    func hold() {
        guard let anchor else { return }
        CGWarpMouseCursorPosition(anchor)
    }

    func release() {
        anchor = nil
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        if type == .keyDown {
            if event.getIntegerValueField(.eventSourceUserData) != KeyPoster.marker {
                lastKeyPress = ProcessInfo.processInfo.systemUptime
            }
            return Unmanaged.passUnretained(event)
        }
        if anchor != nil { return nil }
        return Unmanaged.passUnretained(event)
    }

    static var currentLocation: CGPoint {
        CGEvent(source: nil)?.location ?? .zero
    }
}
