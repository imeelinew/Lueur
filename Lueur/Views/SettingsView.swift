import AppKit
import SwiftUI

struct SettingsView: View {
    @Bindable var state: LueurState
    @State private var isRecordingShortcut = false
    @State private var keyMonitor: Any?

    var body: some View {
        Form {
            Section(LueurCopy.Settings.Section.shortcut) {
                HStack {
                    Text(LueurCopy.Settings.globalShortcut)
                    Spacer()

                    Button {
                        toggleRecording()
                    } label: {
                        HStack(spacing: 4) {
                            if isRecordingShortcut {
                                Text(LueurCopy.Settings.recordingShortcut)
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

            Section(LueurCopy.Settings.Section.language) {
                Picker(LueurCopy.Settings.nativeLanguage, selection: $state.targetNativeLang) {
                    Text(LueurCopy.Language.simplifiedChineseName).tag(LueurCopy.Language.simplifiedChineseShort)
                    Text(LueurCopy.Language.traditionalChineseName).tag(LueurCopy.Language.traditionalChineseShort)
                    Text(LueurCopy.Language.japaneseName).tag(LueurCopy.Language.japaneseShort)
                }

                Picker(LueurCopy.Settings.defaultForeignLanguage, selection: $state.targetForeignLang) {
                    Text(LueurCopy.Language.englishName).tag(LueurCopy.Language.englishShort)
                    Text(LueurCopy.Language.japaneseName).tag(LueurCopy.Language.japaneseForeignShort)
                    Text(LueurCopy.Language.frenchName).tag(LueurCopy.Language.frenchShort)
                }
            }

            Section(LueurCopy.Settings.Section.experience) {
                Toggle(LueurCopy.Settings.hapticFeedback, isOn: $state.isHapticEnabled)
                Toggle(LueurCopy.Settings.autoPrefillSelection, isOn: $state.autoPrefillSelection)
            }
        }
        .formStyle(.grouped)
        .frame(width: 380, height: 290)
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
