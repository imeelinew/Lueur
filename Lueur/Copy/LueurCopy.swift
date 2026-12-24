import Foundation

/// Single source of truth for all user-facing copy, labels, prompts, alerts, and preview text in Lueur.
/// Hardcoding user-facing copy outside `Lueur/Copy/` is forbidden and enforced by `CopyGovernanceTests`.
enum LueurCopy {
    static let empty = ""

    enum App {
        static let name = "Lueur"
    }

    enum MenuBar {
        static let summon = "呼出 Lueur"
        static let settings = "设置…"
        static let quit = "退出 Lueur"
    }

    enum Mode {
        static let word = "查词"
        static let foreignToNative = "读外文"
        static let nativeToForeign = "写外文"
        static let image = "译图"

        enum KeyHint {
            static let word = "1"
            static let foreignToNative = "2"
            static let nativeToForeign = "3"
            static let image = "4"
        }

        enum Glyph {
            static let word = "Aa"
            static let latin = "A"
            static let native = "文"
        }

        enum Prompt {
            static let word = "Aa"
            static let foreignToNative = "A → 文"
            static let nativeToForeign = "文 → A"
        }
    }

    enum Tone {
        static let natural = "Natural"
        static let casual = "Casual"
        static let formal = "Formal"
        static let concise = "Concise"
    }

    enum Feedback {
        static let copied = "已复制"
    }

    enum Capture {
        static let escapeBadge = "⎋"
        static let simulatedPreviewTitle = "Dynamic Refraction"
    }

    enum Settings {
        enum Section {
            static let shortcut = "呼出快捷键"
            static let language = "语言"
            static let experience = "体验"
        }

        static let globalShortcut = "全局呼出"
        static let recordingShortcut = "按下组合键…"
        static let nativeLanguage = "母语"
        static let defaultForeignLanguage = "默认外语"
        static let hapticFeedback = "触控板微触觉反馈"
        static let autoPrefillSelection = "自动带入选中文本"
    }

    enum Language {
        static let simplifiedChineseName = "简体中文"
        static let traditionalChineseName = "繁體中文"
        static let japaneseName = "日本語"
        static let englishName = "English"
        static let frenchName = "Français"

        static let simplifiedChineseShort = "简中"
        static let traditionalChineseShort = "繁中"
        static let japaneseShort = "日"
        static let englishShort = "EN"
        static let japaneseForeignShort = "JA"
        static let frenchShort = "FR"
    }

    enum Alert {
        static let confirm = "好"
        static let cancel = "取消"
        static let openSystemSettings = "前往系统设置"

        static let screenCapturePermissionTitle = "需要屏幕录制权限"
        static let screenCapturePermissionMessage = "开启后即可框选屏幕任意区域进行译图。"

        static let shortcutConflictTitle = "快捷键已被占用"
        static let shortcutConflictMessage = "请换一组不冲突的组合键。"

        static let translationFailedTitle = "暂时无法翻译"
        static let translationFailedMessage = "请检查网络或 AI 引擎配置后重试。"
    }

    enum KeyName {
        static let control = "⌃"
        static let option = "⌥"
        static let shift = "⇧"
        static let command = "⌘"
        static let space = "Space"
        static let returnKey = "↩"
        static let tab = "⇥"
        static let escape = "⎋"
        static let delete = "⌫"
        static let keyPrefix = "Key"

        static func fallback(code: UInt32) -> String {
            "\(keyPrefix)\(code)"
        }
    }

    enum Format {
        static let middleDot = "·"
        static let senseSeparator = "；"

        static func languagePair(source: String, target: String) -> String {
            "\(source) → \(target)"
        }

        static func pixelDimensions(width: Int, height: Int) -> String {
            "\(width) × \(height)"
        }

        static func senseLine(partOfSpeech: String, meaning: String) -> String {
            "\(partOfSpeech) \(meaning)"
        }
    }

    /// Prototype / offline preview copy (removed or replaced when live AI engine is connected).
    enum Preview {
        static let defaultWordQuery = "ephemeral"
        static let defaultForeignInput = "Good design is as little design as possible — it leaves room for the content to breathe."
        static let defaultNativeInput = "这个交互先别写死，我们先跑个高保真原型看看手感。"

        enum Word {
            static let ephemeralHeadword = "ephemeral"
            static let ephemeralPhonetic = "/ɪˈfem.ər.əl/"
            static let ephemeralPosAdj = "adj."
            static let ephemeralMeaningAdj = "短暂的；转瞬即逝的；朝生暮死的"
            static let ephemeralPosNoun = "n."
            static let ephemeralMeaningNoun = "短暂存在的事物；蜉蝣类"
            static let ephemeralExampleEn = "Liquid light feels ephemeral, shifting with every subtle motion."
            static let ephemeralExampleZh = "流动的光影转瞬即逝，随每一次细微移动而变化。"

            static let lueurHeadword = "lueur"
            static let lueurPhonetic = "/lɥœʁ/  · FR"
            static let lueurPosNounF = "n.f."
            static let lueurMeaningNounF = "微光；隐约的光芒；一线光亮"
            static let lueurPosFig = "fig."
            static let lueurMeaningFig = "一丝希望；灵光一闪"
            static let lueurExampleFr = "Une douce lueur glisse sous l'encoche de l'écran."
            static let lueurExampleZh = "一抹柔和的微光自屏幕刘海下方缓缓滑出。"

            static let serendipityHeadword = "serendipity"
            static let serendipityPhonetic = "/ˌser.ənˈdɪp.ə.ti/"
            static let serendipityMeaning = "意外发现珍奇事物的运气；机缘巧合"
            static let serendipityExampleEn = "Finding the right interaction felt like pure serendipity."
            static let serendipityExampleZh = "找到恰如其分的交互方式，宛如一场纯粹的机缘巧合。"

            static let prototypePhonetic = "/ˈprəʊ.tə.taɪp/"
            static let prototypePosAI = "AI"
            static let prototypePosContext = "ctx."
            static let prototypeContextMeaning = "支持单词、惯用短语与专业术语语境拆解"
            static let prototypeExampleZh = "接入 AI 引擎后，将自动匹配最贴合语境的例句与释义。"

            static func dynamicMeaning(for term: String) -> String {
                "“\(term)” 的实时释义将在此处流式呈现"
            }

            static func dynamicExampleEn(for term: String) -> String {
                "Context-aware phrasing for “\(term)” appears cleanly here."
            }
        }

        enum ForeignSentence {
            static let defaultTriggerPhrase = "Good design is as little design as possible"
            static let defaultTranslation = "好的设计是尽可能少的设计——它为内容留出呼吸的空间。"
            static let note1Term = "as little … as possible"
            static let note1Explanation = "极简克制的经典句式，强调“恰到好处而非堆砌”"
            static let note2Term = "room to breathe"
            static let note2Explanation = "字面为呼吸空间，设计语境指视觉留白与松弛感"

            static let dynamicNoteTerm = "语境微注"
            static let dynamicNoteExplanation = "遇到俚语或长难表达时，仅轻量点出 1–2 个关键处"

            static func dynamicTranslation(for text: String) -> String {
                "「\(text)」的自然母语译文将在此作为视觉主角流式呈现。"
            }
        }

        enum NativeExpression {
            static let defaultTriggerKeyword = "高保真原型"

            static let naturalPrimary = "Let’s not lock down the interaction yet — let’s build a high-fidelity prototype first and see how it feels."
            static let naturalAlt1 = "Before committing to this flow, let’s spin up a quick prototype to test the feel."
            static let naturalAlt2 = "Let’s keep the interaction flexible and feel it out with a live prototype first."

            static let casualPrimary = "Don’t hardcode the interaction just yet — let’s throw together a quick prototype and feel it out."
            static let casualAlt1 = "Let’s mock this up real quick first and see if the vibe is right."
            static let casualAlt2 = "Hold off on locking this in; let’s play with a prototype first."

            static let formalPrimary = "Let us defer finalizing the interaction model until we evaluate a high-fidelity prototype."
            static let formalAlt1 = "We should validate the tactile experience with a prototype before committing to implementation."
            static let formalAlt2 = "I recommend prototyping the interaction first to verify the design direction."

            static let concisePrimary = "Prototype the interaction first — let’s feel it before locking it in."
            static let conciseAlt1 = "Let’s prototype and feel it out first."
            static let conciseAlt2 = "Test the feel with a quick prototype first."

            static func dynamicNaturalPrimary(for text: String) -> String {
                "Natural idiomatic rendering of “\(text)” ready to copy."
            }
            static let dynamicNaturalAlt1 = "Alternative conversational phrasing for the same intent."
            static let dynamicNaturalAlt2 = "A slightly softer phrasing suitable for Slack or teammates."

            static func dynamicCasualPrimary(for text: String) -> String {
                "Super relaxed, everyday way to say “\(text)”."
            }
            static let dynamicCasualAlt1 = "Short spoken variant you’d actually use in chat."

            static func dynamicFormalPrimary(for text: String) -> String {
                "Polished, professional expression of “\(text)” for email or docs."
            }
            static let dynamicFormalAlt1 = "Executive-ready phrasing with clear, measured tone."

            static func dynamicConcisePrimary(for text: String) -> String {
                "Tight, punchy version of “\(text)”."
            }
            static let dynamicConciseAlt1 = "Minimal headline-style phrasing."
        }

        enum ImageTranslation {
            static let detectedSource = "UI · EN → 简中"
            static let translation = "Liquid Glass 材质在界面表层折射背景光线，随指针移动实时响应，将视觉焦点毫无干扰地还给内容本身。"
            static let block1Original = "Dynamic Refraction"
            static let block1Translated = "实时光学折射"
            static let block2Original = "Quiet Guidance"
            static let block2Translated = "无言的视觉引导"
        }
    }
}
