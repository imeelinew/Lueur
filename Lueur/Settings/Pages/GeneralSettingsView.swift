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
                        ForEach(LueurLanguage.foreignChoices.filter { $0 != state.nativeLanguage }) { language in
                            Text(language.displayName).tag(language)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
                }
            }
        }
    }
}
