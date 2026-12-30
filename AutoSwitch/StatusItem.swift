import AppKit
import Combine
import SwiftUI

@MainActor
final class StatusItem: NSObject, NSPopoverDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private let controller: SwitchController
    private var subscription: AnyCancellable?

    init(controller: SwitchController) {
        self.controller = controller
        super.init()
        popover.behavior = .transient
        popover.animates = false
        popover.delegate = self
        item.autosaveName = "AutoSwitch"
        item.button?.target = self
        item.button?.action = #selector(toggle)
        item.button?.setAccessibilityLabel("AutoSwitch 输入法切换")
        subscription = controller.$memory.map(\.preferences.enabled).removeDuplicates()
            .sink { [weak self] enabled in
                self?.item.button?.image = enabled ? Self.symbol() :
                    NSImage(systemSymbolName: "pause.circle", accessibilityDescription: "已暂停")
                self?.item.button?.toolTip = enabled ? "AutoSwitch · 输入法切换" : "AutoSwitch · 已暂停"
            }
    }

    @objc func toggle() {
        if popover.isShown {
            popover.close()
        } else {
            show()
        }
    }

    func show() {
        guard let button = item.button, !popover.isShown else { return }
        let content = NSHostingController(rootView: MenuView(controller: controller) {
            NSApp.terminate(nil)
        })
        content.sizingOptions = [.preferredContentSize]
        popover.contentViewController = content
        popover.contentSize = content.view.fittingSize
        controller.panelVisible = true
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        if !popover.isShown { controller.panelDidClose() }
    }

    func popoverDidClose(_ notification: Notification) {
        controller.panelDidClose()
        popover.contentViewController = nil
    }

    // A monochrome, resolution-independent miniature of the app icon.
    static func symbol() -> NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 18), flipped: false) { _ in
            NSColor.black.setStroke()
            func stroke(_ points: [(CGFloat, CGFloat)], width: CGFloat = 1.5) {
                let path = NSBezierPath()
                path.lineWidth = width
                path.lineCapStyle = .round
                path.lineJoinStyle = .round
                for (index, pair) in points.enumerated() {
                    let point = NSPoint(x: pair.0, y: pair.1)
                    if index == 0 { path.move(to: point) } else { path.line(to: point) }
                }
                path.stroke()
            }
            stroke([(1, 14.5), (9.5, 14.5), (9.5, 9.5), (1, 9.5), (1, 14.5)])
            stroke([(5.25, 16.6), (5.25, 7)])
            stroke([(12.6, 1.5), (16.5, 10), (17, 10), (20.8, 1.5)], width: 1.8)
            stroke([(14, 4.5), (19, 4.5)])
            stroke([(13, 14.5), (20, 14.5), (17.8, 16.7)], width: 1.3)
            stroke([(20, 14.5), (17.8, 12.3)], width: 1.3)
            stroke([(9, 3.5), (2, 3.5), (4.2, 5.7)], width: 1.3)
            stroke([(2, 3.5), (4.2, 1.3)], width: 1.3)
            return true
        }
        image.isTemplate = true
        return image
    }
}
