import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var state: LueurState

    var body: some View {
        PreferencesForm {
            Section(Copy.text(.settingsSectionLanguage)) {
                PreferencesRow(label: Copy.text(.settingsDefaultTargetLanguage)) {
                    Picker(Copy.text(.settingsDefaultTargetLanguage), selection: $state.defaultTargetLanguage) {
                        ForEach(LueurLanguage.allCases) { language in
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
