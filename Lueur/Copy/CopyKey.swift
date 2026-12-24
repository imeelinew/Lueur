import Foundation

/// Pure semantic key table mapping Swift call sites to `LueurCopy.strings`.
/// Contains zero user-facing copy text; all copy lives exclusively in `LueurCopy.strings`.
enum CopyKey: String, CaseIterable, Sendable {
    // App
    case appName = "app.name"

    // Menu Bar
    case menubarSummon = "menubar.summon"
    case menubarSettings = "menubar.settings"
    case menubarQuit = "menubar.quit"

    // Modes
    case modeWordLabel = "mode.word.label"
    case modeForeignToNativeLabel = "mode.foreign_to_native.label"
    case modeNativeToForeignLabel = "mode.native_to_foreign.label"
    case modeImageLabel = "mode.image.label"

    case modeGlyphWord = "mode.glyph.word"
    case modeGlyphLatin = "mode.glyph.latin"
    case modeGlyphNative = "mode.glyph.native"

    case modePromptWord = "mode.prompt.word"
    case modePromptForeignToNative = "mode.prompt.foreign_to_native"
    case modePromptNativeToForeign = "mode.prompt.native_to_foreign"

    // Expression Tones
    case toneNatural = "tone.natural"
    case toneCasual = "tone.casual"
    case toneFormal = "tone.formal"
    case toneConcise = "tone.concise"

    // Feedback
    case feedbackCopied = "feedback.copied"

    // Capture Overlay
    case captureEscapeBadge = "capture.escape_badge"
    case captureSimulatedPreviewTitle = "capture.simulated_preview_title"

    // Settings
    case settingsSectionShortcut = "settings.section.shortcut"
    case settingsSectionLanguage = "settings.section.language"
    case settingsSectionExperience = "settings.section.experience"
    case settingsGlobalShortcut = "settings.global_shortcut"
    case settingsRecordingShortcut = "settings.recording_shortcut"
    case settingsNativeLanguage = "settings.native_language"
    case settingsDefaultForeignLanguage = "settings.default_foreign_language"
    case settingsAutoPrefillSelection = "settings.auto_prefill_selection"

    // Languages
    case languageZhHansName = "language.zh_hans.name"
    case languageZhHantName = "language.zh_hant.name"
    case languageJaName = "language.ja.name"
    case languageEnName = "language.en.name"
    case languageFrName = "language.fr.name"
    case languageZhHansShort = "language.zh_hans.short"
    case languageZhHantShort = "language.zh_hant.short"
    case languageJaNativeShort = "language.ja.native_short"
    case languageEnShort = "language.en.short"
    case languageJaForeignShort = "language.ja.foreign_short"
    case languageFrShort = "language.fr.short"

    // Alerts
    case alertConfirm = "alert.confirm"
    case alertCancel = "alert.cancel"
    case alertOpenSystemSettings = "alert.open_system_settings"
    case alertScreenCaptureTitle = "alert.screen_capture.title"
    case alertScreenCaptureMessage = "alert.screen_capture.message"
    case alertShortcutConflictTitle = "alert.shortcut_conflict.title"
    case alertShortcutConflictMessage = "alert.shortcut_conflict.message"
    case alertTranslationFailedTitle = "alert.translation_failed.title"
    case alertTranslationFailedMessage = "alert.translation_failed.message"

    // Shortcut Key Names
    case keyControl = "key.control"
    case keyOption = "key.option"
    case keyShift = "key.shift"
    case keyCommand = "key.command"
    case keySpace = "key.space"
    case keyReturn = "key.return"
    case keyTab = "key.tab"
    case keyEscape = "key.escape"
    case keyDelete = "key.delete"
    case keyFallbackFormat = "key.fallback_format"

    // Formats
    case formatMiddleDot = "format.middle_dot"
    case formatSenseSeparator = "format.sense_separator"
    case formatLanguagePair = "format.language_pair"
    case formatPixelDimensions = "format.pixel_dimensions"
    case formatSenseLine = "format.sense_line"

    // Prototype Preview Data
    case previewDefaultWordQuery = "preview.default_word_query"
    case previewDefaultForeignInput = "preview.default_foreign_input"
    case previewDefaultNativeInput = "preview.default_native_input"

    case previewWordEphemeralHeadword = "preview.word.ephemeral.headword"
    case previewWordEphemeralPhonetic = "preview.word.ephemeral.phonetic"
    case previewWordEphemeralPosAdj = "preview.word.ephemeral.pos_adj"
    case previewWordEphemeralMeaningAdj = "preview.word.ephemeral.meaning_adj"
    case previewWordEphemeralPosNoun = "preview.word.ephemeral.pos_noun"
    case previewWordEphemeralMeaningNoun = "preview.word.ephemeral.meaning_noun"
    case previewWordEphemeralExampleEn = "preview.word.ephemeral.example_en"
    case previewWordEphemeralExampleZh = "preview.word.ephemeral.example_zh"

    case previewWordLueurHeadword = "preview.word.lueur.headword"
    case previewWordLueurPhonetic = "preview.word.lueur.phonetic"
    case previewWordLueurPosNounF = "preview.word.lueur.pos_noun_f"
    case previewWordLueurMeaningNounF = "preview.word.lueur.meaning_noun_f"
    case previewWordLueurPosFig = "preview.word.lueur.pos_fig"
    case previewWordLueurMeaningFig = "preview.word.lueur.meaning_fig"
    case previewWordLueurExampleFr = "preview.word.lueur.example_fr"
    case previewWordLueurExampleZh = "preview.word.lueur.example_zh"

    case previewWordSerendipityHeadword = "preview.word.serendipity.headword"
    case previewWordSerendipityPhonetic = "preview.word.serendipity.phonetic"
    case previewWordSerendipityMeaning = "preview.word.serendipity.meaning"
    case previewWordSerendipityExampleEn = "preview.word.serendipity.example_en"
    case previewWordSerendipityExampleZh = "preview.word.serendipity.example_zh"

    case previewWordPrototypePhonetic = "preview.word.prototype.phonetic"
    case previewWordPrototypePosAI = "preview.word.prototype.pos_ai"
    case previewWordPrototypePosCtx = "preview.word.prototype.pos_ctx"
    case previewWordPrototypeCtxMeaning = "preview.word.prototype.ctx_meaning"
    case previewWordPrototypeExampleZh = "preview.word.prototype.example_zh"
    case previewWordPrototypeDynamicMeaning = "preview.word.prototype.dynamic_meaning"
    case previewWordPrototypeDynamicExampleEn = "preview.word.prototype.dynamic_example_en"

    case previewForeignDefaultTrigger = "preview.foreign.default_trigger"
    case previewForeignDefaultTranslation = "preview.foreign.default_translation"
    case previewForeignNote1Term = "preview.foreign.note1.term"
    case previewForeignNote1Explanation = "preview.foreign.note1.explanation"
    case previewForeignNote2Term = "preview.foreign.note2.term"
    case previewForeignNote2Explanation = "preview.foreign.note2.explanation"
    case previewForeignDynamicNoteTerm = "preview.foreign.dynamic_note.term"
    case previewForeignDynamicNoteExplanation = "preview.foreign.dynamic_note.explanation"
    case previewForeignDynamicTranslation = "preview.foreign.dynamic_translation"

    case previewNativeDefaultTrigger = "preview.native.default_trigger"
    case previewNativeNaturalPrimary = "preview.native.natural.primary"
    case previewNativeNaturalAlt1 = "preview.native.natural.alt1"
    case previewNativeNaturalAlt2 = "preview.native.natural.alt2"
    case previewNativeCasualPrimary = "preview.native.casual.primary"
    case previewNativeCasualAlt1 = "preview.native.casual.alt1"
    case previewNativeCasualAlt2 = "preview.native.casual.alt2"
    case previewNativeFormalPrimary = "preview.native.formal.primary"
    case previewNativeFormalAlt1 = "preview.native.formal.alt1"
    case previewNativeFormalAlt2 = "preview.native.formal.alt2"
    case previewNativeConcisePrimary = "preview.native.concise.primary"
    case previewNativeConciseAlt1 = "preview.native.concise.alt1"
    case previewNativeConciseAlt2 = "preview.native.concise.alt2"

    case previewNativeDynamicNaturalPrimary = "preview.native.dynamic.natural.primary"
    case previewNativeDynamicNaturalAlt1 = "preview.native.dynamic.natural.alt1"
    case previewNativeDynamicNaturalAlt2 = "preview.native.dynamic.natural.alt2"
    case previewNativeDynamicCasualPrimary = "preview.native.dynamic.casual.primary"
    case previewNativeDynamicCasualAlt1 = "preview.native.dynamic.casual.alt1"
    case previewNativeDynamicFormalPrimary = "preview.native.dynamic.formal.primary"
    case previewNativeDynamicFormalAlt1 = "preview.native.dynamic.formal.alt1"
    case previewNativeDynamicConcisePrimary = "preview.native.dynamic.concise.primary"
    case previewNativeDynamicConciseAlt1 = "preview.native.dynamic.concise.alt1"

    case previewImageDetectedSource = "preview.image.detected_source"
    case previewImageTranslation = "preview.image.translation"
    case previewImageBlock1Original = "preview.image.block1.original"
    case previewImageBlock1Translated = "preview.image.block1.translated"
    case previewImageBlock2Original = "preview.image.block2.original"
    case previewImageBlock2Translated = "preview.image.block2.translated"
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
