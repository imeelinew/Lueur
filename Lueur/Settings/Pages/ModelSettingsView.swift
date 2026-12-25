import SwiftUI

struct ModelSettingsView: View {
    @Bindable var state: LueurState

    private let fieldWidth: CGFloat = 300

    var body: some View {
        PreferencesForm {
            Section(Copy.text(.settingsSectionEndpoint)) {
                inputRow(label: Copy.text(.settingsBaseURL)) {
                    SettingsNativeTextField(
                        text: $state.llmBaseURL,
                        accessibilityTitle: Copy.text(.settingsBaseURL)
                    )
                    .frame(width: fieldWidth)
                }

                inputRow(label: Copy.text(.settingsAPIKey)) {
                    SettingsNativeTextField(
                        text: $state.llmAPIKey,
                        accessibilityTitle: Copy.text(.settingsAPIKey),
                        allowsSecureToggle: true,
                        showTooltip: Copy.text(.settingsShowKey),
                        hideTooltip: Copy.text(.settingsHideKey)
                    )
                    .frame(width: fieldWidth)
                }

                inputRow(label: Copy.text(.settingsModelName)) {
                    SettingsNativeTextField(
                        text: $state.llmModel,
                        accessibilityTitle: Copy.text(.settingsModelName)
                    )
                    .frame(width: fieldWidth)
                }

                HStack(spacing: 12) {
                    connectionStatusView
                    Spacer(minLength: 12)
                    Button(Copy.text(.settingsTestConnection)) {
                        state.testLLMConnection()
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .disabled(state.connectionTestState == .testing)
                }
            }

            Section(Copy.text(.settingsSectionOutput)) {
                PreferencesRow(label: Copy.text(.settingsTemperature)) {
                    LiquidGlassSegmentedPicker(
                        options: TemperaturePreset.allCases,
                        selection: $state.temperaturePreset,
                        title: { $0.label }
                    )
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
            EmptyView()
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
