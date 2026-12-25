import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var state: LueurState

    var body: some View {
        PreferencesForm {
            Section(Copy.text(.settingsSectionLanguage)) {
                PreferencesRow(label: Copy.text(.settingsNativeLanguage)) {
                    Picker(Copy.text(.settingsNativeLanguage), selection: $state.nativeLanguage) {
                        ForEach(LueurLanguage.nativeChoices) { language in
                            Text(language.displayName).tag(language)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
                }

                PreferencesRow(label: Copy.text(.settingsDefaultForeignLanguage)) {
                    Picker(Copy.text(.settingsDefaultForeignLanguage), selection: $state.foreignLanguage) {
                        ForEach(LueurLanguage.foreignChoices) { language in
                            Text(language.displayName).tag(language)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
                }
            }

            Section(Copy.text(.settingsSectionExperience)) {
                SettingsToggleRow(
                    title: Copy.text(.settingsAutoPrefillSelection),
                    description: Copy.text(.settingsAutoPrefillDescription),
                    isOn: $state.autoPrefillSelection
                )

                PreferencesRow(
                    label: Copy.text(.settingsDefaultTone),
                    description: Copy.text(.settingsDefaultToneDescription)
                ) {
                    LiquidGlassSegmentedPicker(
                        options: ExpressionTone.allCases,
                        selection: $state.selectedTone,
                        title: { $0.label }
                    )
                }
            }
        }
    }
}
