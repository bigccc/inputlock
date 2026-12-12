import AppKit
import XCTest

@testable import lockinput

@MainActor
final class LockPresentationTests: XCTestCase {
    func testTemporaryEnglishSeparatesTargetFromActiveSource() {
        let fixture = LockFixture()
        let language = LanguageManager.shared
        fixture.manager.lockInputSource(.pinyin)
        fixture.client.isCapsLockEnabled = true
        fixture.change(to: .abc)
        let state = LockPresentation(fixture.manager, language: language)
        XCTAssertTrue(state.title.contains("拼音"))
        XCTAssertFalse(state.title.contains("ABC"))
        XCTAssertTrue(state.subtitle.contains("ABC"))
        XCTAssertEqual(state.subtitle, "status.temporaryASCII".localized(with: language, "ABC"))
        XCTAssertTrue(state.accessibilityText.contains("ABC"))
        XCTAssertTrue(state.accessibilityText.contains("拼音"))
        XCTAssertNotNil(NSImage(systemSymbolName: state.symbol, accessibilityDescription: nil))
    }

    func testSelectionFailureNeverClaimsTheFailedSourceIsLocked() {
        let fixture = LockFixture()
        fixture.client.selection = .reject
        fixture.manager.lockInputSource(.pinyin)
        let state = LockPresentation(fixture.manager, language: .shared)
        XCTAssertEqual(state.title, "status.unlocked".localized(with: .shared))
        XCTAssertTrue(state.subtitle.contains("ABC"))
        XCTAssertTrue(state.detail?.contains("拼音") == true)
        XCTAssertTrue(state.canRetry)
        XCTAssertTrue(state.isWarning)
    }

    func testPausedApplicationNameIsInterpolatedLiterally() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        let name = "Editor 100% %@"
        fixture.manager.applicationDidActivate(.init(processID: 111, name: name))
        fixture.manager.pauseInCurrentApplication()
        let state = LockPresentation(fixture.manager, language: .shared)
        XCTAssertTrue(state.detail?.contains(name) == true)
        XCTAssertTrue(state.accessibilityText.contains(name))
        XCTAssertFalse(state.isWarning)
    }

    func testCancellationDuringASlowSwitchPreservesPreviouslyConfirmedTarget() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.client.selection = .delay
        fixture.manager.lockInputSource(.japanese)
        let state = LockPresentation(fixture.manager, language: .shared)
        XCTAssertEqual(state.actionTitle, "button.cancel".localized(with: .shared))
        fixture.manager.toggle()
        fixture.clock.advance(2)
        XCTAssertEqual(fixture.manager.lockedInputSource, .pinyin)
        XCTAssertEqual(fixture.preferences.restoreCandidateInputSourceID, "pinyin")
    }

    func testMenuBarShowsActualSourceWhileTooltipAndVoiceOverDescribeLock() {
        let fixture = LockFixture()
        fixture.manager.lockInputSource(.pinyin)
        fixture.client.isCapsLockEnabled = true
        fixture.change(to: .abc)
        let button = NSButton()
        let presentation = LockPresentation(fixture.manager, language: .shared)
        presentation.apply(to: button, showName: true)
        XCTAssertEqual(button.title, "ABC")
        XCTAssertEqual(button.imagePosition, .imageLeading)
        XCTAssertNotNil(button.image)
        XCTAssertTrue(button.toolTip?.contains("拼音") == true)
        XCTAssertTrue(button.accessibilityLabel()?.contains("ABC") == true)
        XCTAssertTrue(button.accessibilityLabel()?.contains("拼音") == true)
        presentation.apply(to: button, showName: false)
        XCTAssertEqual(button.title, "")
        XCTAssertEqual(button.imagePosition, .imageOnly)
    }

    func testLongSourceNameHasCompactMenuBarLabelAndFullTooltip() {
        let fixture = LockFixture()
        let longSource = KeyboardInputSource(
            id: "long", name: "日本語 – ローマ字入力", isKeyboardLayout: false, isASCIICapable: false
        )
        fixture.client.sources.append(longSource)
        fixture.manager.availableInputSourcesDidChange()
        fixture.change(to: longSource)
        let button = NSButton()
        LockPresentation(fixture.manager, language: .shared).apply(to: button, showName: true)
        XCTAssertLessThanOrEqual(button.title.count, 9)
        XCTAssertTrue(button.title.hasSuffix("…"))
        XCTAssertTrue(button.toolTip?.contains(longSource.name) == true)
    }

    func testWarningsAndPausesHaveDifferentStatusIcons() {
        let fixture = LockFixture()
        let manager = fixture.manager
        let button = NSButton()
        var symbols = Set<String>()
        let record = {
            let state = LockPresentation(manager, language: .shared)
            state.apply(to: button, showName: false)
            XCTAssertNotNil(button.image)
            symbols.insert(state.symbol)
        }
        record()
        manager.lockInputSource(.pinyin)
        record()
        manager.pause()
        record()
        manager.resume()
        fixture.client.sources = [.abc]
        manager.availableInputSourcesDidChange()
        record()
        XCTAssertEqual(symbols.count, 4)
    }
}
