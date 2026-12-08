import CoreGraphics
import Foundation

enum Zone: CaseIterable {
    case left, right, top, bottom

    var isVertical: Bool { self == .left || self == .right }
}

struct ZoneLayout {
    var edgeWidth: Float = 0.13
    var edgeHeight: Float = 0.18

    func zones(at x: Float, _ y: Float) -> Set<Zone> {
        var result: Set<Zone> = []
        if x <= edgeWidth { result.insert(.left) }
        if x >= 1 - edgeWidth { result.insert(.right) }
        if y <= edgeHeight { result.insert(.bottom) }
        if y >= 1 - edgeHeight { result.insert(.top) }
        return result
    }
}

protocol GestureEngineDelegate: AnyObject {
    func gestureBegan(_ zone: Zone)
    func gesture(_ zone: Zone, moved delta: Float)
    func gestureEnded(_ zone: Zone)
}

final class GestureEngine {
    private enum Phase {
        case idle
        case ignored
        case tracking(id: Int32, startX: Float, startY: Float, startTime: TimeInterval, candidates: Set<Zone>)
        case active(id: Int32, zone: Zone, lastX: Float, lastY: Float)
    }

    weak var delegate: GestureEngineDelegate?
    var layout = ZoneLayout()
    var lockDistance: Float = 0.035
    var axisBias: Float = 1.3
    var aspectRatio: Float = 1.6
    var restTimeout: TimeInterval = 0.8
    var canStart: () -> Bool = { true }

    private var phase: Phase = .idle

    var activeZone: Zone? {
        if case .active(_, let zone, _, _) = phase { return zone }
        return nil
    }

    var isEngaged: Bool {
        switch phase {
        case .tracking, .active: return true
        default: return false
        }
    }

    func reset() {
        if case .active(_, let zone, _, _) = phase { delegate?.gestureEnded(zone) }
        phase = .idle
    }

    func process(_ touches: [Touch]) {
        let down = touches.filter(\.isDown)

        if down.isEmpty {
            reset()
            return
        }

        if down.count > 1 {
            if case .ignored = phase { return }
            reset()
            phase = .ignored
            return
        }

        let touch = down[0]

        switch phase {
        case .idle:
            let candidates = layout.zones(at: touch.x, touch.y)
            phase = candidates.isEmpty || !canStart()
                ? .ignored
                : .tracking(id: touch.id, startX: touch.x, startY: touch.y, startTime: ProcessInfo.processInfo.systemUptime, candidates: candidates)

        case .ignored:
            return

        case .tracking(let id, let startX, let startY, let startTime, let candidates):
            guard touch.id == id else { phase = .ignored; return }
            let dx = (touch.x - startX) * aspectRatio
            let dy = touch.y - startY
            guard hypot(dx, dy) >= lockDistance else {
                if ProcessInfo.processInfo.systemUptime - startTime > restTimeout { phase = .ignored }
                return
            }

            let wanted: Set<Zone>
            if abs(dy) >= abs(dx) * axisBias {
                wanted = [.left, .right]
            } else if abs(dx) >= abs(dy) * axisBias {
                wanted = [.top, .bottom]
            } else {
                phase = .ignored
                return
            }

            guard let zone = Zone.allCases.first(where: { candidates.contains($0) && wanted.contains($0) }) else {
                phase = .ignored
                return
            }

            phase = .active(id: id, zone: zone, lastX: startX, lastY: startY)
            delegate?.gestureBegan(zone)
            process(touches)

        case .active(let id, let zone, let lastX, let lastY):
            guard touch.id == id else { reset(); phase = .ignored; return }
            let delta = zone.isVertical ? touch.y - lastY : touch.x - lastX
            phase = .active(id: id, zone: zone, lastX: touch.x, lastY: touch.y)
            if delta != 0 { delegate?.gesture(zone, moved: delta) }
        }
    }
}
