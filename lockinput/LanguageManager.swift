import Combine
import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case english = "en"
    case chinese = "zh-Hans"
    case french = "fr"
    case german = "de"
    case japanese = "ja"

    var id: String { rawValue }

    func displayName(with manager: LanguageManager) -> String {
        "language.\(rawValue)".localized(with: manager)
    }
}

final class LanguageManager: ObservableObject {
    static let shared = LanguageManager()

    private let defaults: UserDefaults
    private let preferredLanguages: () -> [String]
    private var bundle: Bundle = .main

    @Published var currentLanguage: AppLanguage {
        didSet {
            defaults.set(currentLanguage.rawValue, forKey: "selectedLanguage")
            applyLanguage()
        }
    }

    init(
        defaults: UserDefaults = .standard,
        preferredLanguages: @escaping () -> [String] = { Locale.preferredLanguages }
    ) {
        self.defaults = defaults
        self.preferredLanguages = preferredLanguages
        let stored = defaults.string(forKey: "selectedLanguage") ?? AppLanguage.system.rawValue
        currentLanguage = AppLanguage(rawValue: stored) ?? .system
        applyLanguage()
    }

    func applyLanguage() {
        let supported = AppLanguage.allCases.filter { $0 != .system }.map(\.rawValue)
        let preferences = currentLanguage == .system ? preferredLanguages() : [currentLanguage.rawValue]
        let matches = Bundle.preferredLocalizations(from: supported, forPreferences: preferences)
        for code in matches + [AppLanguage.english.rawValue] {
            if let url = Bundle.main.url(forResource: code, withExtension: "lproj"),
                let localized = Bundle(url: url)
            {
                if localized != bundle {
                    objectWillChange.send()
                    bundle = localized
                }
                return
            }
        }
    }

    func localizedString(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: nil, table: nil)
    }
}

extension String {
    func localized(with manager: LanguageManager, _ arguments: CVarArg...) -> String {
        let format = manager.localizedString(self)
        return arguments.isEmpty ? format : String(format: format, arguments: arguments)
    }
}
