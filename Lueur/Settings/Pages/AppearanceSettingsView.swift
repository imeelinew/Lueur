import SwiftUI

struct AppearanceSettingsView: View {
    @Bindable var state: LueurState

    var body: some View {
        PreferencesForm {
            Section(Copy.text(.settingsSectionColorScheme)) {
                HStack(spacing: 16) {
                    ForEach(AppAppearance.allCases) { option in
                        AppearanceSchemeCard(
                            appearance: option,
                            isSelected: state.appearance == option
                        ) {
                            state.appearance = option
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }
}
