import SwiftUI

enum LueurMode: String, CaseIterable, Identifiable, Hashable, Sendable {
    case word
    case foreignToNative
    case nativeToForeign
    case image

    var id: String { rawValue }

    var label: String {
        switch self {
        case .word: Copy.text(.modeWordLabel)
        case .foreignToNative: Copy.text(.modeForeignToNativeLabel)
        case .nativeToForeign: Copy.text(.modeNativeToForeignLabel)
        case .image: Copy.text(.modeImageLabel)
        }
    }

    var accentTint: Color {
        switch self {
        case .word: Color(red: 0.42, green: 0.68, blue: 1.0)
        case .foreignToNative: Color(red: 0.45, green: 0.84, blue: 0.72)
        case .nativeToForeign: Color(red: 0.76, green: 0.58, blue: 1.0)
        case .image: Color(red: 1.0, green: 0.72, blue: 0.42)
        }
    }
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

// MARK: - Optical Symbol Glyphs (Balanced Inside Circular & Capsule Droplets)

struct ModeGlyph: View {
    let mode: LueurMode
    var size: CGFloat = 16
    var isActive: Bool = false

    var body: some View {
        Group {
            switch mode {
            case .word:
                Text(Copy.text(.modeGlyphWord))
                    .font(.system(size: size * 0.94, weight: .semibold, design: .rounded))
                    .tracking(-0.5)
            case .foreignToNative:
                HStack(spacing: 1) {
                    Text(Copy.text(.modeGlyphLatin))
                        .font(.system(size: size * 0.56, weight: .semibold, design: .rounded))
                        .opacity(0.68)
                    Image(systemName: "arrow.right")
                        .font(.system(size: size * 0.34, weight: .bold))
                        .opacity(0.55)
                    Text(Copy.text(.modeGlyphNative))
                        .font(.system(size: size * 0.62, weight: .semibold))
                }
            case .nativeToForeign:
                HStack(spacing: 1) {
                    Text(Copy.text(.modeGlyphNative))
                        .font(.system(size: size * 0.58, weight: .semibold))
                        .opacity(0.68)
                    Image(systemName: "arrow.right")
                        .font(.system(size: size * 0.34, weight: .bold))
                        .opacity(0.55)
                    Text(Copy.text(.modeGlyphLatin))
                        .font(.system(size: size * 0.60, weight: .semibold, design: .rounded))
                }
            case .image:
                Image(systemName: "viewfinder")
                    .font(.system(size: size * 0.96, weight: .medium))
            }
        }
        .fixedSize()
        .foregroundStyle(.primary)
        .opacity(isActive ? 1.0 : 0.86)
    }
}

// MARK: - Preview / Prototype Content Models

struct WordSense: Identifiable, Sendable {
    let id = UUID()
    let partOfSpeech: String
    let meaning: String
}

struct WordResult: Sendable {
    let headword: String
    let phonetic: String
    let senses: [WordSense]
    let exampleEn: String
    let exampleZh: String
    let highlightToken: String

    static func preview(for query: String) -> WordResult {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = trimmed.lowercased()

        let ephemeral = Copy.text(.previewWordEphemeralHeadword)
        let lueur = Copy.text(.previewWordLueurHeadword)
        let serendipity = Copy.text(.previewWordSerendipityHeadword)

        if key.isEmpty || key == ephemeral {
            return WordResult(
                headword: ephemeral,
                phonetic: Copy.text(.previewWordEphemeralPhonetic),
                senses: [
                    WordSense(
                        partOfSpeech: Copy.text(.previewWordEphemeralPosAdj),
                        meaning: Copy.text(.previewWordEphemeralMeaningAdj)
                    ),
                    WordSense(
                        partOfSpeech: Copy.text(.previewWordEphemeralPosNoun),
                        meaning: Copy.text(.previewWordEphemeralMeaningNoun)
                    )
                ],
                exampleEn: Copy.text(.previewWordEphemeralExampleEn),
                exampleZh: Copy.text(.previewWordEphemeralExampleZh),
                highlightToken: ephemeral
            )
        } else if key == lueur {
            return WordResult(
                headword: lueur,
                phonetic: Copy.text(.previewWordLueurPhonetic),
                senses: [
                    WordSense(
                        partOfSpeech: Copy.text(.previewWordLueurPosNounF),
                        meaning: Copy.text(.previewWordLueurMeaningNounF)
                    ),
                    WordSense(
                        partOfSpeech: Copy.text(.previewWordLueurPosFig),
                        meaning: Copy.text(.previewWordLueurMeaningFig)
                    )
                ],
                exampleEn: Copy.text(.previewWordLueurExampleFr),
                exampleZh: Copy.text(.previewWordLueurExampleZh),
                highlightToken: lueur
            )
        } else if key == serendipity {
            return WordResult(
                headword: serendipity,
                phonetic: Copy.text(.previewWordSerendipityPhonetic),
                senses: [
                    WordSense(
                        partOfSpeech: Copy.text(.previewWordEphemeralPosNoun),
                        meaning: Copy.text(.previewWordSerendipityMeaning)
                    )
                ],
                exampleEn: Copy.text(.previewWordSerendipityExampleEn),
                exampleZh: Copy.text(.previewWordSerendipityExampleZh),
                highlightToken: serendipity
            )
        } else {
            return WordResult(
                headword: trimmed,
                phonetic: Copy.text(.previewWordPrototypePhonetic),
                senses: [
                    WordSense(
                        partOfSpeech: Copy.text(.previewWordPrototypePosAI),
                        meaning: Copy.format(.previewWordPrototypeDynamicMeaning, trimmed)
                    ),
                    WordSense(
                        partOfSpeech: Copy.text(.previewWordPrototypePosCtx),
                        meaning: Copy.text(.previewWordPrototypeCtxMeaning)
                    )
                ],
                exampleEn: Copy.format(.previewWordPrototypeDynamicExampleEn, trimmed),
                exampleZh: Copy.text(.previewWordPrototypeExampleZh),
                highlightToken: trimmed
            )
        }
    }
}

struct ForeignSentenceResult: Sendable {
    let sourceLang: String
    let targetLang: String
    let translation: String
    let notes: [(term: String, explanation: String)]

    static func preview(for text: String, targetLang: String) -> ForeignSentenceResult {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.isEmpty || trimmed.contains(Copy.text(.previewForeignDefaultTrigger)) {
            return ForeignSentenceResult(
                sourceLang: Copy.text(.languageEnShort),
                targetLang: targetLang,
                translation: Copy.text(.previewForeignDefaultTranslation),
                notes: [
                    (Copy.text(.previewForeignNote1Term), Copy.text(.previewForeignNote1Explanation)),
                    (Copy.text(.previewForeignNote2Term), Copy.text(.previewForeignNote2Explanation))
                ]
            )
        }
        return ForeignSentenceResult(
            sourceLang: Copy.text(.languageEnShort),
            targetLang: targetLang,
            translation: Copy.format(.previewForeignDynamicTranslation, trimmed),
            notes: [
                (Copy.text(.previewForeignDynamicNoteTerm), Copy.text(.previewForeignDynamicNoteExplanation))
            ]
        )
    }
}

struct NativeExpressionResult: Sendable {
    let primary: String
    let alternatives: [String]

    static func preview(for text: String, tone: ExpressionTone) -> NativeExpressionResult {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let isDefault = trimmed.isEmpty || trimmed.contains(Copy.text(.previewNativeDefaultTrigger))

        if isDefault {
            switch tone {
            case .natural:
                return NativeExpressionResult(
                    primary: Copy.text(.previewNativeNaturalPrimary),
                    alternatives: [Copy.text(.previewNativeNaturalAlt1), Copy.text(.previewNativeNaturalAlt2)]
                )
            case .casual:
                return NativeExpressionResult(
                    primary: Copy.text(.previewNativeCasualPrimary),
                    alternatives: [Copy.text(.previewNativeCasualAlt1), Copy.text(.previewNativeCasualAlt2)]
                )
            case .formal:
                return NativeExpressionResult(
                    primary: Copy.text(.previewNativeFormalPrimary),
                    alternatives: [Copy.text(.previewNativeFormalAlt1), Copy.text(.previewNativeFormalAlt2)]
                )
            case .concise:
                return NativeExpressionResult(
                    primary: Copy.text(.previewNativeConcisePrimary),
                    alternatives: [Copy.text(.previewNativeConciseAlt1), Copy.text(.previewNativeConciseAlt2)]
                )
            }
        }

        switch tone {
        case .natural:
            return NativeExpressionResult(
                primary: Copy.format(.previewNativeDynamicNaturalPrimary, trimmed),
                alternatives: [Copy.text(.previewNativeDynamicNaturalAlt1), Copy.text(.previewNativeDynamicNaturalAlt2)]
            )
        case .casual:
            return NativeExpressionResult(
                primary: Copy.format(.previewNativeDynamicCasualPrimary, trimmed),
                alternatives: [Copy.text(.previewNativeDynamicCasualAlt1)]
            )
        case .formal:
            return NativeExpressionResult(
                primary: Copy.format(.previewNativeDynamicFormalPrimary, trimmed),
                alternatives: [Copy.text(.previewNativeDynamicFormalAlt1)]
            )
        case .concise:
            return NativeExpressionResult(
                primary: Copy.format(.previewNativeDynamicConcisePrimary, trimmed),
                alternatives: [Copy.text(.previewNativeDynamicConciseAlt1)]
            )
        }
    }
}

struct ImageTranslationResult: Sendable {
    let detectedSource: String
    let translation: String
    let blocks: [(original: String, translated: String)]

    static var sample: ImageTranslationResult {
        ImageTranslationResult(
            detectedSource: Copy.text(.previewImageDetectedSource),
            translation: Copy.text(.previewImageTranslation),
            blocks: [
                (Copy.text(.previewImageBlock1Original), Copy.text(.previewImageBlock1Translated)),
                (Copy.text(.previewImageBlock2Original), Copy.text(.previewImageBlock2Translated))
            ]
        )
    }
}
