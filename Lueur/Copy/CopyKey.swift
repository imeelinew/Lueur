import Foundation

/// Pure semantic key table mapping Swift call sites to `LueurCopy.strings`.
/// Contains zero user-facing copy text; all copy lives exclusively in `LueurCopy.strings`.
/// Move `LueurCopy.strings` into `<locale>.lproj/` when adding additional localizations.
enum CopyKey: String, CaseIterable, Sendable {
    // App
    case appName = "app.name"

    // Menu Bar & Main Menu
    case menubarSettings = "menubar.settings"
    case menubarCheckForUpdates = "menubar.check_for_updates"
    case menubarQuit = "menubar.quit"
    case menuEdit = "menu.edit"
    case menuUndo = "menu.undo"
    case menuRedo = "menu.redo"
    case menuCut = "menu.cut"
    case menuCopy = "menu.copy"
    case menuPaste = "menu.paste"
    case menuSelectAll = "menu.select_all"
    case menuWindow = "menu.window"
    case menuCloseWindow = "menu.close_window"

    // Modes
    case modeWordLabel = "mode.word.label"
    case modeTranslateLabel = "mode.translate.label"
    case modeImageLabel = "mode.image.label"
    case modeLiveCaptionLabel = "mode.live_caption.label"

    case modeGlyphWord = "mode.glyph.word"

    case modeActionBack = "mode.action.back"
    case modeActionPin = "mode.action.pin"
    case modeActionUnpin = "mode.action.unpin"
    case modeActionTargetLanguage = "mode.action.target_language"
    case modeActionClear = "mode.action.clear"
    case modeActionCopySenses = "mode.action.copy_senses"
    case modeActionCopy = "mode.action.copy"
    case modeActionRecapture = "mode.action.recapture"
    case modeActionStartCapture = "mode.action.start_capture"

    case modeImageEmptyTitle = "mode.image.empty_title"
    case modeErrorModelNotConfigured = "mode.error.model_not_configured"
    case modeErrorConfigureModel = "mode.error.configure_model"
    case modeErrorRetry = "mode.error.retry"

    // Appearance
    case appearanceSystem = "appearance.system"
    case appearanceLight = "appearance.light"
    case appearanceDark = "appearance.dark"

    // Feedback
    case feedbackCopied = "feedback.copied"

    // Settings Shell & Navigation
    case settingsSearchLabel = "settings.search.label"
    case settingsSearchEmpty = "settings.search.empty"
    case settingsNavBack = "settings.nav.back"
    case settingsNavForward = "settings.nav.forward"

    // Settings Tabs
    case settingsTabGeneral = "settings.tab.general"
    case settingsTabAppearance = "settings.tab.appearance"
    case settingsTabModel = "settings.tab.model"
    case settingsTabShortcuts = "settings.tab.shortcuts"
    case settingsTabAbout = "settings.tab.about"

    // Settings General
    case settingsSectionLanguage = "settings.section.language"
    case settingsDefaultTargetLanguage = "settings.default_target_language"
    case settingsUpdatesStatusUpToDate = "settings.updates.status.up_to_date"
    case settingsUpdatesStatusChecking = "settings.updates.status.checking"
    case settingsUpdatesStatusAvailableFormat = "settings.updates.status.available_format"
    case settingsUpdatesStatusDownloadingFormat = "settings.updates.status.downloading_format"
    case settingsUpdatesStatusExtracting = "settings.updates.status.extracting"
    case settingsUpdatesStatusReadyFormat = "settings.updates.status.ready_format"
    case settingsUpdatesStatusInstalling = "settings.updates.status.installing"
    case settingsUpdatesStatusError = "settings.updates.status.error"
    case settingsUpdatesSubtitleChecking = "settings.updates.subtitle.checking"
    case settingsUpdatesSubtitleCurrentVersionFormat = "settings.updates.subtitle.current_version_format"
    case settingsUpdatesSubtitleReleaseNotes = "settings.updates.subtitle.release_notes"
    case settingsUpdatesSubtitleReady = "settings.updates.subtitle.ready"
    case settingsUpdatesSubtitleInstalling = "settings.updates.subtitle.installing"
    case settingsUpdatesSubtitleNeverChecked = "settings.updates.subtitle.never_checked"
    case settingsUpdatesSubtitleJustNow = "settings.updates.subtitle.just_now"
    case settingsUpdatesSubtitleLastCheckedFormat = "settings.updates.subtitle.last_checked_format"
    case settingsUpdatesActionCheckNow = "settings.updates.action.check_now"
    case settingsUpdatesActionCancel = "settings.updates.action.cancel"
    case settingsUpdatesActionUpdateNow = "settings.updates.action.update_now"
    case settingsUpdatesActionLater = "settings.updates.action.later"
    case settingsUpdatesActionRelaunchNow = "settings.updates.action.relaunch_now"
    case settingsUpdatesActionTryAgain = "settings.updates.action.try_again"
    case settingsUpdatesAutoUpdates = "settings.updates.auto_updates"
    case settingsUpdatesAutoSummaryOff = "settings.updates.auto_summary.off"
    case settingsUpdatesAutoSummaryCheckOnly = "settings.updates.auto_summary.check_only"
    case settingsUpdatesAutoSummaryDownload = "settings.updates.auto_summary.download"
    case settingsUpdatesOptionsAccessibility = "settings.updates.options.accessibility"
    case settingsUpdatesAutoCheck = "settings.updates.auto_check"
    case settingsUpdatesAutoDownload = "settings.updates.auto_download"
    case settingsUpdatesAutoDownloadDescription = "settings.updates.auto_download.description"
    case settingsUpdatesOptionsDone = "settings.updates.options.done"

    // Settings Appearance
    case settingsSectionColorScheme = "settings.section.color_scheme"

    // Settings Model
    case settingsSectionEndpoint = "settings.section.endpoint"
    case settingsBaseURL = "settings.base_url"
    case settingsAPIKey = "settings.api_key"
    case settingsModelName = "settings.model_name"
    case settingsReasoningEffort = "settings.reasoning_effort"
    case settingsReasoningDefault = "settings.reasoning.default"
    case settingsReasoningNone = "settings.reasoning.none"
    case settingsReasoningLow = "settings.reasoning.low"
    case settingsReasoningMedium = "settings.reasoning.medium"
    case settingsReasoningHigh = "settings.reasoning.high"
    case settingsTestConnection = "settings.test_connection"
    case settingsTestingConnection = "settings.testing_connection"
    case settingsConnectionSuccessFormat = "settings.connection_success_format"
    case settingsShowKey = "settings.show_key"
    case settingsHideKey = "settings.hide_key"

    // Settings Shortcuts
    case settingsSectionGlobalShortcut = "settings.section.global_shortcut"
    case settingsGlobalShortcut = "settings.global_shortcut"
    case settingsPressShortcut = "settings.press_shortcut"
    case settingsRecordShortcut = "settings.record_shortcut"
    case settingsClearShortcut = "settings.clear_shortcut"
    case settingsResetShortcut = "settings.reset_shortcut"

    // Settings About
    case settingsVersionFormat = "settings.version_format"
    case settingsAboutTagline = "settings.about.tagline"
    case settingsAboutSectionLinks = "settings.about.section.links"
    case settingsAboutSourceCode = "settings.about.source_code"
    case settingsAboutRepositoryDisplay = "settings.about.repository_display"

    // Languages (Native Endonyms)
    case languageZhHansName = "language.zh_hans.name"
    case languageZhHantName = "language.zh_hant.name"
    case languageJaName = "language.ja.name"
    case languageEnName = "language.en.name"
    case languageFrName = "language.fr.name"
    case languageKoName = "language.ko.name"
    case languageDeName = "language.de.name"

    // Errors
    case errorInvalidBaseURL = "error.invalid_base_url"
    case errorHTTPStatusFormat = "error.http_status_format"
    case errorEmptyResponse = "error.empty_response"
    case errorIncompleteResponse = "error.incomplete_response"
    case errorInvalidJSON = "error.invalid_json"

    // Shortcut Key Names
    case keyControl = "key.control"
    case keyOption = "key.option"
    case keyShift = "key.shift"
    case keyCommand = "key.command"
    case keySpace = "key.space"
    case keyReturn = "key.return"
    case keyKeypadEnter = "key.keypad_enter"
    case keyTab = "key.tab"
    case keyEscape = "key.escape"
    case keyDelete = "key.delete"
    case keyForwardDelete = "key.forward_delete"
    case keyLeft = "key.left"
    case keyRight = "key.right"
    case keyUp = "key.up"
    case keyDown = "key.down"
    case keyHome = "key.home"
    case keyEnd = "key.end"
    case keyPageUp = "key.page_up"
    case keyPageDown = "key.page_down"
    case keyFallbackFormat = "key.fallback_format"

    // Formats
    case formatSenseSeparator = "format.sense_separator"
    case formatSenseLine = "format.sense_line"
    case formatEllipsis = "format.ellipsis"
    case formatVersionBuild = "format.version_build"
    case formatDotSeparator = "format.dot_separator"
    case formatByteProgress = "format.byte_progress"
}

enum Copy {
    static let tableName = "LueurCopy"
    static let empty = ""

    static func text(_ key: CopyKey) -> String {
        Bundle.main.localizedString(forKey: key.rawValue, value: nil, table: tableName)
    }

    static func format(_ key: CopyKey, _ args: CVarArg...) -> String {
        String(format: text(key), locale: Locale.current, arguments: args)
    }
}
