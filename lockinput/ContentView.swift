import Combine
import SwiftUI

struct ContentView: View {
    @ObservedObject var inputManager: InputMethodManager
    @ObservedObject var languageManager: LanguageManager
    let login: LoginItemManager
    let shortcuts: GlobalShortcuts

    @State private var showingSettings = false

    var body: some View {
        VStack(spacing: 0) {
            if showingSettings {
                SettingsView(
                    manager: inputManager, language: languageManager,
                    login: login, shortcuts: shortcuts, close: { showingSettings = false }
                )
            } else {
                header
                Divider()
                sourceList
                Divider()
                footer
            }
        }
        .frame(width: 336)
        .fixedSize(horizontal: false, vertical: true)
        .onDisappear { showingSettings = false }
    }

    private var header: some View {
        let presentation = LockPresentation(inputManager, language: languageManager)
        let tint: Color = presentation.isWarning ? .orange : (inputManager.status == .locked ? .green : .secondary)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: presentation.symbol)
                    .font(.system(size: 23, weight: .medium))
                    .foregroundColor(tint)
                    .frame(width: 28)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(presentation.title).font(.headline)
                    Text(presentation.subtitle)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)

                Button(presentation.actionTitle) { inputManager.toggle() }
                    .buttonStyle(.borderedProminent)
                    .fixedSize()
                    .disabled(!presentation.actionEnabled)
                    .accessibilityIdentifier("lock-toggle")
            }
            if let detail = presentation.detail {
                HStack(spacing: 8) {
                    Text(detail)
                        .font(.callout)
                        .foregroundColor(presentation.isWarning ? .primary : .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if presentation.canRetry {
                        Button("button.retry".localized(with: languageManager)) { inputManager.retry() }
                            .fixedSize()
                            .accessibilityIdentifier("retry")
                    }
                }
            }
        }
        .padding(16)
    }

    @ViewBuilder
    private var sourceList: some View {
        let sources = inputManager.availableInputSources
        if sources.isEmpty {
            Text("status.noSources".localized(with: languageManager))
                .foregroundColor(.secondary)
                .padding()
        } else {
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(sources) { source in
                        sourceRow(source)
                    }
                }
                .padding(8)
            }
            .frame(height: CGFloat(min(sources.count, 5)) * 34 + 14)
        }
    }

    private func sourceRow(_ source: KeyboardInputSource) -> some View {
        let selected = source.id == inputManager.currentSource?.id
        let target = source.id == inputManager.lockedInputSourceID
        let labels = [
            selected ? "source.current".localized(with: languageManager) : nil,
            target ? "source.target".localized(with: languageManager) : nil,
        ].compactMap { $0 }
        return Button {
            inputManager.lockInputSource(source)
        } label: {
            HStack(spacing: 9) {
                Image(systemName: target ? "lock.fill" : "keyboard")
                    .foregroundColor(target ? .accentColor : .secondary)
                    .frame(width: 20)
                Text(source.name).lineLimit(1)
                Spacer(minLength: 2)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundColor(.accentColor)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(selected ? Color.accentColor.opacity(0.12) : Color.clear)
            .cornerRadius(7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(source.name)
        .accessibilityValue(labels.joined(separator: " · "))
        .accessibilityHint("source.hint".localized(with: languageManager))
        .help("source.lock".localized(with: languageManager, source.name))
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if inputManager.isPaused && inputManager.canPause {
                Button {
                    inputManager.resume()
                } label: {
                    Label("pause.resume".localized(with: languageManager), systemImage: "play.fill")
                }
                .accessibilityIdentifier("resume")
            } else if inputManager.canPause {
                Menu {
                    ForEach(PauseChoice.choices(for: inputManager), id: \.self) { option in
                        Button(option.title(with: languageManager)) {
                            option.perform(on: inputManager)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Label("pause.menu".localized(with: languageManager), systemImage: "pause")
                        Image(systemName: "chevron.down").imageScale(.small)
                    }
                }
                .fixedSize()
                .accessibilityIdentifier("pause-menu")
            }
            Spacer(minLength: 0)
            Button {
                showingSettings = true
            } label: {
                Label("settings.title".localized(with: languageManager), systemImage: "gearshape")
            }
            .accessibilityIdentifier("settings")
            Button("button.quit".localized(with: languageManager)) { NSApp.terminate(nil) }
                .foregroundColor(.secondary)
        }
        .buttonStyle(.plain)
        .controlSize(.small)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

#if DEBUG && canImport(PreviewsMacros)
    /// Keep Xcode previews independent of the user's input source, login item and shortcuts.
    private final class PreviewServices: InputSourceClient, LoginItemService, ShortcutRegistering {
        let isCapsLockEnabled = false
        let isSecureInputEnabled = false
        var status = LoginItemStatus.disabled
        let sources = [
            KeyboardInputSource(id: "abc", name: "ABC", isKeyboardLayout: true, isASCIICapable: true),
            KeyboardInputSource(id: "pinyin", name: "拼音", isKeyboardLayout: false, isASCIICapable: false),
        ]
        var index = 1

        func availableSources() -> [KeyboardInputSource] { sources }
        func currentSource() -> KeyboardInputSource? { sources[index] }
        func selectSource(id: String) -> Bool {
            guard let next = sources.firstIndex(where: { $0.id == id }) else { return false }
            index = next
            return true
        }
        func setEnabled(_ enabled: Bool) { status = enabled ? .enabled : .disabled }
        func openSettings() {}
        func register(_ shortcut: GlobalShortcut, action: @escaping () -> Void) -> AnyCancellable? {
            AnyCancellable {}
        }
    }

    #Preview {
        let services = PreviewServices()
        let defaults = UserDefaults(suiteName: "LockInputPreview")!
        ContentView(
            inputManager: InputMethodManager(
                startupLockPreferences: StartupLockPreferences(defaults: defaults), client: services),
            languageManager: LanguageManager(defaults: defaults),
            login: LoginItemManager(service: services),
            shortcuts: GlobalShortcuts(registrar: services, defaults: defaults) { _ in }
        )
        .defaultAppStorage(defaults)
    }
#endif
