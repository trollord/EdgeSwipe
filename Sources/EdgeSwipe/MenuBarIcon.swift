import AppKit

enum MenuBarIcon {
    static func make() -> NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 16), flipped: false) { _ in
            NSColor.black.set()

            let pad = NSBezierPath(roundedRect: NSRect(x: 1, y: 1, width: 20, height: 14), xRadius: 3.5, yRadius: 3.5)
            pad.lineWidth = 1.4
            pad.stroke()

            for rect in [
                NSRect(x: 3.6, y: 4.5, width: 1.6, height: 7),
                NSRect(x: 16.8, y: 4.5, width: 1.6, height: 7),
                NSRect(x: 7, y: 11.4, width: 8, height: 1.6),
                NSRect(x: 7, y: 3, width: 8, height: 1.6),
            ] {
                NSBezierPath(roundedRect: rect, xRadius: 0.8, yRadius: 0.8).fill()
            }

            NSBezierPath(ovalIn: NSRect(x: 15.4, y: 8.4, width: 4.4, height: 4.4)).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "EdgeSwipe"
        return image
    }
}
