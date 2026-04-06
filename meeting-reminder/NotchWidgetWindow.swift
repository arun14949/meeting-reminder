import AppKit
import SwiftUI

final class NotchWidgetWindow {
    private var panel: NSPanel?

    // MacBook Pro notch dimensions (approximate)
    private let notchWidth: CGFloat = 180
    private let notchHeight: CGFloat = 32
    private let menuBarHeight: CGFloat = 24

    func show(with content: some View) {
        if panel != nil {
            updateContent(with: content)
            return
        }

        let widgetWidth: CGFloat = 320
        let widgetHeight: CGFloat = 50

        let hostingView = NSHostingView(rootView: AnyView(content))

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: widgetWidth, height: widgetHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = NSWindow.Level(Int(CGShieldingWindowLevel()))
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary]
        panel.isMovableByWindowBackground = false
        panel.contentView = hostingView

        positionBelowNotch(panel: panel, width: widgetWidth, height: widgetHeight)
        panel.alphaValue = 0
        panel.orderFrontRegardless()

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.3
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }

        self.panel = panel
    }

    func updateContent(with content: some View) {
        panel?.contentView = NSHostingView(rootView: AnyView(content))
    }

    func hide() {
        guard let panel else { return }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.3
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            self?.panel?.orderOut(nil)
            self?.panel = nil
        })
    }

    var isVisible: Bool {
        panel != nil
    }

    private func positionBelowNotch(panel: NSPanel, width: CGFloat, height: CGFloat) {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.frame

        // Position just below the notch: top of screen minus notch height
        let x = screenFrame.midX - width / 2
        let y = screenFrame.maxY - notchHeight - height

        panel.setFrame(NSRect(x: x, y: y, width: width, height: height), display: true)
    }
}
