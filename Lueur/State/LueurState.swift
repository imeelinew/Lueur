import AppKit
import Observation
import SwiftUI

enum ConnectionTestState: Equatable, Sendable {
    case idle
    case testing
    case success(Int)
    case failure(String)
}

@Observable
@MainActor
final class LueurState {
    enum Phase: Equatable {
        case hidden
        case dock
        case capturing
        case expanded(LueurMode)
    }

    // Navigation & presentation
    var phase: Phase = .hidden
    var hoveredMode: LueurMode? = nil
    var keyboardFocusedMode: LueurMode? = nil
    var isPinned: Bool = false

    /// +1 when moving right across workspace tabs, -1 when moving left (drives synchronized directional slide).
    var transitionDirection: Int = 1

    // Language preferences
    var nativeLanguage: LueurLanguage {
        didSet { UserDefaults.standard.set(nativeLanguage.rawValue, forKey: Keys.nativeLanguage) }
    }
    var foreignLanguage: LueurLanguage {
        didSet { UserDefaults.standard.set(foreignLanguage.rawValue, forKey: Keys.foreignLanguage) }
    }
    var selectedTone: ExpressionTone {
        didSet { UserDefaults.standard.set(selectedTone.rawValue, forKey: Keys.selectedTone) }
    }
    var appearance: AppAppearance {
        didSet {
            UserDefaults.standard.set(appearance.rawValue, forKey: Keys.appearance)
            appearance.apply()
        }
    }
    var autoPrefillSelection: Bool {
        didSet { UserDefaults.standard.set(autoPrefillSelection, forKey: Keys.autoPrefillSelection) }
    }

    // OpenAI-Compatible LLM Configuration
    var llmBaseURL: String {
        didSet { UserDefaults.standard.set(llmBaseURL, forKey: Keys.llmBaseURL) }
    }
    var llmAPIKey: String {
        didSet { UserDefaults.standard.set(llmAPIKey, forKey: Keys.llmAPIKey) }
    }
    var llmModel: String {
        didSet { UserDefaults.standard.set(llmModel, forKey: Keys.llmModel) }
    }
    var temperaturePreset: TemperaturePreset {
        didSet { UserDefaults.standard.set(temperaturePreset.rawValue, forKey: Keys.temperaturePreset) }
    }
    var connectionTestState: ConnectionTestState = .idle

    // Mode 1: Word Lookup (starts completely clean — zero hardcoded demo copy)
    var wordQuery: String = Copy.empty
    var isWordReversed: Bool = false
    var wordResult: WordResult? = nil
    var isWordLoading: Bool = false
    var wordError: String? = nil

    // Mode 2: Merged Translation (Foreign <-> Native, with optional Tone when writing foreign)
    var translateInput: String = Copy.empty
    var isTranslateReversed: Bool = false
    var translateResult: TranslateResult? = nil
    var isTranslateLoading: Bool = false
    var translateError: String? = nil

    // Mode 3: Image Capture & Translation
    var capturedImage: NSImage? = nil
    var capturePixelSize: CGSize = .zero
    var capturePermissionMissing: Bool = false
    var imageResult: ImageTranslationResult? = nil
    var isImageLoading: Bool = false
    var imageError: String? = nil

    // Ephemeral toast feedback
    var copiedLabel: String? = nil

    // Controller callbacks
    var onRequestCapture: (() -> Void)?
    var onRequestDismiss: (() -> Void)?
    var onTogglePin: ((Bool) -> Void)?
    var onOpenSettings: ((SettingsTab?) -> Void)?

    @ObservationIgnored private var copiedClearTask: Task<Void, Never>?
    @ObservationIgnored private var wordTask: Task<Void, Never>?
    @ObservationIgnored private var translateTask: Task<Void, Never>?
    @ObservationIgnored private var imageTask: Task<Void, Never>?
    @ObservationIgnored private var connectionTask: Task<Void, Never>?
    @ObservationIgnored private var translateCache: [String: TranslateResult] = [:]

    private enum Keys {
        static let nativeLanguage = "Lueur.NativeLanguage"
        static let foreignLanguage = "Lueur.ForeignLanguage"
        static let selectedTone = "Lueur.SelectedTone"
        static let appearance = "Lueur.Appearance"
        static let autoPrefillSelection = "Lueur.AutoPrefillSelection"
        static let llmBaseURL = "Lueur.LLMBaseURL"
        static let llmAPIKey = "Lueur.LLMAPIKey"
        static let llmModel = "Lueur.LLMModel"
        static let temperaturePreset = "Lueur.TemperaturePreset"
    }

    init() {
        let defaults = UserDefaults.standard
        self.nativeLanguage = defaults.string(forKey: Keys.nativeLanguage)
            .flatMap(LueurLanguage.init(rawValue:)) ?? .zhHans
        self.foreignLanguage = defaults.string(forKey: Keys.foreignLanguage)
            .flatMap(LueurLanguage.init(rawValue:)) ?? .en
        self.selectedTone = defaults.string(forKey: Keys.selectedTone)
            .flatMap(ExpressionTone.init(rawValue:)) ?? .natural
        self.appearance = defaults.string(forKey: Keys.appearance)
            .flatMap(AppAppearance.init(rawValue:)) ?? .system
        self.autoPrefillSelection = defaults.object(forKey: Keys.autoPrefillSelection) as? Bool ?? true
        self.llmBaseURL = defaults.string(forKey: Keys.llmBaseURL) ?? Copy.text(.settingsBaseURLPlaceholder)
        self.llmAPIKey = defaults.string(forKey: Keys.llmAPIKey) ?? Copy.empty
        self.llmModel = defaults.string(forKey: Keys.llmModel) ?? Copy.text(.settingsModelNamePlaceholder)
        self.temperaturePreset = defaults.string(forKey: Keys.temperaturePreset)
            .flatMap(TemperaturePreset.init(rawValue:)) ?? .balanced
    }

    var llmConfiguration: LLMConfiguration {
        LLMConfiguration(
            baseURL: llmBaseURL,
            apiKey: llmAPIKey,
            model: llmModel,
            temperature: temperaturePreset.value
        )
    }

    var focusedDockMode: LueurMode? {
        hoveredMode ?? keyboardFocusedMode
    }

    var activeMode: LueurMode? {
        if case .expanded(let mode) = phase {
            return mode
        }
        return nil
    }

    var wordSourceLanguage: LueurLanguage {
        isWordReversed ? nativeLanguage : foreignLanguage
    }

    var wordTargetLanguage: LueurLanguage {
        isWordReversed ? foreignLanguage : nativeLanguage
    }

    var translateSourceLanguage: LueurLanguage {
        isTranslateReversed ? nativeLanguage : foreignLanguage
    }

    var translateTargetLanguage: LueurLanguage {
        isTranslateReversed ? foreignLanguage : nativeLanguage
    }

    // MARK: - Navigation & Mode Selection

    func moveDockFocus(delta: Int) {
        let modes = LueurMode.allCases
        let current = focusedDockMode ?? (delta > 0 ? modes.last! : modes.first!)
        guard let idx = modes.firstIndex(of: current) else { return }
        let nextIdx = (idx + delta + modes.count) % modes.count
        hoveredMode = nil
        withAnimation(.spring(response: 0.30, dampingFraction: 0.80)) {
            keyboardFocusedMode = modes[nextIdx]
        }
    }

    func selectMode(_ mode: LueurMode, fromExpandedBar: Bool = false) {
        // Live Caption button has no expanded UI by design.
        guard mode.hasExpandedWorkspace else {
            NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
            return
        }

        if mode == .image && !fromExpandedBar {
            onRequestCapture?()
            return
        }

        if let current = activeMode {
            guard current != mode else { return }
            transitionDirection = mode.workspaceIndex >= current.workspaceIndex ? 1 : -1
            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                phase = .expanded(mode)
            }
        } else {
            transitionDirection = 1
            withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                hoveredMode = nil
                keyboardFocusedMode = nil
                phase = .expanded(mode)
            }
        }
    }

    func returnToDock() {
        isPinned = false
        onTogglePin?(false)
        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
            phase = .dock
        }
    }

    // MARK: - Direction Switching

    func swapActiveDirection() {
        switch activeMode {
        case .word:
            swapWordDirection()
        case .translate:
            swapTranslateDirection()
        default:
            break
        }
    }

    func swapWordDirection() {
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
            isWordReversed.toggle()
        }
        if !wordQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            submitWordLookup()
        }
    }

    func swapTranslateDirection() {
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
            isTranslateReversed.toggle()
        }
        if !translateInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            submitTranslation()
        }
    }

    func selectTone(_ tone: ExpressionTone) {
        guard selectedTone != tone else { return }
        withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
            selectedTone = tone
        }
        if isTranslateReversed, !translateInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            submitTranslation()
        }
    }

    // MARK: - LLM Requests

    func submitWordLookup() {
        let trimmed = wordQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            clearWord()
            return
        }

        wordTask?.cancel()
        wordError = nil
        isWordLoading = true

        let source = wordSourceLanguage
        let target = wordTargetLanguage
        let config = llmConfiguration

        wordTask = Task { [weak self] in
            do {
                let result = try await LLMService.shared.lookupWord(
                    query: trimmed,
                    sourceLang: source,
                    targetLang: target,
                    config: config
                )
                guard !Task.isCancelled, let self else { return }
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                    self.wordResult = result
                    self.isWordLoading = false
                    self.wordError = nil
                }
            } catch is CancellationError {
                return
            } catch {
                guard let self else { return }
                withAnimation(.easeOut(duration: 0.18)) {
                    self.isWordLoading = false
                    self.wordError = error.localizedDescription
                }
            }
        }
    }

    func clearWord() {
        wordTask?.cancel()
        wordQuery = Copy.empty
        wordResult = nil
        wordError = nil
        isWordLoading = false
    }

    func submitTranslation() {
        let trimmed = translateInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            clearTranslate()
            return
        }

        let source = translateSourceLanguage
        let target = translateTargetLanguage
        let isToForeign = isTranslateReversed
        let tone = selectedTone
        let cacheKey = "\(source.rawValue)|\(target.rawValue)|\(isToForeign ? tone.rawValue : "read")|\(trimmed)"

        if let cached = translateCache[cacheKey] {
            translateTask?.cancel()
            withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                translateResult = cached
                translateError = nil
                isTranslateLoading = false
            }
            return
        }

        translateTask?.cancel()
        translateError = nil
        isTranslateLoading = true

        let config = llmConfiguration

        translateTask = Task { [weak self] in
            do {
                let result = try await LLMService.shared.translateText(
                    text: trimmed,
                    sourceLang: source,
                    targetLang: target,
                    isToForeign: isToForeign,
                    tone: tone,
                    config: config
                )
                guard !Task.isCancelled, let self else { return }
                self.translateCache[cacheKey] = result
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                    self.translateResult = result
                    self.isTranslateLoading = false
                    self.translateError = nil
                }
            } catch is CancellationError {
                return
            } catch {
                guard let self else { return }
                withAnimation(.easeOut(duration: 0.18)) {
                    self.isTranslateLoading = false
                    self.translateError = error.localizedDescription
                }
            }
        }
    }

    func clearTranslate() {
        translateTask?.cancel()
        translateInput = Copy.empty
        translateResult = nil
        translateError = nil
        isTranslateLoading = false
    }

    func submitImageTranslation() {
        guard let image = capturedImage else { return }

        imageTask?.cancel()
        imageError = nil
        isImageLoading = true

        let target = nativeLanguage
        let config = llmConfiguration

        imageTask = Task { [weak self] in
            do {
                let result = try await LLMService.shared.translateImage(
                    image: image,
                    targetLang: target,
                    config: config
                )
                guard !Task.isCancelled, let self else { return }
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                    self.imageResult = result
                    self.isImageLoading = false
                    self.imageError = nil
                }
            } catch is CancellationError {
                return
            } catch {
                guard let self else { return }
                withAnimation(.easeOut(duration: 0.18)) {
                    self.isImageLoading = false
                    self.imageError = error.localizedDescription
                }
            }
        }
    }

    func testLLMConnection() {
        connectionTask?.cancel()
        connectionTestState = .testing
        let config = llmConfiguration

        connectionTask = Task { [weak self] in
            do {
                let ms = try await LLMService.shared.testConnection(config: config)
                guard !Task.isCancelled, let self else { return }
                self.connectionTestState = .success(ms)
            } catch is CancellationError {
                return
            } catch {
                guard let self else { return }
                self.connectionTestState = .failure(error.localizedDescription)
            }
        }
    }

    // MARK: - Clipboard Feedback

    func copy(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        copiedClearTask?.cancel()
        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
            copiedLabel = text
        }
        copiedClearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.3))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.22)) {
                self?.copiedLabel = nil
            }
        }
    }
}
