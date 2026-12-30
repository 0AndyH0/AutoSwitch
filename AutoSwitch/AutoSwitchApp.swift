import AppKit

@main
@MainActor
final class AutoSwitchApp: NSObject, NSApplicationDelegate {
    private let controller = SwitchController()
    private var statusItem: StatusItem?

    static func main() {
        let app = NSApplication.shared
        let delegate = AutoSwitchApp()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = StatusItem(controller: controller)
        controller.start()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        statusItem?.show()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller.stop()
    }
}
