import AppKit
import SwiftUI

@MainActor
final class FloatingBallController {
    static let shared = FloatingBallController()

    private var panel: NSPanel?
    private var model: AppModel?
    private var isExpanded = false
    private var collapsedOrigin: NSPoint?
    private var dragStartMouse: NSPoint?
    private var dragStartOrigin: NSPoint?
    private var screenObserver: NSObjectProtocol?

    private let collapsedSize = NSSize(width: 72, height: 72)
    private let expandedSize = NSSize(width: 260, height: 226)
    private let defaults = UserDefaults.standard

    private enum Key {
        static let x = "floatingBallX"
        static let y = "floatingBallY"
    }

    var isVisible: Bool {
        panel?.isVisible == true
    }

    func show(model: AppModel) {
        self.model = model
        if let panel, panel.isVisible { return }
        closePanel()

        let root = FloatingBallView(
            model: model,
            onExpandedChange: { [weak self] expanded in
                self?.setExpanded(expanded)
            },
            onDragChanged: { [weak self] in
                self?.dragChanged()
            },
            onDragEnded: { [weak self] in
                self?.dragEnded()
            }
        )
        let hosting = FirstMouseHostingView(rootView: root)
        hosting.autoresizingMask = [.width, .height]

        let panel = FloatingPanel(
            contentRect: NSRect(origin: .zero, size: collapsedSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isMovable = false
        panel.isMovableByWindowBackground = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.title = "MacBoard 悬浮球"
        panel.setAccessibilityLabel("MacBoard API 余额悬浮球")
        panel.contentView = hosting

        let origin = restoredOrigin()
        collapsedOrigin = origin
        panel.setFrame(NSRect(origin: origin, size: collapsedSize), display: true)
        panel.orderFrontRegardless()

        self.panel = panel
        isExpanded = false

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.clampToScreen()
        }
    }

    func hide() {
        closePanel()
    }

    func setVisible(_ visible: Bool, model: AppModel) {
        if visible {
            show(model: model)
        } else {
            hide()
        }
    }

    private func closePanel() {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
            self.screenObserver = nil
        }
        panel?.contentView = nil
        panel?.orderOut(nil)
        panel = nil
        isExpanded = false
        dragStartMouse = nil
        dragStartOrigin = nil
    }

    private func setExpanded(_ expanded: Bool) {
        guard let panel, expanded != isExpanded else { return }

        if expanded {
            collapsedOrigin = panel.frame.origin
        }

        isExpanded = expanded
        let size = expanded ? expandedSize : collapsedSize
        let origin: NSPoint
        if expanded {
            origin = expandedOrigin(from: collapsedOrigin ?? panel.frame.origin)
        } else {
            origin = collapsedOrigin ?? defaultOrigin()
        }
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
    }

    private func dragChanged() {
        guard let panel else { return }
        let mouse = NSEvent.mouseLocation

        if dragStartMouse == nil {
            dragStartMouse = mouse
            dragStartOrigin = panel.frame.origin
        }
        guard let startMouse = dragStartMouse, let startOrigin = dragStartOrigin else { return }

        panel.setFrameOrigin(
            NSPoint(
                x: startOrigin.x + mouse.x - startMouse.x,
                y: startOrigin.y + mouse.y - startMouse.y
            )
        )
    }

    private func dragEnded() {
        guard let panel else { return }
        if isExpanded {
            collapsedOrigin = NSPoint(
                x: panel.frame.minX,
                y: panel.frame.maxY - collapsedSize.height
            )
        } else {
            collapsedOrigin = panel.frame.origin
        }
        saveOrigin(collapsedOrigin)
        dragStartMouse = nil
        dragStartOrigin = nil
    }

    private func clampToScreen() {
        guard let panel else { return }
        if isExpanded {
            let origin = expandedOrigin(from: collapsedOrigin ?? panel.frame.origin)
            panel.setFrameOrigin(origin)
        } else if !isOnScreen(panel.frame.origin) {
            let origin = defaultOrigin()
            collapsedOrigin = origin
            panel.setFrameOrigin(origin)
        }
    }

    private func expandedOrigin(from ballOrigin: NSPoint) -> NSPoint {
        let screen = screen(containing: ballOrigin) ?? NSScreen.main
        let frame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        var x = ballOrigin.x
        var y = ballOrigin.y - (expandedSize.height - collapsedSize.height)

        if x + expandedSize.width > frame.maxX - 8 {
            x = frame.maxX - expandedSize.width - 8
        }
        if x < frame.minX + 8 {
            x = frame.minX + 8
        }
        if y < frame.minY + 8 {
            y = frame.minY + 8
        }
        if y + expandedSize.height > frame.maxY - 8 {
            y = frame.maxY - expandedSize.height - 8
        }
        return NSPoint(x: x, y: y)
    }

    private func restoredOrigin() -> NSPoint {
        if
            let x = defaults.object(forKey: Key.x) as? Double,
            let y = defaults.object(forKey: Key.y) as? Double
        {
            let origin = NSPoint(x: x, y: y)
            if isOnScreen(origin) {
                return origin
            }
        }
        return defaultOrigin()
    }

    private func defaultOrigin() -> NSPoint {
        let frame = NSScreen.main?.visibleFrame
            ?? NSScreen.screens.first?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSPoint(
            x: frame.maxX - collapsedSize.width - 20,
            y: frame.minY + 120
        )
    }

    private func isOnScreen(_ origin: NSPoint) -> Bool {
        let rect = NSRect(origin: origin, size: collapsedSize)
        return NSScreen.screens.contains { $0.visibleFrame.intersects(rect) }
    }

    private func screen(containing origin: NSPoint) -> NSScreen? {
        let center = NSPoint(
            x: origin.x + collapsedSize.width / 2,
            y: origin.y + collapsedSize.height / 2
        )
        return NSScreen.screens.first { $0.visibleFrame.contains(center) } ?? NSScreen.main
    }

    private func saveOrigin(_ origin: NSPoint?) {
        guard let origin else { return }
        defaults.set(Double(origin.x), forKey: Key.x)
        defaults.set(Double(origin.y), forKey: Key.y)
    }
}

private final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}
