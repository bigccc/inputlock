import Foundation

@testable import lockinput

extension KeyboardInputSource {
    static let abc = KeyboardInputSource(id: "abc", name: "ABC", isKeyboardLayout: true, isASCIICapable: true)
    static let pinyin = KeyboardInputSource(
        id: "pinyin", name: "拼音", isKeyboardLayout: false, isASCIICapable: false)
    static let japanese = KeyboardInputSource(
        id: "jp", name: "日本語", isKeyboardLayout: false, isASCIICapable: false)
}

@MainActor
final class FakeInputSourceClient: InputSourceClient {
    enum Selection {
        case accept, reject, delay
    }

    var sources: [KeyboardInputSource] = [.abc, .pinyin, .japanese]
    var current: KeyboardInputSource? = .abc
    var isCapsLockEnabled = false
    var isSecureInputEnabled = false
    var selection = Selection.accept
    private(set) var selections: [String] = []
    private(set) var listQueries = 0
    private(set) var currentQueries = 0

    func availableSources() -> [KeyboardInputSource] {
        listQueries += 1
        return sources
    }

    func currentSource() -> KeyboardInputSource? {
        currentQueries += 1
        return current
    }

    func selectSource(id: String) -> Bool {
        selections.append(id)
        guard let source = sources.first(where: { $0.id == id }) else { return false }
        switch selection {
        case .accept: current = source
        case .reject: return false
        case .delay: break
        }
        return true
    }
}

@MainActor
final class LockFixture {
    let client = FakeInputSourceClient()
    let clock = TestLockScheduler()
    let preferences: StartupLockPreferences
    let manager: InputMethodManager
    private let suite = "LockInputTests.\(UUID().uuidString)"
    let defaults: UserDefaults

    init(savedID: String? = nil, configure: (FakeInputSourceClient) -> Void = { _ in }) {
        defaults = UserDefaults(suiteName: suite)!
        preferences = StartupLockPreferences(defaults: defaults)
        if let savedID { preferences.saveLockedInputSourceID(savedID) }
        configure(client)
        manager = InputMethodManager(startupLockPreferences: preferences, client: client, scheduler: clock)
    }

    deinit {
        defaults.removePersistentDomain(forName: suite)
    }

    func change(to source: KeyboardInputSource) {
        client.current = source
        manager.handleInputSourceChange()
    }
}
