import AppKit
import Carbon
import Combine

/// Owns AppKit/Carbon observers separately so the lock logic can also run in isolation.
final class InputSourceMonitor {
    private let manager: InputMethodManager
    private var observations = Set<AnyCancellable>()
    private var isSleeping = false
    private var isSessionInactive = false

    init(
        manager: InputMethodManager,
        distributed: NotificationCenter = DistributedNotificationCenter.default(),
        workspace: NotificationCenter = NSWorkspace.shared.notificationCenter,
        local: NotificationCenter = .default
    ) {
        self.manager = manager

        observe(distributed, .init(kTISNotifySelectedKeyboardInputSourceChanged as String)) { _ in
            manager.handleInputSourceChange()
        }
        observe(distributed, .init(kTISNotifyEnabledKeyboardInputSourcesChanged as String)) { _ in
            manager.availableInputSourcesDidChange()
        }
        observe(local, NSTextInputContext.keyboardSelectionDidChangeNotification) { _ in
            manager.handleInputSourceChange()
        }
        observe(workspace, NSWorkspace.didActivateApplicationNotification) { [weak self] notification in
            let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            self?.updateForegroundApplication(application)
        }
        observe(workspace, NSWorkspace.willSleepNotification) { [weak self] _ in
            self?.isSleeping = true
            manager.setSessionActive(false)
        }
        observe(workspace, NSWorkspace.didWakeNotification) { [weak self] _ in
            self?.isSleeping = false
            self?.resumeIfActive()
        }
        observe(workspace, NSWorkspace.sessionDidResignActiveNotification) { [weak self] _ in
            self?.isSessionInactive = true
            manager.setSessionActive(false)
        }
        observe(workspace, NSWorkspace.sessionDidBecomeActiveNotification) { [weak self] _ in
            self?.isSessionInactive = false
            self?.resumeIfActive()
        }
        updateForegroundApplication()
    }

    func updateForegroundApplication(_ app: NSRunningApplication? = NSWorkspace.shared.frontmostApplication) {
        guard let app, let name = app.localizedName else { return }
        manager.applicationDidActivate(ForegroundApplication(processID: app.processIdentifier, name: name))
    }

    private func resumeIfActive() {
        guard !isSleeping, !isSessionInactive else { return }
        updateForegroundApplication()
        manager.setSessionActive(true)
    }

    private func observe(
        _ center: NotificationCenter,
        _ name: Notification.Name,
        handler: @escaping (Notification) -> Void
    ) {
        let observer = center.addObserver(forName: name, object: nil, queue: .main, using: handler)
        observations.insert(AnyCancellable { center.removeObserver(observer) })
    }
}
