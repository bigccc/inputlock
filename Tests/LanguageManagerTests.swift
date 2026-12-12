import XCTest

@testable import lockinput

@MainActor
final class LanguageManagerTests: XCTestCase {
    func testSystemMatchesRegionsAndUsesNextSupportedLanguage() {
        let suite = "LanguageTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let cases = [
            (["zh-Hans-CN"], "已锁定"),
            (["ja-JP"], "ロック中"),
            (["fr-CA"], "Verrouillé"),
            (["de-CH"], "Gesperrt"),
            (["es-MX", "fr-FR"], "Verrouillé"),
            (["es-MX"], "Locked"),
        ]
        for (preferences, expected) in cases {
            let manager = LanguageManager(defaults: defaults) { preferences }
            XCTAssertEqual("status.locked".localized(with: manager), expected, preferences.description)
        }
    }

    func testLanguagePickerAndUIUseSavedLanguageAndCanReturnToSystem() {
        let suite = "LanguageTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let manager = LanguageManager(defaults: defaults) { ["de-DE"] }
        manager.currentLanguage = .chinese
        XCTAssertEqual(AppLanguage.system.displayName(with: manager), "跟随系统")
        XCTAssertEqual("button.lock".localized(with: manager), "锁定")
        let reopened = LanguageManager(defaults: defaults) { ["de-DE"] }
        XCTAssertEqual(reopened.currentLanguage, .chinese)
        reopened.currentLanguage = .system
        XCTAssertEqual("button.lock".localized(with: reopened), "Sperren")
        XCTAssertEqual(AppLanguage.system.displayName(with: reopened), "Systemstandard")
    }

    func testEveryTranslationHasTheEnglishKeysAndFormatSpecifiers() throws {
        func translations(_ language: AppLanguage) throws -> [String: String] {
            let url = try XCTUnwrap(Bundle.main.url(forResource: language.rawValue, withExtension: "lproj"))
            let data = try Data(contentsOf: url.appendingPathComponent("Localizable.strings"))
            return try XCTUnwrap(
                PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String])
        }

        let english = try translations(.english)
        for language in AppLanguage.allCases where language != .system {
            let localized = try translations(language)
            XCTAssertEqual(Set(localized.keys), Set(english.keys), language.rawValue)
            for (key, value) in localized {
                XCTAssertFalse(value.isEmpty, "\(language) \(key)")
                XCTAssertEqual(
                    value.components(separatedBy: "%@").count, english[key]?.components(separatedBy: "%@").count,
                    "\(language) \(key)")
            }
        }
    }
}
