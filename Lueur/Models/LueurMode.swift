import SwiftUI

enum LueurMode: String, CaseIterable, Identifiable, Hashable, Sendable {
    case word
    case foreignToNative
    case nativeToForeign
    case image

    var id: String { rawValue }

    var label: String {
        switch self {
        case .word: LueurCopy.Mode.word
        case .foreignToNative: LueurCopy.Mode.foreignToNative
        case .nativeToForeign: LueurCopy.Mode.nativeToForeign
        case .image: LueurCopy.Mode.image
        }
    }

    var keyHint: String {
        switch self {
        case .word: LueurCopy.Mode.KeyHint.word
        case .foreignToNative: LueurCopy.Mode.KeyHint.foreignToNative
        case .nativeToForeign: LueurCopy.Mode.KeyHint.nativeToForeign
        case .image: LueurCopy.Mode.KeyHint.image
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
        case .natural: LueurCopy.Tone.natural
        case .casual: LueurCopy.Tone.casual
        case .formal: LueurCopy.Tone.formal
        case .concise: LueurCopy.Tone.concise
        }
    }
}

// MARK: - Optical Symbol Glyphs (Silent Guidance)

struct ModeGlyph: View {
    let mode: LueurMode
    var size: CGFloat = 17
    var isActive: Bool = false

    var body: some View {
        Group {
            switch mode {
            case .word:
                Text(LueurCopy.Mode.Glyph.word)
                    .font(.system(size: size * 0.92, weight: .semibold, design: .rounded))
                    .tracking(-0.6)
            case .foreignToNative:
                HStack(spacing: 1.5) {
                    Text(LueurCopy.Mode.Glyph.latin)
                        .font(.system(size: size * 0.66, weight: .semibold, design: .rounded))
                        .opacity(0.68)
                    Image(systemName: "arrow.right")
                        .font(.system(size: size * 0.42, weight: .bold))
                        .opacity(0.55)
                    Text(LueurCopy.Mode.Glyph.native)
                        .font(.system(size: size * 0.70, weight: .semibold))
                }
            case .nativeToForeign:
                HStack(spacing: 1.5) {
                    Text(LueurCopy.Mode.Glyph.native)
                        .font(.system(size: size * 0.66, weight: .semibold))
                        .opacity(0.68)
                    Image(systemName: "arrow.right")
                        .font(.system(size: size * 0.42, weight: .bold))
                        .opacity(0.55)
                    Text(LueurCopy.Mode.Glyph.latin)
                        .font(.system(size: size * 0.70, weight: .semibold, design: .rounded))
                }
            case .image:
                Image(systemName: "viewfinder")
                    .font(.system(size: size * 0.96, weight: .medium))
            }
        }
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
        let copy = LueurCopy.Preview.Word.self

        if key.isEmpty || key == copy.ephemeralHeadword {
            return WordResult(
                headword: copy.ephemeralHeadword,
                phonetic: copy.ephemeralPhonetic,
                senses: [
                    WordSense(partOfSpeech: copy.ephemeralPosAdj, meaning: copy.ephemeralMeaningAdj),
                    WordSense(partOfSpeech: copy.ephemeralPosNoun, meaning: copy.ephemeralMeaningNoun)
                ],
                exampleEn: copy.ephemeralExampleEn,
                exampleZh: copy.ephemeralExampleZh,
                highlightToken: copy.ephemeralHeadword
            )
        } else if key == copy.lueurHeadword {
            return WordResult(
                headword: copy.lueurHeadword,
                phonetic: copy.lueurPhonetic,
                senses: [
                    WordSense(partOfSpeech: copy.lueurPosNounF, meaning: copy.lueurMeaningNounF),
                    WordSense(partOfSpeech: copy.lueurPosFig, meaning: copy.lueurMeaningFig)
                ],
                exampleEn: copy.lueurExampleFr,
                exampleZh: copy.lueurExampleZh,
                highlightToken: copy.lueurHeadword
            )
        } else if key == copy.serendipityHeadword {
            return WordResult(
                headword: copy.serendipityHeadword,
                phonetic: copy.serendipityPhonetic,
                senses: [
                    WordSense(partOfSpeech: copy.ephemeralPosNoun, meaning: copy.serendipityMeaning)
                ],
                exampleEn: copy.serendipityExampleEn,
                exampleZh: copy.serendipityExampleZh,
                highlightToken: copy.serendipityHeadword
            )
        } else {
            return WordResult(
                headword: trimmed,
                phonetic: copy.prototypePhonetic,
                senses: [
                    WordSense(partOfSpeech: copy.prototypePosAI, meaning: copy.dynamicMeaning(for: trimmed)),
                    WordSense(partOfSpeech: copy.prototypePosContext, meaning: copy.prototypeContextMeaning)
                ],
                exampleEn: copy.dynamicExampleEn(for: trimmed),
                exampleZh: copy.prototypeExampleZh,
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
        let copy = LueurCopy.Preview.ForeignSentence.self

        if trimmed.isEmpty || trimmed.contains(copy.defaultTriggerPhrase) {
            return ForeignSentenceResult(
                sourceLang: LueurCopy.Language.englishShort,
                targetLang: targetLang,
                translation: copy.defaultTranslation,
                notes: [
                    (copy.note1Term, copy.note1Explanation),
                    (copy.note2Term, copy.note2Explanation)
                ]
            )
        }
        return ForeignSentenceResult(
            sourceLang: LueurCopy.Language.englishShort,
            targetLang: targetLang,
            translation: copy.dynamicTranslation(for: trimmed),
            notes: [
                (copy.dynamicNoteTerm, copy.dynamicNoteExplanation)
            ]
        )
    }
}

struct NativeExpressionResult: Sendable {
    let primary: String
    let alternatives: [String]

    static func preview(for text: String, tone: ExpressionTone) -> NativeExpressionResult {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let copy = LueurCopy.Preview.NativeExpression.self
        let isDefault = trimmed.isEmpty || trimmed.contains(copy.defaultTriggerKeyword)

        if isDefault {
            switch tone {
            case .natural:
                return NativeExpressionResult(
                    primary: copy.naturalPrimary,
                    alternatives: [copy.naturalAlt1, copy.naturalAlt2]
                )
            case .casual:
                return NativeExpressionResult(
                    primary: copy.casualPrimary,
                    alternatives: [copy.casualAlt1, copy.casualAlt2]
                )
            case .formal:
                return NativeExpressionResult(
                    primary: copy.formalPrimary,
                    alternatives: [copy.formalAlt1, copy.formalAlt2]
                )
            case .concise:
                return NativeExpressionResult(
                    primary: copy.concisePrimary,
                    alternatives: [copy.conciseAlt1, copy.conciseAlt2]
                )
            }
        }

        switch tone {
        case .natural:
            return NativeExpressionResult(
                primary: copy.dynamicNaturalPrimary(for: trimmed),
                alternatives: [copy.dynamicNaturalAlt1, copy.dynamicNaturalAlt2]
            )
        case .casual:
            return NativeExpressionResult(
                primary: copy.dynamicCasualPrimary(for: trimmed),
                alternatives: [copy.dynamicCasualAlt1]
            )
        case .formal:
            return NativeExpressionResult(
                primary: copy.dynamicFormalPrimary(for: trimmed),
                alternatives: [copy.dynamicFormalAlt1]
            )
        case .concise:
            return NativeExpressionResult(
                primary: copy.dynamicConcisePrimary(for: trimmed),
                alternatives: [copy.dynamicConciseAlt1]
            )
        }
    }
}

struct ImageTranslationResult: Sendable {
    let detectedSource: String
    let translation: String
    let blocks: [(original: String, translated: String)]

    static let sample = ImageTranslationResult(
        detectedSource: LueurCopy.Preview.ImageTranslation.detectedSource,
        translation: LueurCopy.Preview.ImageTranslation.translation,
        blocks: [
            (LueurCopy.Preview.ImageTranslation.block1Original, LueurCopy.Preview.ImageTranslation.block1Translated),
            (LueurCopy.Preview.ImageTranslation.block2Original, LueurCopy.Preview.ImageTranslation.block2Translated)
        ]
    )
}
