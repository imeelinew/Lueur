import SwiftUI

struct ModelSettingsView: View {
    @Bindable var state: LueurState
    @State private var revealAPIKey = false

    private let fieldWidth: CGFloat = 300

    var body: some View {
        PreferencesForm {
            Section(Copy.text(.settingsSectionEndpoint)) {
                inputRow(label: Copy.text(.settingsBaseURL)) {
                    SettingsInputBox(width: fieldWidth) {
                        TextField(
                            Copy.empty,
                            text: $state.llmBaseURL,
                            prompt: Text(Copy.text(.settingsBaseURLPlaceholder))
                        )
                        .textFieldStyle(.plain)
                        .multilineTextAlignment(.leading)
                        .font(.system(size: 12.5, design: .monospaced))
                    }
                }

                inputRow(label: Copy.text(.settingsAPIKey)) {
                    SettingsInputBox(width: fieldWidth) {
                        HStack(spacing: 6) {
                            Group {
                                if revealAPIKey {
                                    TextField(
                                        Copy.empty,
                                        text: $state.llmAPIKey,
                                        prompt: Text(Copy.text(.settingsAPIKeyPlaceholder))
                                    )
                                } else {
                                    SecureField(
                                        Copy.empty,
                                        text: $state.llmAPIKey,
                                        prompt: Text(Copy.text(.settingsAPIKeyPlaceholder))
                                    )
                                }
                            }
                            .textFieldStyle(.plain)
                            .multilineTextAlignment(.leading)
                            .font(.system(size: 12.5, design: .monospaced))

                            Button {
                                revealAPIKey.toggle()
                            } label: {
                                Image(systemName: revealAPIKey ? "eye.slash" : "eye")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 20, height: 20)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .help(Text(Copy.text(revealAPIKey ? .settingsHideKey : .settingsShowKey)))
                            .accessibilityLabel(Text(Copy.text(revealAPIKey ? .settingsHideKey : .settingsShowKey)))
                        }
                    }
                }

                inputRow(label: Copy.text(.settingsModelName)) {
                    SettingsInputBox(width: fieldWidth) {
                        TextField(
                            Copy.empty,
                            text: $state.llmModel,
                            prompt: Text(Copy.text(.settingsModelNamePlaceholder))
                        )
                        .textFieldStyle(.plain)
                        .multilineTextAlignment(.leading)
                        .font(.system(size: 12.5, design: .monospaced))
                    }
                }
            }

            Section(Copy.text(.settingsSectionGeneration)) {
                PreferencesRow(
                    label: Copy.text(.settingsTemperature),
                    description: Copy.text(.settingsTemperatureDescription)
                ) {
                    LiquidGlassSegmentedPicker(
                        options: TemperaturePreset.allCases,
                        selection: $state.temperaturePreset,
                        title: { $0.label }
                    )
                }
            }

            Section(Copy.text(.settingsSectionConnection)) {
                HStack(spacing: 12) {
                    connectionStatusView
                    Spacer(minLength: 12)
                    Button(
                        state.connectionTestState == .testing
                            ? Copy.text(.settingsTestingConnection)
                            : Copy.text(.settingsTestConnection)
                    ) {
                        state.testLLMConnection()
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .disabled(state.connectionTestState == .testing)
                }
            }
        }
    }

    private func inputRow<Field: View>(
        label: String,
        @ViewBuilder field: () -> Field
    ) -> some View {
        HStack(alignment: .center, spacing: 14) {
            SettingsRowTitle(title: label)
            Spacer(minLength: 12)
            field()
        }
    }

    @ViewBuilder
    private var connectionStatusView: some View {
        switch state.connectionTestState {
        case .idle:
            Text(state.llmModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                 ? Copy.text(.modeErrorModelNotConfigured)
                 : state.llmModel)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        case .testing:
            HStack(spacing: 7) {
                ProgressView()
                    .controlSize(.small)
                Text(Copy.text(.settingsTestingConnection))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        case .success(let latencyMs):
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(.green)
                Text(Copy.format(.settingsConnectionSuccessFormat, latencyMs))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary)
                    .monospacedDigit()
            }
        case .failure(let message):
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.orange)
                Text(message)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
    }
}

private struct SettingsInputBox<Content: View>: View {
    let width: CGFloat
    @ViewBuilder var content: Content

    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var isFocused: Bool

    var body: some View {
        let dark = colorScheme == .dark
        content
            .focused($isFocused)
            .padding(.horizontal, 9)
            .frame(width: width, height: 28, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(dark ? Color.white.opacity(0.07) : Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(
                        isFocused
                            ? Color.accentColor.opacity(0.85)
                            : Color.primary.opacity(dark ? 0.16 : 0.14),
                        lineWidth: isFocused ? 1.5 : 0.75
                    )
            )
            .shadow(
                color: isFocused ? Color.accentColor.opacity(0.18) : Color.black.opacity(dark ? 0 : 0.03),
                radius: isFocused ? 3 : 0.5,
                y: isFocused ? 0 : 0.5
            )
            .animation(.easeOut(duration: 0.14), value: isFocused)
    }
}
