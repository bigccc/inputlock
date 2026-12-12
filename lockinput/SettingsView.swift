import SwiftUI

struct SettingsView: View {
    @ObservedObject var manager: InputMethodManager
    @ObservedObject var language: LanguageManager
    @ObservedObject var login: LoginItemManager
    @ObservedObject var shortcuts: GlobalShortcuts
    let close: () -> Void

    @AppStorage("showInputSourceName") private var showInputSourceName = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button(action: close) {
                    Image(systemName: "chevron.left")
                        .frame(width: 16)
                }
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel("settings.back".localized(with: language))
                .accessibilityIdentifier("settings-back")
                Text("settings.title".localized(with: language))
                    .font(.headline)
                Spacer()
                if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
                {
                    Text("LockInput \(version)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            Divider()
            Picker("settings.language".localized(with: language), selection: $language.currentLanguage) {
                ForEach(AppLanguage.allCases) { option in
                    Text(option.displayName(with: language)).tag(option)
                }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("language")

            Toggle("settings.showCurrent".localized(with: language), isOn: $showInputSourceName)
            Toggle(
                "settings.restoreLockOnLaunch".localized(with: language),
                isOn: Binding(
                    get: { manager.isRestoreOnLaunchEnabled },
                    set: { manager.setRestoreOnLaunchEnabled($0) }
                )
            )
            .accessibilityIdentifier("restore-on-launch")
            loginSettings
            Divider()
            Text("settings.shortcuts".localized(with: language))
                .font(.headline)
            ForEach(GlobalShortcut.allCases) { shortcut in
                HStack {
                    Toggle(
                        shortcut.labelKey.localized(with: language),
                        isOn: Binding(
                            get: { shortcuts.isEnabled(shortcut) },
                            set: { shortcuts.setEnabled($0, for: shortcut) }
                        )
                    )
                    .accessibilityIdentifier("shortcut-\(shortcut.rawValue)")
                    Spacer()
                    Text(shortcut.displayKeys)
                        .foregroundColor(.secondary)
                        .fixedSize()
                }
                if shortcuts.failures.contains(shortcut) {
                    Text("shortcut.failed".localized(with: language, shortcut.displayKeys))
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .toggleStyle(.checkbox)
        .padding(16)
        .onAppear { login.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            login.refresh()
        }
    }

    @ViewBuilder
    private var loginSettings: some View {
        if login.status != .unsupported {
            Toggle(
                "settings.launchAtLogin".localized(with: language),
                isOn: Binding(
                    get: { login.status == .enabled },
                    set: { login.setEnabled($0) }
                )
            )
            .disabled(login.status == .requiresApproval || login.status == .unavailable)
            .accessibilityIdentifier("login-item")

            if login.status == .requiresApproval || login.status == .unavailable || login.didFail {
                let message = login.status == .requiresApproval ? "login.approval" : "login.failed"
                Text(message.localized(with: language))
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                Button("login.settings".localized(with: language)) { login.openSettings() }
                    .buttonStyle(.link)
            }
        }
    }
}
