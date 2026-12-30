import XCTest

@MainActor
private final class TestInputSystem: InputSystem {
    static let zh = InputSource(id: "pinyin", language: .chinese)
    static let en = InputSource(id: "abc", language: .english)
    var focus: Focus = .transient
    var isSecure = false
    var current: InputSource? = zh
    var catalog = SourceCatalog(sources: [zh, en])
    var failuresRemaining = 0
    var requests = [InputSource]()

    func reload() {}
    func select(_ source: InputSource) -> Bool {
        requests.append(source)
        if failuresRemaining > 0 {
            failuresRemaining -= 1
            return false
        }
        current = source
        return true
    }
}

final class SwitchControllerTests: XCTestCase {
    private let chat = AppIdentity(id: "test.chat", name: "聊天")
    private let code = AppIdentity(id: "test.code", name: "编辑器")

    @MainActor
    private func runScenario(_ scenario: @MainActor (SwitchController, TestInputSystem) async throws -> Void) async throws {
        let suite = "local.autoswitch.controller.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let keyboard = TestInputSystem()
        keyboard.focus = .application(chat, 1)
        let controller = SwitchController(store: PreferenceStore(defaults: defaults), system: keyboard)
        controller.start()
        defer { controller.stop() }
        try await scenario(controller, keyboard)
        XCTAssertEqual(PreferenceStore(defaults: defaults).load(), controller.memory.preferences)
    }

    @MainActor
    func testLockScreenDoesNotLearnSystemKeyboardAndSamePIDRestores() async throws {
        try await runScenario { controller, keyboard in
            keyboard.focus = .loginWindow
            keyboard.current = TestInputSystem.en
            controller.inputChanged()
            controller.synchronizeFocus()
            controller.inputChanged()
            XCTAssertNil(controller.memory.active)
            XCTAssertTrue(keyboard.requests.isEmpty)
            keyboard.focus = .application(self.chat, 1)
            controller.synchronizeFocus()
            XCTAssertEqual(keyboard.requests, [TestInputSystem.zh])
            XCTAssertEqual(controller.memory.sortedRules.count, 1)
        }
    }

    @MainActor
    func testSecureEntryAndTransientPanelsDoNotOverwriteRule() async throws {
        try await runScenario { controller, keyboard in
            keyboard.current = TestInputSystem.en
            keyboard.isSecure = true
            controller.inputChanged()
            XCTAssertEqual(controller.memory.sortedRules.first?.source, TestInputSystem.zh)
            keyboard.isSecure = false
            keyboard.focus = .transient
            controller.synchronizeFocus()
            controller.inputChanged()
            XCTAssertEqual(controller.memory.sortedRules.first?.source, TestInputSystem.zh)
            controller.choose(.chinese, for: self.chat.id)
            XCTAssertTrue(keyboard.requests.isEmpty)
            keyboard.focus = .application(self.chat, 1)
            controller.synchronizeFocus()
            XCTAssertEqual(keyboard.requests, [TestInputSystem.zh])
        }
    }

    @MainActor
    func testPanelSelectionAndLockFollowDifferentApps() async throws {
        try await runScenario { controller, keyboard in
            keyboard.focus = .application(self.code, 2)
            controller.synchronizeFocus()
            controller.panelVisible = true
            controller.choose(.english, for: self.chat.id)
            controller.toggleLock(self.chat.id)
            XCTAssertTrue(keyboard.requests.isEmpty)
            controller.panelDidClose()
            keyboard.focus = .application(self.chat, 1)
            controller.synchronizeFocus()
            XCTAssertEqual(keyboard.current, TestInputSystem.en)
            keyboard.current = TestInputSystem.zh
            controller.inputChanged()
            keyboard.focus = .application(self.code, 2)
            controller.synchronizeFocus()
            keyboard.focus = .application(self.chat, 3)
            controller.synchronizeFocus()
            XCTAssertEqual(keyboard.current, TestInputSystem.en)
            controller.toggleLock(self.chat.id)
            keyboard.current = TestInputSystem.zh
            controller.inputChanged()
            XCTAssertEqual(controller.memory.sortedRules.first?.source, TestInputSystem.zh)
        }
    }

    @MainActor
    func testDelayedRetryCannotSwitchNewlyFocusedApp() async throws {
        try await runScenario { controller, keyboard in
            keyboard.failuresRemaining = 1
            controller.choose(.english, for: self.chat.id)
            keyboard.focus = .application(self.code, 2)
            controller.synchronizeFocus()
            try await Task.sleep(nanoseconds: 220_000_000)
            XCTAssertEqual(keyboard.requests, [TestInputSystem.en])
            XCTAssertEqual(keyboard.current, TestInputSystem.zh)
            XCTAssertEqual(controller.memory.active?.id, self.code.id)
        }
    }

    @MainActor
    func testFailedSelectRetriesOnceAndKeepsPreference() async throws {
        try await runScenario { controller, keyboard in
            keyboard.failuresRemaining = 3
            controller.choose(.english, for: self.chat.id)
            try await Task.sleep(nanoseconds: 260_000_000)
            XCTAssertEqual(keyboard.requests, [TestInputSystem.en, TestInputSystem.en])
            XCTAssertNotNil(controller.warning)
            XCTAssertEqual(controller.memory.preferences.rules[self.chat.id]?.source, TestInputSystem.en)
            XCTAssertEqual(keyboard.current, TestInputSystem.zh)
        }
    }

    @MainActor
    func testMissingInputSourceDoesNotEraseRule() async throws {
        try await runScenario { controller, keyboard in
            keyboard.catalog = SourceCatalog(sources: [TestInputSystem.en])
            controller.reloadSources()
            keyboard.current = TestInputSystem.en
            keyboard.focus = .application(self.code, 2)
            controller.synchronizeFocus()
            keyboard.focus = .application(self.chat, 1)
            controller.synchronizeFocus()
            controller.inputChanged()
            XCTAssertTrue(keyboard.requests.isEmpty)
            XCTAssertEqual(controller.memory.preferences.rules[self.chat.id]?.source, TestInputSystem.zh)
        }
    }
}
