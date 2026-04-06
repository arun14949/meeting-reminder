import AppKit
import SwiftUI

final class NotchWidgetWindow {
    private var panel: NSPanel?

    func show(with content: some View) {
        if panel != nil {
            updateContent(with: content)
            return
        }

        let hostingView = NSHostingView(rootView: AnyView(content))
        let widgetWidth: CGFloat = 280
        let widgetHeight: CGFloat = 70

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: widgetWidth, height: widgetHeight),
            styleMask: [.borderless, .nonactivatingPanel, .hudWindow],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary]
        panel.isMovableByWindowBackground = false
        panel.contentView = hostingView

        positionAtNotch(panel: panel, width: widgetWidth, height: widgetHeight)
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

    private func positionAtNotch(panel: NSPanel, width: CGFloat, height: CGFloat) {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.frame
        let visibleFrame = screen.visibleFrame

        // Menu bar height
        let menuBarHeight = screenFrame.maxY - visibleFrame.maxY

        // Center horizontally, position just below menu bar
        let x = screenFrame.midX - width / 2
        let y = screenFrame.maxY - menuBarHeight - height

        panel.setFrame(NSRect(x: x, y: y, width: width, height: height), display: true)
    }
}
