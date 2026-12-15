import AppKit
import SwiftUI

struct WindowConfigurator: NSViewRepresentable {
    var isFloating: Bool
    var onVisibilityChange: ((Bool) -> Void)?

    func makeNSView(context: Context) -> NSView {
        let view = FloatingWindowView()
        view.isFloating = isFloating
        view.onVisibilityChange = onVisibilityChange
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        guard let view = nsView as? FloatingWindowView else { return }
        view.isFloating = isFloating
        view.onVisibilityChange = onVisibilityChange
        view.applyLevel()
        view.reportVisibility()
    }
}

private final class FloatingWindowView: NSView {
    var isFloating = false {
        didSet { applyLevel() }
    }
    var onVisibilityChange: ((Bool) -> Void)?

    private var observers: [NSObjectProtocol] = []

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applyLevel()
        observeWindow()
        reportVisibility()
        DispatchQueue.main.async { [weak self] in
            self?.reportVisibility()
        }
    }

    func applyLevel() {
        window?.level = isFloating ? .floating : .normal
    }

    func reportVisibility() {
        guard let window else {
            onVisibilityChange?(false)
            return
        }
        let visible = window.isVisible
            && !window.isMiniaturized
            && window.occlusionState.contains(.visible)
        onVisibilityChange?(visible)
    }

    private func observeWindow() {
        let center = NotificationCenter.default
        observers.forEach(center.removeObserver)
        observers.removeAll()

        guard let window else {
            return
        }

        let names: [Notification.Name] = [
            NSWindow.didChangeOcclusionStateNotification,
            NSWindow.didMiniaturizeNotification,
            NSWindow.didDeminiaturizeNotification,
            NSWindow.willCloseNotification
        ]

        for name in names {
            observers.append(
                center.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                    self?.reportVisibility()
                }
            )
        }
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
    }
}
