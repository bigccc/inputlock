import Combine
import SwiftUI

@main
struct LockInputApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var inputMonitor: InputSourceMonitor?
    private lazy var inputManager = InputMethodManager.shared
    private let languageManager = LanguageManager.shared
    private lazy var login = LoginItemManager()
    private lazy var quickMenu = QuickMenuController(manager: inputManager, language: languageManager)
    private lazy var shortcuts = GlobalShortcuts { [weak self] shortcut in
        switch shortcut {
        case .toggleLock:
            self?.inputManager.toggle()
        case .togglePause:
            self?.inputManager.togglePause()
        }
    }
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hosted tests use their own simulated sources and must not restore a real user's lock.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        NSApp.setActivationPolicy(.accessory)
        inputMonitor = InputSourceMonitor(manager: inputManager)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(
            rootView: ContentView(
                inputManager: inputManager, languageManager: languageManager,
                login: login, shortcuts: shortcuts
            ))
        setupStatusBar()
    }

    private func setupStatusBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(togglePopover)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        updateStatusBar()
        inputManager.objectWillChange
            .merge(with: languageManager.objectWillChange)
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.updateStatusBar() }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(
            for: UserDefaults.didChangeNotification, object: UserDefaults.standard
        )
        .receive(on: RunLoop.main)
        .sink { [weak self] _ in self?.updateStatusBar() }
        .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSLocale.currentLocaleDidChangeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.languageManager.applyLanguage() }
            .store(in: &cancellables)
    }

    private func updateStatusBar() {
        guard let button = statusItem.button else { return }
        let state = LockPresentation(inputManager, language: languageManager)
        state.apply(to: button, showName: UserDefaults.standard.bool(forKey: "showInputSourceName"))
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem.button else { return }
        let event = NSApp.currentEvent
        let contextClick =
            event?.type == .rightMouseUp
            || (event?.type == .leftMouseUp && event?.modifierFlags.contains(.control) == true)
        if popover.isShown {
            popover.performClose(sender)
            if !contextClick { return }
        }

        inputMonitor?.updateForegroundApplication()
        inputManager.availableInputSourcesDidChange()
        if contextClick {
            statusItem.menu = quickMenu.makeMenu()
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
