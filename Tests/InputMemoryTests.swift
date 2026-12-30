import XCTest

final class InputMemoryTests: XCTestCase {
    private let pinyin = InputSource(id: "com.apple.inputmethod.SCIM.ITABC", language: .chinese)
    private let abc = InputSource(id: "com.apple.keylayout.ABC", language: .english)
    private let usa = InputSource(id: "com.apple.keylayout.US", language: .english)
    private let chat = AppIdentity(id: "test.chat", name: "聊天")
    private let code = AppIdentity(id: "test.code", name: "编辑器")
    private let browser = AppIdentity(id: "test.web", name: "浏览器")
    private var memory = InputMemory()

    func testFirstVisitDoesNotSwitchAndSubsequentVisitsRestore() {
        XCTAssertNil(memory.enter(chat, current: pinyin))
        XCTAssertNil(memory.enter(code, current: pinyin))
        memory.inputChanged(to: abc, in: code.id)
        XCTAssertEqual(memory.enter(chat, current: abc), pinyin)
        memory.didSelect(pinyin)
        XCTAssertEqual(memory.enter(code, current: pinyin), abc)
        XCTAssertEqual(memory.preferences.rules.count, 2)
    }

    func testEveryManualChangeSupersedesTheLastOne() {
        _ = memory.enter(chat, current: abc)
        for source in [pinyin, abc, pinyin] {
            memory.inputChanged(to: source, in: chat.id)
            XCTAssertEqual(memory.preferences.rules[chat.id]?.source, source)
        }
        _ = memory.enter(browser, current: abc)
        XCTAssertEqual(memory.enter(chat, current: abc), pinyin)
    }

    func testEditingInactiveAppDoesNotAffectForeground() {
        _ = memory.enter(chat, current: abc)
        _ = memory.enter(code, current: abc)
        XCTAssertNil(memory.choose(pinyin, for: chat.id))
        XCTAssertEqual(memory.preferences.rules[code.id]?.source, abc)
        XCTAssertEqual(memory.enter(chat, current: abc), pinyin)
    }

    func testEditingCurrentAppAppliesNowAndSurvivesNextVisit() {
        _ = memory.enter(code, current: pinyin)
        XCTAssertEqual(memory.choose(abc, for: code.id), abc)
        memory.didSelect(abc)
        memory.inputChanged(to: abc, in: code.id)
        _ = memory.enter(browser, current: pinyin)
        XCTAssertEqual(memory.enter(code, current: pinyin), abc)
    }

    func testLockAllowsTemporaryChangesWithoutReplacingRule() {
        _ = memory.enter(chat, current: pinyin)
        memory.toggleLock(chat.id)
        memory.inputChanged(to: abc, in: chat.id)
        XCTAssertNil(memory.choose(abc, for: chat.id))
        _ = memory.enter(browser, current: abc)
        XCTAssertEqual(memory.enter(chat, current: abc), pinyin)
        memory.didSelect(pinyin)
        XCTAssertEqual(memory.preferences.rules[chat.id]?.locked, true)
        memory.toggleLock(chat.id)
        memory.inputChanged(to: abc, in: chat.id)
        XCTAssertEqual(memory.enter(chat, current: pinyin), abc)
    }

    func testLateNotificationFromPreviousAppCannotOverwriteRule() {
        _ = memory.enter(code, current: abc)
        _ = memory.enter(chat, current: pinyin)
        memory.inputChanged(to: abc, in: code.id)
        memory.inputChanged(to: pinyin, in: code.id)
        XCTAssertEqual(memory.preferences.rules[code.id]?.source, abc)
        XCTAssertEqual(memory.preferences.rules[chat.id]?.source, pinyin)
    }

    func testDoesNotGuessWhenKeyboardIsUnknown() {
        XCTAssertNil(memory.enter(chat, current: nil))
        XCTAssertNil(memory.preferences.rules[chat.id])
        memory.inputChanged(to: abc, in: chat.id)
        memory.inputChanged(to: nil, in: chat.id)
        XCTAssertEqual(memory.preferences.rules[chat.id]?.source, abc)
    }

    func testPauseSkipsLearningButPermitsMenuEdits() {
        _ = memory.enter(chat, current: pinyin)
        XCTAssertNil(memory.setEnabled(false, current: pinyin))
        memory.inputChanged(to: abc, in: chat.id)
        XCTAssertEqual(memory.preferences.rules[chat.id]?.source, pinyin)
        XCTAssertNil(memory.enter(browser, current: abc))
        XCTAssertNil(memory.preferences.rules[browser.id])
        XCTAssertNil(memory.enter(chat, current: abc))
        XCTAssertNil(memory.choose(abc, for: chat.id))
        XCTAssertEqual(memory.setEnabled(true, current: pinyin), abc)
    }

    func testStableBundleIdentitySurvivesRenamesAndSimilarDisplayNames() {
        _ = memory.enter(code, current: abc)
        memory.toggleLock(code.id)
        let other = AppIdentity(id: "test.other", name: code.name)
        XCTAssertNil(memory.enter(other, current: pinyin))
        let renamed = AppIdentity(id: code.id, name: "Editor")
        XCTAssertEqual(memory.enter(renamed, current: pinyin), abc)
        XCTAssertEqual(memory.sortedRules.first?.app, renamed)
        XCTAssertEqual(memory.sortedRules.first?.locked, true)
        XCTAssertEqual(memory.sortedRules.last?.app, other)
    }

    func testForgetReLearnsOnNextVisit() {
        _ = memory.enter(chat, current: abc)
        memory.forget(chat.id)
        XCTAssertNil(memory.choose(pinyin, for: chat.id))
        XCTAssertTrue(memory.sortedRules.isEmpty)
        XCTAssertNil(memory.enter(chat, current: pinyin))
        XCTAssertEqual(memory.preferences.rules[chat.id]?.source, pinyin)
    }

    func testSourceIdentificationAndExactLayoutPriority() {
        XCTAssertEqual(InputSource(id: abc.id, primaryLanguage: nil), abc)
        XCTAssertEqual(InputSource(id: "pinyin", primaryLanguage: "zh-Hans")?.language, .chinese)
        XCTAssertEqual(InputSource(id: "traditional", primaryLanguage: "zh_Hant")?.language, .chinese)
        XCTAssertEqual(InputSource(id: "us", primaryLanguage: "en-US")?.language, .english)
        XCTAssertNil(InputSource(id: "unknown", primaryLanguage: "fr"))
        let catalog = SourceCatalog(sources: [usa, abc, pinyin])
        XCTAssertEqual(catalog.preferred(.english), abc)
        XCTAssertEqual(catalog.resolve(usa), usa)
        XCTAssertEqual(SourceCatalog(sources: [usa]).resolve(abc), usa)
        XCTAssertNil(SourceCatalog(sources: [abc]).resolve(pinyin))
    }

    func testAutomaticallyChosenFallbackDoesNotReplaceOriginal() {
        _ = memory.enter(code, current: usa)
        _ = memory.enter(chat, current: pinyin)
        XCTAssertEqual(memory.enter(code, current: pinyin), usa)
        memory.didSelect(abc)
        memory.inputChanged(to: abc, in: code.id)
        XCTAssertEqual(memory.preferences.rules[code.id]?.source, usa)
    }

    func testPersistenceRoundTripAndInvalidData() throws {
        let suite = "local.autoswitch.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = PreferenceStore(defaults: defaults)
        XCTAssertEqual(store.load(), Preferences())
        _ = memory.enter(chat, current: pinyin)
        memory.toggleLock(chat.id)
        _ = memory.enter(code, current: abc)
        _ = memory.setEnabled(false, current: abc)
        store.save(memory.preferences)
        let reloaded = InputMemory(preferences: PreferenceStore(defaults: defaults).load())
        XCTAssertEqual(reloaded.preferences, memory.preferences)
        XCTAssertNil(reloaded.active)
        defaults.set(Data([0, 1, 2]), forKey: "appInputRules.v1")
        XCTAssertEqual(store.load(), Preferences())
    }
}
