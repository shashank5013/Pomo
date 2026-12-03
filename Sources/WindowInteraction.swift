import AppKit
import SwiftUI

/// An explicit mouse surface is needed because SwiftUI text/scroll views consume background clicks.
@MainActor
final class WindowDragView: NSView {
    private var pointerOrigin: NSPoint?
    private var windowOrigin: NSPoint?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
    }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        pointerOrigin = window.convertPoint(toScreen: event.locationInWindow)
        windowOrigin = window.frame.origin
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window, let pointerOrigin, let windowOrigin else { return }
        let pointer = window.convertPoint(toScreen: event.locationInWindow)
        window.setFrameOrigin(NSPoint(x: windowOrigin.x + pointer.x - pointerOrigin.x,
                                     y: windowOrigin.y + pointer.y - pointerOrigin.y))
    }

    override func mouseUp(with event: NSEvent) {
        pointerOrigin = nil
        windowOrigin = nil
    }

    override func scrollWheel(with event: NSEvent) {
        nextResponder?.scrollWheel(with: event)
    }
}

struct WindowDragSurface: NSViewRepresentable {
    func makeNSView(context: Context) -> WindowDragView { WindowDragView() }
    func updateNSView(_ view: WindowDragView, context: Context) {}
}

@MainActor
struct WindowPlacement {
    let defaults: UserDefaults

    func save(topLeft: NSPoint, for key: String) {
        defaults.set([topLeft.x, topLeft.y], forKey: key)
    }

    func origin(for key: String, size: NSSize, screens: [NSRect], fallback: NSRect) -> NSPoint {
        let saved = defaults.array(forKey: key) as? [Double]
        let topLeft = saved.flatMap { coordinates -> NSPoint? in
            guard coordinates.count == 2, coordinates.allSatisfy(\.isFinite) else { return nil }
            return NSPoint(x: coordinates[0], y: coordinates[1])
        }
        let screen = screens.first { screen in
            guard let topLeft else { return false }
            return screen.insetBy(dx: -1, dy: -1).contains(topLeft)
        } ?? fallback
        let desired = topLeft ?? NSPoint(x: screen.maxX - size.width - 22, y: screen.maxY - 18)
        return NSPoint(x: max(screen.minX, min(desired.x, screen.maxX - size.width)),
                       y: max(screen.minY, min(desired.y - size.height, screen.maxY - size.height)))
    }
}
