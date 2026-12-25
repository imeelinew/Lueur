import SwiftUI

struct ModelSettingsView: View {
    @Bindable var state: LueurState
    @State private var revealAPIKey = false

    var body: some View {
        PreferencesForm {
            Section(Copy.text(.settingsSectionEndpoint)) {
                PreferencesRow(label: Copy.text(.settingsBaseURL)) {
                    TextField(
                        Copy.empty,
                        text: $state.llmBaseURL,
                        prompt: Text(Copy.text(.settingsBaseURLPlaceholder))
                    )
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12.5, design: .monospaced))
                    .frame(width: 280)
                }

                PreferencesRow(label: Copy.text(.settingsAPIKey)) {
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
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12.5, design: .monospaced))
                        .frame(width: 252)

                        Button {
                            revealAPIKey.toggle()
                        } label: {
                            Image(systemName: revealAPIKey ? "eye.slash" : "eye")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 22, height: 22)
                        }
                        .buttonStyle(.plain)
                        .help(Text(Copy.text(revealAPIKey ? .settingsHideKey : .settingsShowKey)))
                        .accessibilityLabel(Text(Copy.text(revealAPIKey ? .settingsHideKey : .settingsShowKey)))
                    }
                }

                PreferencesRow(label: Copy.text(.settingsModelName)) {
                    TextField(
                        Copy.empty,
                        text: $state.llmModel,
                        prompt: Text(Copy.text(.settingsModelNamePlaceholder))
                    )
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12.5, design: .monospaced))
                    .frame(width: 280)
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
