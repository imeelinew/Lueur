import SwiftUI

struct ShortcutsSettingsView: View {
    var body: some View {
        PreferencesForm {
            Section(Copy.text(.settingsSectionGlobalShortcut)) {
                ShortcutSettingRow(
                    label: Copy.text(.settingsGlobalShortcut),
                    description: Copy.text(.settingsGlobalShortcutDescription),
                    shortcut: .togglePanel
                )
            }

            Section(Copy.text(.settingsSectionLocalShortcut)) {
                ShortcutSettingRow(
                    label: Copy.text(.settingsSwapDirectionShortcut),
                    description: Copy.text(.settingsSwapDirectionDescription),
                    shortcut: .swapDirection
                )
            }
        }
    }
}
