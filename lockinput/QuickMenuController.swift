import AppKit

/// Keep the one-time app choice tied to the application named when the menu opened.
enum PauseChoice: Hashable {
    case manual
    case fiveMinutes
    case fifteenMinutes
    case application(ForegroundApplication)

    static func choices(for manager: InputMethodManager) -> [PauseChoice] {
        var choices: [PauseChoice] = [.manual, .fiveMinutes, .fifteenMinutes]
        if let app = manager.foregroundApplication { choices.append(.application(app)) }
        return choices
    }

    func title(with language: LanguageManager) -> String {
        switch self {
        case .manual: return "pause.manual".localized(with: language)
        case .fiveMinutes: return "pause.five".localized(with: language)
        case .fifteenMinutes: return "pause.fifteen".localized(with: language)
        case .application(let app): return "pause.application".localized(with: language, app.name)
        }
    }

    func perform(on manager: InputMethodManager) {
        switch self {
        case .manual: manager.pause()
        case .fiveMinutes: manager.pause(minutes: 5)
        case .fifteenMinutes: manager.pause(minutes: 15)
        case .application(let app):
            guard app == manager.foregroundApplication else { return }
            manager.pauseInCurrentApplication()
        }
    }
}

final class QuickMenuController: NSObject {
    private let manager: InputMethodManager
    private let language: LanguageManager

    init(manager: InputMethodManager, language: LanguageManager) {
        self.manager = manager
        self.language = language
    }

    func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        @discardableResult
        func add(_ title: String, _ action: Selector) -> NSMenuItem {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
            return item
        }

        let state = LockPresentation(manager, language: language)
        // Native menus can outlive a pending restore or a keyboard shortcut.
        // Dispatch the action shown when the user opened the menu.
        switch manager.status {
        case .unlocked:
            let title = "menu.lockCurrent".localized(with: language)
            add(title, #selector(lockCurrent)).isEnabled = state.actionEnabled
        case .restoring, .restoreUnavailable, .selecting:
            add(state.actionTitle, #selector(cancel(_:))).representedObject = manager.status
        default:
            let title = "menu.unlock".localized(with: language)
            add(title, #selector(unlock(_:))).representedObject = manager.lockedInputSourceID
        }

        if state.canRetry {
            add("button.retry".localized(with: language), #selector(retry))
        }
        if manager.canPause {
            menu.addItem(.separator())
            if manager.isPaused {
                add("pause.resume".localized(with: language), #selector(resume))
            } else {
                for option in PauseChoice.choices(for: manager) {
                    add(option.title(with: language), #selector(pause(_:))).representedObject = option
                }
            }
        }

        menu.addItem(.separator())
        let quit = "menu.quit".localized(with: language)
        menu.addItem(withTitle: quit, action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q").target =
            NSApp
        return menu
    }

    @objc private func lockCurrent() {
        guard manager.status == .unlocked else { return }
        manager.toggle()
    }

    @objc private func cancel(_ sender: NSMenuItem) {
        guard sender.representedObject as? InputLockStatus == manager.status else { return }
        manager.toggle()
    }

    @objc private func unlock(_ sender: NSMenuItem) {
        guard let targetID = sender.representedObject as? String,
            targetID == manager.lockedInputSourceID
        else { return }
        manager.unlock()
    }

    @objc private func resume() { manager.resume() }

    @objc private func retry() {
        guard LockPresentation(manager, language: language).canRetry else { return }
        manager.retry()
    }

    @objc private func pause(_ sender: NSMenuItem) {
        (sender.representedObject as? PauseChoice)?.perform(on: manager)
    }
}
