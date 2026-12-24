import AppKit
import SwiftUI

struct SettingsView: View {
    @Bindable var state: LueurState
    @State private var isRecordingShortcut = false
    @State private var keyMonitor: Any?

    var body: some View {
        Form {
            Section(Copy.text(.settingsSectionShortcut)) {
                HStack {
                    Text(Copy.text(.settingsGlobalShortcut))
                    Spacer()

                    Button {
                        toggleRecording()
                    } label: {
                        HStack(spacing: 4) {
                            if isRecordingShortcut {
                                Text(Copy.text(.settingsRecordingShortcut))
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.primary)
                            } else {
                                ForEach(state.hotKeyCombo.displayTokens, id: \.self) { token in
                                    Text(token)
                                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(
                                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                                .fill(.primary.opacity(0.08))
                                        )
                                }
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .glassEffect(
                            isRecordingShortcut
                                ? .regular.tint(.accentColor.opacity(0.22)).interactive()
                                : .regular.interactive(),
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)

                    if state.hotKeyCombo != .defaultOptionSpace {
                        Button {
                            state.hotKeyCombo = .defaultOptionSpace
                        } label: {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Section(Copy.text(.settingsSectionLanguage)) {
                Picker(Copy.text(.settingsNativeLanguage), selection: $state.targetNativeLang) {
                    Text(Copy.text(.languageZhHansName)).tag(Copy.text(.languageZhHansShort))
                    Text(Copy.text(.languageZhHantName)).tag(Copy.text(.languageZhHantShort))
                    Text(Copy.text(.languageJaName)).tag(Copy.text(.languageJaNativeShort))
                }

                Picker(Copy.text(.settingsDefaultForeignLanguage), selection: $state.targetForeignLang) {
                    Text(Copy.text(.languageEnName)).tag(Copy.text(.languageEnShort))
                    Text(Copy.text(.languageJaName)).tag(Copy.text(.languageJaForeignShort))
                    Text(Copy.text(.languageFrName)).tag(Copy.text(.languageFrShort))
                }
            }

            Section(Copy.text(.settingsSectionExperience)) {
                Toggle(Copy.text(.settingsAutoPrefillSelection), isOn: $state.autoPrefillSelection)
            }
        }
        .formStyle(.grouped)
        .frame(width: 380, height: 260)
        .onDisappear {
            stopRecording()
        }
    }

    private func toggleRecording() {
        if isRecordingShortcut {
            stopRecording()
        } else {
            isRecordingShortcut = true
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                if event.keyCode == 53 { // Esc cancels
                    stopRecording()
                    return nil
                }
                if let combo = HotKeyCombo.from(event: event) {
                    state.hotKeyCombo = combo
                    stopRecording()
                    return nil
                }
                return nil
            }
        }
    }

    private func stopRecording() {
        isRecordingShortcut = false
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }
}
