import SwiftUI

enum LueurMode: String, CaseIterable, Identifiable, Hashable, Sendable {
    case word
    case foreignToNative
    case nativeToForeign
    case image

    var id: String { rawValue }

    var label: String {
        switch self {
        case .word: "查词"
        case .foreignToNative: "读外文"
        case .nativeToForeign: "写外文"
        case .image: "译图"
        }
    }

    var keyHint: String {
        switch self {
        case .word: "1"
        case .foreignToNative: "2"
        case .nativeToForeign: "3"
        case .image: "4"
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
        case .natural: "Natural"
        case .casual: "Casual"
        case .formal: "Formal"
        case .concise: "Concise"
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
                Text("Aa")
                    .font(.system(size: size * 0.92, weight: .semibold, design: .rounded))
                    .tracking(-0.6)
            case .foreignToNative:
                HStack(spacing: 1.5) {
                    Text("A")
                        .font(.system(size: size * 0.66, weight: .semibold, design: .rounded))
                        .opacity(0.68)
                    Image(systemName: "arrow.right")
                        .font(.system(size: size * 0.42, weight: .bold))
                        .opacity(0.55)
                    Text("文")
                        .font(.system(size: size * 0.70, weight: .semibold))
                }
            case .nativeToForeign:
                HStack(spacing: 1.5) {
                    Text("文")
                        .font(.system(size: size * 0.66, weight: .semibold))
                        .opacity(0.68)
                    Image(systemName: "arrow.right")
                        .font(.system(size: size * 0.42, weight: .bold))
                        .opacity(0.55)
                    Text("A")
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

        if key.isEmpty || key == "ephemeral" {
            return WordResult(
                headword: "ephemeral",
                phonetic: "/ɪˈfem.ər.əl/",
                senses: [
                    WordSense(partOfSpeech: "adj.", meaning: "短暂的；转瞬即逝的；朝生暮死的"),
                    WordSense(partOfSpeech: "n.", meaning: "短暂存在的事物；蜉蝣类")
                ],
                exampleEn: "Liquid light feels ephemeral, shifting with every subtle motion.",
                exampleZh: "流动的光影转瞬即逝，随每一次细微移动而变化。",
                highlightToken: "ephemeral"
            )
        } else if key == "lueur" {
            return WordResult(
                headword: "lueur",
                phonetic: "/lɥœʁ/  · FR",
                senses: [
                    WordSense(partOfSpeech: "n.f.", meaning: "微光；隐约的光芒；一线光亮"),
                    WordSense(partOfSpeech: "fig.", meaning: "一丝希望；灵光一闪")
                ],
                exampleEn: "Une douce lueur glisse sous l'encoche de l'écran.",
                exampleZh: "一抹柔和的微光自屏幕刘海下方缓缓滑出。",
                highlightToken: "lueur"
            )
        } else if key == "serendipity" {
            return WordResult(
                headword: "serendipity",
                phonetic: "/ˌser.ənˈdɪp.ə.ti/",
                senses: [
                    WordSense(partOfSpeech: "n.", meaning: "意外发现珍奇事物的运气；机缘巧合")
                ],
                exampleEn: "Finding the right interaction felt like pure serendipity.",
                exampleZh: "找到恰如其分的交互方式，宛如一场纯粹的机缘巧合。",
                highlightToken: "serendipity"
            )
        } else {
            return WordResult(
                headword: trimmed,
                phonetic: "/ˈprəʊ.tə.taɪp/",
                senses: [
                    WordSense(partOfSpeech: "AI", meaning: "“\(trimmed)” 的实时释义将在此处流式呈现"),
                    WordSense(partOfSpeech: "ctx.", meaning: "支持单词、惯用短语与专业术语语境拆解")
                ],
                exampleEn: "Context-aware phrasing for “\(trimmed)” appears cleanly here.",
                exampleZh: "接入 AI 引擎后，将自动匹配最贴合语境的例句与释义。",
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
        if trimmed.isEmpty || trimmed.contains("Good design is as little design as possible") {
            return ForeignSentenceResult(
                sourceLang: "EN",
                targetLang: targetLang,
                translation: "好的设计是尽可能少的设计——它为内容留出呼吸的空间。",
                notes: [
                    ("as little … as possible", "极简克制的经典句式，强调“恰到好处而非堆砌”"),
                    ("room to breathe", "字面为呼吸空间，设计语境指视觉留白与松弛感")
                ]
            )
        }
        return ForeignSentenceResult(
            sourceLang: "EN",
            targetLang: targetLang,
            translation: "「\(trimmed)」的自然母语译文将在此作为视觉主角流式呈现。",
            notes: [
                ("语境微注", "遇到俚语或长难表达时，仅轻量点出 1–2 个关键处")
            ]
        )
    }
}

struct NativeExpressionResult: Sendable {
    let primary: String
    let alternatives: [String]

    static func preview(for text: String, tone: ExpressionTone) -> NativeExpressionResult {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let isDefault = trimmed.isEmpty || trimmed.contains("高保真原型")

        if isDefault {
            switch tone {
            case .natural:
                return NativeExpressionResult(
                    primary: "Let’s not lock down the interaction yet — let’s build a high-fidelity prototype first and see how it feels.",
                    alternatives: [
                        "Before committing to this flow, let’s spin up a quick prototype to test the feel.",
                        "Let’s keep the interaction flexible and feel it out with a live prototype first."
                    ]
                )
            case .casual:
                return NativeExpressionResult(
                    primary: "Don’t hardcode the interaction just yet — let’s throw together a quick prototype and feel it out.",
                    alternatives: [
                        "Let’s mock this up real quick first and see if the vibe is right.",
                        "Hold off on locking this in; let’s play with a prototype first."
                    ]
                )
            case .formal:
                return NativeExpressionResult(
                    primary: "Let us defer finalizing the interaction model until we evaluate a high-fidelity prototype.",
                    alternatives: [
                        "We should validate the tactile experience with a prototype before committing to implementation.",
                        "I recommend prototyping the interaction first to verify the design direction."
                    ]
                )
            case .concise:
                return NativeExpressionResult(
                    primary: "Prototype the interaction first — let’s feel it before locking it in.",
                    alternatives: [
                        "Let’s prototype and feel it out first.",
                        "Test the feel with a quick prototype first."
                    ]
                )
            }
        }

        switch tone {
        case .natural:
            return NativeExpressionResult(
                primary: "Natural idiomatic rendering of “\(trimmed)” ready to copy.",
                alternatives: [
                    "Alternative conversational phrasing for the same intent.",
                    "A slightly softer phrasing suitable for Slack or teammates."
                ]
            )
        case .casual:
            return NativeExpressionResult(
                primary: "Super relaxed, everyday way to say “\(trimmed)”.",
                alternatives: [
                    "Short spoken variant you’d actually use in chat."
                ]
            )
        case .formal:
            return NativeExpressionResult(
                primary: "Polished, professional expression of “\(trimmed)” for email or docs.",
                alternatives: [
                    "Executive-ready phrasing with clear, measured tone."
                ]
            )
        case .concise:
            return NativeExpressionResult(
                primary: "Tight, punchy version of “\(trimmed)”.",
                alternatives: [
                    "Minimal headline-style phrasing."
                ]
            )
        }
    }
}

struct ImageTranslationResult: Sendable {
    let detectedSource: String
    let translation: String
    let blocks: [(original: String, translated: String)]

    static let sample = ImageTranslationResult(
        detectedSource: "UI · EN → 简中",
        translation: "Liquid Glass 材质在界面表层折射背景光线，随指针移动实时响应，将视觉焦点毫无干扰地还给内容本身。",
        blocks: [
            ("Dynamic Refraction", "实时光学折射"),
            ("Quiet Guidance", "无言的视觉引导")
        ]
    )
}
