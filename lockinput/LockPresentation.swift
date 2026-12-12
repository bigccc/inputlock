import AppKit

/// Use the same description in the popover, menu, tooltip and VoiceOver label.
struct LockPresentation {
    let title: String
    let subtitle: String
    let symbol: String
    let actionTitle: String
    let actionEnabled: Bool
    let detail: String?
    let canRetry: Bool
    var isWarning: Bool { canRetry }
    private let currentName: String

    var accessibilityText: String {
        [title, subtitle, detail].compactMap { $0 }.joined(separator: " · ")
    }

    init(_ manager: InputMethodManager, language: LanguageManager) {
        let target = manager.lockedInputSource?.name ?? ""
        currentName = manager.currentSource?.name ?? ""
        let current = currentName.isEmpty ? "status.unknown".localized(with: language) : currentName
        let status = manager.status
        let hasTarget = manager.isLocked

        var icon = "lock.open"
        var note: String?
        var retry = false
        var action = hasTarget ? "button.unlock" : "button.lock"
        switch status {
        case .unlocked:
            title = "status.unlocked".localized(with: language)
        case .restoring, .selecting:
            title = (status == .restoring ? "status.restoring" : "status.selecting").localized(with: language)
            icon = "clock"
            action = "button.cancel"
        case .restoreUnavailable:
            title = "status.unlocked".localized(with: language)
            note = "status.restoreUnavailable".localized(with: language)
            action = "button.forget"
            retry = true
        case .locked, .temporaryASCII:
            title = "status.lockedTarget".localized(with: language, target)
            icon = status == .locked ? "lock.fill" : "capslock.fill"
        case .correcting:
            title = "status.correcting".localized(with: language, target)
            icon = "arrow.triangle.2.circlepath"
        case .paused(let reason):
            title = "status.paused".localized(with: language, target)
            icon = "pause.circle.fill"
            switch reason {
            case .manual:
                break
            case .until(let deadline):
                let time = deadline.formatted(date: .omitted, time: .shortened)
                note = "status.resumeTime".localized(with: language, time)
            case .application(let application):
                note = "status.resumeApp".localized(with: language, application.name)
            }
        case .secureInput:
            title = "status.paused".localized(with: language, target)
            note = "status.secureInput".localized(with: language)
            icon = "shield"
        case .blocked, .unavailable:
            title = "status.paused".localized(with: language, target)
            note = (status == .blocked ? "status.blocked" : "status.missing").localized(with: language)
            retry = true
        }

        if let failed = manager.selectionFailure {
            note = "status.switchFailed".localized(with: language, failed.name)
            retry = true
        }
        actionTitle = action.localized(with: language)
        actionEnabled = status != .unlocked || manager.currentSource != nil
        let currentKey = status == .temporaryASCII ? "status.temporaryASCII" : "status.current"
        subtitle = currentKey.localized(with: language, current)
        detail = note
        canRetry = retry
        symbol = retry ? "exclamationmark.triangle.fill" : icon
    }

    func apply(to button: NSButton, showName: Bool) {
        let shortName = currentName.count > 9 ? String(currentName.prefix(8)) + "…" : currentName
        button.title = showName ? shortName : ""
        button.imagePosition = button.title.isEmpty ? .imageOnly : .imageLeading
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: accessibilityText)
        button.toolTip = accessibilityText
        button.setAccessibilityLabel("LockInput · " + accessibilityText)
    }
}
