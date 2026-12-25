import SwiftUI

// MARK: - Core Four Dock Modes

enum LueurMode: String, CaseIterable, Identifiable, Hashable, Sendable {
    case word
    case translate
    case image
    case liveCaption

    /// Modes that have an expanded workspace card in the top tab switcher.
    static let workspaceModes: [LueurMode] = [.word, .translate, .image]

    var id: String { rawValue }

    var hasExpandedWorkspace: Bool {
        self != .liveCaption
    }

    var workspaceIndex: Int {
        Self.workspaceModes.firstIndex(of: self) ?? 0
    }

    var label: String {
        switch self {
        case .word: Copy.text(.modeWordLabel)
        case .translate: Copy.text(.modeTranslateLabel)
        case .image: Copy.text(.modeImageLabel)
        case .liveCaption: Copy.text(.modeLiveCaptionLabel)
        }
    }

    var accentTint: Color {
        switch self {
        case .word: Color(red: 0.34, green: 0.64, blue: 1.0)
        case .translate: Color(red: 0.34, green: 0.80, blue: 0.68)
        case .image: Color(red: 1.0, green: 0.68, blue: 0.36)
        case .liveCaption: Color(red: 0.72, green: 0.56, blue: 1.0)
        }
    }
}

// MARK: - Language & Generation Options

enum LueurLanguage: String, CaseIterable, Identifiable, Hashable, Sendable {
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case en = "en"
    case ja = "ja"
    case fr = "fr"
    case ko = "ko"
    case de = "de"

    static let nativeChoices: [LueurLanguage] = [.zhHans, .zhHant, .ja, .en]
    static let foreignChoices: [LueurLanguage] = [.en, .ja, .fr, .ko, .de, .zhHans]

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .zhHans: Copy.text(.languageZhHansName)
        case .zhHant: Copy.text(.languageZhHantName)
        case .ja: Copy.text(.languageJaName)
        case .en: Copy.text(.languageEnName)
        case .fr: Copy.text(.languageFrName)
        case .ko: Copy.text(.languageKoName)
        case .de: Copy.text(.languageDeName)
        }
    }

    var shortLabel: String {
        switch self {
        case .zhHans: Copy.text(.languageZhHansShort)
        case .zhHant: Copy.text(.languageZhHantShort)
        case .ja: Copy.text(.languageJaShort)
        case .en: Copy.text(.languageEnShort)
        case .fr: Copy.text(.languageFrShort)
        case .ko: Copy.text(.languageKoShort)
        case .de: Copy.text(.languageDeShort)
        }
    }

    var llmCode: String { rawValue }
}

enum ExpressionTone: String, CaseIterable, Identifiable, Hashable, Sendable {
    case natural
    case casual
    case formal
    case concise

    var id: String { rawValue }

    var label: String {
        switch self {
        case .natural: Copy.text(.toneNatural)
        case .casual: Copy.text(.toneCasual)
        case .formal: Copy.text(.toneFormal)
        case .concise: Copy.text(.toneConcise)
        }
    }
}

enum TemperaturePreset: String, CaseIterable, Identifiable, Hashable, Sendable {
    case precise
    case balanced
    case creative

    var id: String { rawValue }

    var label: String {
        switch self {
        case .precise: Copy.text(.tempPrecise)
        case .balanced: Copy.text(.tempBalanced)
        case .creative: Copy.text(.tempCreative)
        }
    }

    var value: Double {
        switch self {
        case .precise: 0.2
        case .balanced: 0.5
        case .creative: 0.8
        }
    }
}

// MARK: - Optical Symbol Glyphs

struct ModeGlyph: View {
    let mode: LueurMode
    var size: CGFloat = 16
    var isActive: Bool = false

    var body: some View {
        Group {
            switch mode {
            case .word:
                Text(Copy.text(.modeGlyphWord))
                    .font(.system(size: size * 0.92, weight: .semibold, design: .rounded))
                    .tracking(-0.4)
            case .translate:
                Image(systemName: "translate")
                    .font(.system(size: size * 0.94, weight: .medium))
            case .image:
                Image(systemName: "viewfinder")
                    .font(.system(size: size * 0.94, weight: .medium))
            case .liveCaption:
                Image(systemName: "captions.bubble")
                    .font(.system(size: size * 0.92, weight: .medium))
            }
        }
        .fixedSize()
        .foregroundStyle(.primary)
        .opacity(isActive ? 1.0 : 0.78)
    }
}

// MARK: - Structured AI Result Models

struct WordSense: Identifiable, Equatable, Sendable {
    let id = UUID()
    let partOfSpeech: String
    let meaning: String
}

struct WordResult: Equatable, Sendable {
    let headword: String
    let phonetic: String
    let senses: [WordSense]
    let exampleSource: String
    let exampleTarget: String
    let highlightToken: String
}

struct TranslationNote: Identifiable, Equatable, Sendable {
    let id = UUID()
    let term: String
    let explanation: String
}

struct TranslateResult: Equatable, Sendable {
    let translation: String
    let notes: [TranslationNote]
    let alternatives: [String]
}

struct ImageTranslationBlock: Identifiable, Equatable, Sendable {
    let id = UUID()
    let original: String
    let translated: String
}

struct ImageTranslationResult: Equatable, Sendable {
    let detectedSource: String
    let translation: String
    let blocks: [ImageTranslationBlock]
}
