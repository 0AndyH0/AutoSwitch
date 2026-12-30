import AppKit
import Carbon
import Combine

@MainActor
final class SwitchController: NSObject, ObservableObject {
    @Published private(set) var memory: InputMemory {
        didSet {
            if oldValue.preferences != memory.preferences {
                store.save(memory.preferences)
            }
        }
    }
    @Published private(set) var catalog: SourceCatalog
    @Published private(set) var warning: String?

    private let keyboard: InputSystem
    private let store: PreferenceStore
    private var lastPID: pid_t?
    private var pending: DispatchWorkItem?
    private var deferredChoice: InputSource?
    private var started = false
    var panelVisible = false

    init(store: PreferenceStore = PreferenceStore(), system: InputSystem? = nil) {
        let keyboard = system ?? Keyboard()
        self.keyboard = keyboard
        self.store = store
        self.memory = InputMemory(preferences: store.load())
        self.catalog = keyboard.catalog
        super.init()
    }

    func start() {
        guard !started else { return }
        started = true
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(appActivated),
                              name: NSWorkspace.didActivateApplicationNotification, object: nil)
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification,
                     NSWorkspace.sessionDidResignActiveNotification] {
            workspace.addObserver(self, selector: #selector(suspend), name: name, object: nil)
        }
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(self, selector: #selector(resume), name: name, object: nil)
        }
        let center = DistributedNotificationCenter.default()
        center.addObserver(self, selector: #selector(inputChanged),
                           name: .init(kTISNotifySelectedKeyboardInputSourceChanged as String),
                           object: nil, suspensionBehavior: .deliverImmediately)
        center.addObserver(self, selector: #selector(reloadSources),
                           name: .init(kTISNotifyEnabledKeyboardInputSourcesChanged as String),
                           object: nil, suspensionBehavior: .coalesce)
        synchronizeFocus()
    }

    func stop() {
        started = false
        suspend()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        DistributedNotificationCenter.default().removeObserver(self)
    }

    @objc private func suspend() {
        // The login screen may switch to ABC. It has no app rule, and the
        // same PID returning after unlock must count as a new visit.
        cancelPending()
        lastPID = nil
        _ = memory.enter(nil, current: nil)
    }

    @objc private func appActivated() {
        // The workspace posts at the *start* of activation. Read the actual
        // foreground PID on the next turn, coalescing rapid Cmd-Tab changes.
        DispatchQueue.main.async { [weak self] in self?.synchronizeFocus() }
    }

    @objc private func resume() {
        lastPID = nil
        reloadSources()
        appActivated()
    }

    @objc func reloadSources() {
        keyboard.reload()
        catalog = keyboard.catalog
        warning = nil
    }

    func synchronizeFocus() {
        guard started else { return }
        let focus = keyboard.focus
        if case .loginWindow = focus { return suspend() }
        guard case let .application(identity, pid) = focus else { return }
        if lastPID == pid, memory.active?.id == identity.id {
            if let choice = deferredChoice {
                deferredChoice = nil
                apply(choice)
            }
            return
        }
        cancelPending()
        lastPID = pid
        let requested = memory.enter(identity, current: keyboard.isSecure ? nil : keyboard.current)
        apply(requested)
    }

    @objc func inputChanged() {
        // A notification carries no app ID. Never attribute a change to the
        // previous app while the workspace is moving focus to a different PID.
        guard started, memory.preferences.enabled, !panelVisible,
              !keyboard.isSecure, pending == nil,
              case let .application(app, pid) = keyboard.focus, pid == lastPID else { return }
        let current = keyboard.current
        memory.inputChanged(to: current, in: app.id)
        warning = nil
    }

    private func cancelPending() {
        pending?.cancel()
        pending = nil
        deferredChoice = nil
        warning = nil
    }

    private func apply(_ requested: InputSource?) {
        cancelPending()
        guard let requested, memory.preferences.enabled, !keyboard.isSecure else { return }
        guard let target = catalog.resolve(requested) else { return }
        guard let pid = lastPID, keyboard.focus.pid == pid else {
            // A popover can briefly make AutoSwitch key. Do not change the
            // keyboard of an unrelated app while editing a saved preference.
            deferredChoice = requested
            return
        }
        if keyboard.current == target {
            memory.didSelect(target)
            return
        }
        if keyboard.select(target), keyboard.current == target {
            memory.didSelect(target)
            return
        }

        // Some IMEs finish activating asynchronously. Retry only when the
        // first call has not taken effect, once, and only in this same app.
        let retry = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.pending = nil
            guard self.keyboard.focus.pid == pid, !self.keyboard.isSecure,
                  self.memory.preferences.enabled,
                  self.catalog.sources.contains(target) else { return }
            if self.keyboard.current == target || self.keyboard.select(target) {
                self.memory.didSelect(target)
            } else {
                self.warning = "当前无法切换到\(target.language.label)，已保留设置。"
            }
        }
        pending = retry
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(120), execute: retry)
    }

    func choose(_ language: Language, for id: String) {
        guard let source = catalog.preferred(language) else { return }
        if let requested = memory.choose(source, for: id) { apply(requested) }
    }

    func toggleLock(_ id: String) {
        memory.toggleLock(id)
    }

    func forget(_ id: String) {
        if memory.active?.id == id { cancelPending() }
        memory.forget(id)
    }

    func setEnabled(_ enabled: Bool) {
        let requested = memory.setEnabled(enabled, current: keyboard.isSecure ? nil : keyboard.current)
        apply(requested)
    }

    func panelDidClose() {
        panelVisible = false
        appActivated()
    }
}
