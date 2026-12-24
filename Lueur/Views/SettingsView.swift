import AppKit
import SwiftUI

struct SettingsView: View {
    @Bindable var state: LueurState
    @State private var isRecordingShortcut = false
    @State private var keyMonitor: Any?

    var body: some View {
        Form {
            Section("呼出快捷键") {
                HStack {
                    Text("全局呼出")
                    Spacer()

                    Button {
                        toggleRecording()
                    } label: {
                        HStack(spacing: 4) {
                            if isRecordingShortcut {
                                Text("按下组合键…")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.primary)
                            } else {
                                ForEach(state.hotKeyCombo.displayTokens, id: \.self) { token in
                                    Text(token)
                                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(.primary.opacity(0.08)))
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

            Section("语言") {
                Picker("母语", selection: $state.targetNativeLang) {
                    Text("简体中文").tag("简中")
                    Text("繁體中文").tag("繁中")
                    Text("日本語").tag("日")
                }

                Picker("默认外语", selection: $state.targetForeignLang) {
                    Text("English").tag("EN")
                    Text("日本語").tag("JA")
                    Text("Français").tag("FR")
                }
            }

            Section("体验") {
                Toggle("触控板微触觉反馈", isOn: $state.isHapticEnabled)
                Toggle("自动带入选中文本", isOn: $state.autoPrefillSelection)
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
