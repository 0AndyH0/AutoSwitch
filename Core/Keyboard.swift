import AppKit
import Carbon

enum Focus {
    case application(AppIdentity, pid_t)
    case loginWindow
    case transient

    var pid: pid_t? {
        guard case let .application(_, pid) = self else { return nil }
        return pid
    }
}

@MainActor
protocol InputSystem: AnyObject {
    var focus: Focus { get }
    var isSecure: Bool { get }
    var current: InputSource? { get }
    var catalog: SourceCatalog { get }
    func reload()
    func select(_ source: InputSource) -> Bool
}

/// Text Input Source Services is used only on the main thread.
@MainActor
final class Keyboard: InputSystem {
    private var handles: [String: TISInputSource] = [:]
    private(set) var catalog = SourceCatalog(sources: [])

    init() { reload() }

    var focus: Focus {
        guard let app = NSWorkspace.shared.frontmostApplication,
              let id = app.bundleIdentifier else { return .transient }
        if id == "com.apple.loginwindow" { return .loginWindow }
        guard app != .current, app.activationPolicy == .regular else { return .transient }
        return .application(AppIdentity(id: id, name: app.localizedName ?? id), app.processIdentifier)
    }

    var isSecure: Bool { IsSecureEventInputEnabled() }

    func reload() {
        let filter: [String: Any] = [
            kTISPropertyInputSourceCategory as String: kTISCategoryKeyboardInputSource as String,
            kTISPropertyInputSourceIsSelectCapable as String: true
        ]
        let list = TISCreateInputSourceList(filter as CFDictionary, false)?
            .takeRetainedValue() as? [TISInputSource] ?? []
        handles.removeAll()
        let sources = list.compactMap { handle -> InputSource? in
            guard let source = describe(handle) else { return nil }
            handles[source.id] = handle
            return source
        }
        catalog = SourceCatalog(sources: sources)
    }

    var current: InputSource? {
        guard let handle = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return nil }
        return describe(handle)
    }

    func select(_ source: InputSource) -> Bool {
        guard let handle = handles[source.id] else { return false }
        return TISSelectInputSource(handle) == noErr
    }

    private func describe(_ handle: TISInputSource) -> InputSource? {
        func property(_ key: CFString) -> AnyObject? {
            guard let raw = TISGetInputSourceProperty(handle, key) else { return nil }
            return Unmanaged<AnyObject>.fromOpaque(raw).takeUnretainedValue()
        }
        guard let id = property(kTISPropertyInputSourceID) as? String else { return nil }
        let languages = property(kTISPropertyInputSourceLanguages) as? [String]
        return InputSource(id: id, primaryLanguage: languages?.first)
    }
}
