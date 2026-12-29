import SwiftUI

enum SettingsTab: Int, CaseIterable, Hashable, Identifiable, Sendable {
    case general
    case appearance
    case model
    case shortcuts
    case about

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .general: return Copy.text(.settingsTabGeneral)
        case .appearance: return Copy.text(.settingsTabAppearance)
        case .model: return Copy.text(.settingsTabModel)
        case .shortcuts: return Copy.text(.settingsTabShortcuts)
        case .about: return Copy.text(.settingsTabAbout)
        }
    }

    var symbolName: String {
        switch self {
        case .general: return "gearshape.fill"
        case .appearance: return "paintpalette.fill"
        case .model: return "sparkles"
        case .shortcuts: return "command"
        case .about: return "info.circle.fill"
        }
    }

    /// Top-to-bottom vertical gradient fills for the 22x22 sidebar icon badges.
    var badgeColors: (top: Color, bottom: Color) {
        switch self {
        case .general:
            return (Color(red: 0.56, green: 0.59, blue: 0.64), Color(red: 0.40, green: 0.43, blue: 0.48))
        case .appearance:
            return (Color(red: 1.00, green: 0.31, blue: 0.60), Color(red: 0.89, green: 0.14, blue: 0.45))
        case .model:
            return (Color(red: 0.28, green: 0.58, blue: 1.00), Color(red: 0.14, green: 0.36, blue: 0.96))
        case .shortcuts:
            return (Color(red: 0.48, green: 0.42, blue: 1.00), Color(red: 0.34, green: 0.27, blue: 0.96))
        case .about:
            return (Color(red: 0.22, green: 0.78, blue: 0.96), Color(red: 0.05, green: 0.62, blue: 0.88))
        }
    }

    /// Sidebar section breaks: (General, Appearance), (AI Model), (Shortcuts), (About).
    var sidebarGroup: Int {
        switch self {
        case .general, .appearance: return 0
        case .model: return 1
        case .shortcuts: return 2
        case .about: return 3
        }
    }

    /// Setting labels indexed by the sidebar search field.
    var searchableTerms: [String] {
        switch self {
        case .general:
            return [
                Copy.text(.settingsUpdatesChannel),
                Copy.text(.settingsUpdatesChannelStable),
                Copy.text(.settingsUpdatesActionCheckNow),
                Copy.text(.settingsUpdatesAutoCheck),
                Copy.text(.settingsUpdatesAutoDownload),
                Copy.text(.settingsSectionLanguage),
                Copy.text(.settingsDefaultTargetLanguage),
            ]
        case .appearance:
            return [
                Copy.text(.settingsSectionColorScheme),
                Copy.text(.appearanceSystem),
                Copy.text(.appearanceLight),
                Copy.text(.appearanceDark),
            ]
        case .model:
            return [
                Copy.text(.settingsSectionEndpoint),
                Copy.text(.settingsBaseURL),
                Copy.text(.settingsAPIKey),
                Copy.text(.settingsModelName),
                Copy.text(.settingsReasoningEffort),
                Copy.text(.settingsTestConnection),
            ]
        case .shortcuts:
            return [
                Copy.text(.settingsSectionGlobalShortcut),
                Copy.text(.settingsGlobalShortcut),
            ]
        case .about:
            return [
                Copy.text(.appName),
                Copy.text(.settingsAboutTagline),
                Copy.text(.settingsAboutSectionLinks),
                Copy.text(.settingsAboutSourceCode),
            ]
        }
    }

    /// Returns an empty string when the tab title matches, a matched setting term for subtitle
    /// display, or `nil` when nothing in this tab matches `query`.
    func matchedSubtitle(for query: String) -> String? {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return nil }
        if title.localizedCaseInsensitiveContains(needle) {
            return Copy.empty
        }
        return searchableTerms.first { $0.localizedCaseInsensitiveContains(needle) }
    }
}
