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
    /// Preserves the active workspace across dismiss/reopen so hiding the panel never discards user context.
    var lastExpandedMode: LueurMode? = nil
    /// A new selection from the dock must not slide tabs in a still-departing workspace.
    private(set) var workspaceSession = UUID()
    var hoveredMode: LueurMode? = nil
    var keyboardFocusedMode: LueurMode? = nil
    var isPinned: Bool = false

    // Default target language & appearance preferences
    var defaultTargetLanguage: LueurLanguage {
        didSet {
            UserDefaults.standard.set(defaultTargetLanguage.rawValue, forKey: Keys.defaultTargetLanguage)
            guard oldValue != defaultTargetLanguage else { return }
            // Do not submit unsent drafts from Settings.
            if wordTargetLanguage == nil { resetWord() }
            if translateTargetLanguage == nil { resetTranslate() }
            if imageTargetLanguage == nil { resetImage() }
        }
    }
    var appearance: AppAppearance {
        didSet {
            UserDefaults.standard.set(appearance.rawValue, forKey: Keys.appearance)
            appearance.apply()
        }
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
    var llmReasoningEffort: LLMReasoningEffort {
        didSet { UserDefaults.standard.set(llmReasoningEffort.rawValue, forKey: Keys.llmReasoningEffort) }
    }
    var connectionTestState: ConnectionTestState = .idle

    // Mode 1: Word Lookup
    var wordQuery: String = Copy.empty {
        didSet {
            guard oldValue != wordQuery else { return }
            if isWordLoading || wordQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                resetWord()
            }
        }
    }
    var wordTargetLanguage: LueurLanguage?
    var wordResult: WordResult? = nil
    private(set) var wordResultQuery: String = Copy.empty
    var isWordLoading: Bool = false
    var wordError: String? = nil

    // Mode 2: Translation
    var translateInput: String = Copy.empty {
        didSet {
            guard oldValue != translateInput else { return }
            if isTranslateLoading || translateInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                resetTranslate()
            }
        }
    }
    var translateTargetLanguage: LueurLanguage?
    var translateResult: TranslateResult? = nil
    var isTranslateLoading: Bool = false
    var translateError: String? = nil

    // Mode 3: Image Translation
    var capturedImage: NSImage? = nil {
        didSet { resetImage() }
    }
    var imageTargetLanguage: LueurLanguage?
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
    @ObservationIgnored private var wordRequestID: UInt64 = 0
    private(set) var translateRequestID: UInt64 = 0
    @ObservationIgnored private var imageRequestID: UInt64 = 0
    @ObservationIgnored private var connectionRequestID: UInt64 = 0
    private struct TranslationCacheKey: Hashable {
        let target: LueurLanguage
        let baseURL: String
        let model: String
        let reasoningEffort: LLMReasoningEffort
        let text: String
    }
    @ObservationIgnored private var translateCache: [TranslationCacheKey: TranslateResult] = [:]

    private enum Keys {
        static let defaultTargetLanguage = "Lueur.DefaultTargetLanguage"
        static let appearance = "Lueur.Appearance"
        static let llmBaseURL = "Lueur.LLMBaseURL"
        static let llmAPIKey = "Lueur.LLMAPIKey"
        static let llmModel = "Lueur.LLMModel"
        static let llmReasoningEffort = "Lueur.LLMReasoningEffort"
    }

    private enum Defaults {
        static let baseURL = "https://api.openai.com/v1"
        static let model = "gpt-4o-mini"
        static let temperature: Double = 0.35
    }

    init() {
        let defaults = UserDefaults.standard
        self.defaultTargetLanguage = defaults.string(forKey: Keys.defaultTargetLanguage)
            .flatMap(LueurLanguage.init(rawValue:)) ?? .zhHans

        self.appearance = defaults.string(forKey: Keys.appearance)
            .flatMap(AppAppearance.init(rawValue:)) ?? .system
        self.llmBaseURL = defaults.string(forKey: Keys.llmBaseURL) ?? Defaults.baseURL
        self.llmAPIKey = defaults.string(forKey: Keys.llmAPIKey) ?? Copy.empty
        self.llmModel = defaults.string(forKey: Keys.llmModel) ?? Defaults.model
        self.llmReasoningEffort = defaults.string(forKey: Keys.llmReasoningEffort)
            .flatMap(LLMReasoningEffort.init(rawValue:)) ?? .automatic
    }

    var llmConfiguration: LLMConfiguration {
        LLMConfiguration(
            baseURL: llmBaseURL,
            apiKey: llmAPIKey,
            model: llmModel,
            temperature: Defaults.temperature,
            reasoningEffort: llmReasoningEffort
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

    var restorablePhase: Phase {
        lastExpandedMode.map { .expanded($0) } ?? .dock
    }

    /// Places the default target language first for fast one-click selection.
    var orderedTargetLanguages: [LueurLanguage] {
        var result: [LueurLanguage] = [defaultTargetLanguage]
        for lang in LueurLanguage.allCases where !result.contains(lang) {
            result.append(lang)
        }
        return result
    }

    /// A nil per-mode override follows the default target language from Settings.
    func resolvedTarget(for selection: LueurLanguage?) -> LueurLanguage {
        selection ?? defaultTargetLanguage
    }

    private static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let urlError = error as? URLError, urlError.code == .cancelled { return true }
        let nsError = error as NSError
        return nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled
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
        guard mode.hasExpandedWorkspace else { return }

        if mode == .image && !fromExpandedBar {
            onRequestCapture?()
            return
        }

        if let current = activeMode {
            guard current != mode else { return }
            lastExpandedMode = mode
            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                phase = .expanded(mode)
            }
        } else {
            workspaceSession = UUID()
            lastExpandedMode = mode
            withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                hoveredMode = nil
                keyboardFocusedMode = nil
                phase = .expanded(mode)
            }
        }
    }

    func returnToDock() {
        lastExpandedMode = nil
        isPinned = false
        onTogglePin?(false)
        withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
            phase = .dock
        }
    }

    // MARK: - Target Language Selection

    func setWordTarget(_ language: LueurLanguage) {
        guard language != resolvedTarget(for: wordTargetLanguage) else { return }
        wordTargetLanguage = language
        submitWordLookup(afterLanguageChange: true)
    }

    func setTranslateTarget(_ language: LueurLanguage) {
        guard language != resolvedTarget(for: translateTargetLanguage) else { return }
        translateTargetLanguage = language
        submitTranslation(afterLanguageChange: true)
    }

    func setImageTarget(_ language: LueurLanguage) {
        guard language != resolvedTarget(for: imageTargetLanguage) else { return }
        imageTargetLanguage = language
        submitImageTranslation(afterLanguageChange: true)
    }

    // MARK: - LLM Requests

    // Coalesce consecutive language picks, but keep manual submit and cache hits immediate.
    private static func waitForSelectionChange(_ changed: Bool) async throws {
        if changed { try await Task.sleep(for: .milliseconds(120)) }
        try Task.checkCancellation()
    }

    private func resetWord() {
        wordTask?.cancel()
        wordRequestID &+= 1
        wordResult = nil
        wordError = nil
        isWordLoading = false
        wordResultQuery = Copy.empty
    }

    func submitWordLookup(afterLanguageChange: Bool = false) {
        resetWord()
        let trimmed = wordQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let requestID = wordRequestID
        isWordLoading = true
        let target = resolvedTarget(for: wordTargetLanguage)
        let config = llmConfiguration

        wordTask = Task { [weak self] in
            do {
                try await Self.waitForSelectionChange(afterLanguageChange)
                let result = try await LLMService.shared.lookupWord(
                    query: trimmed,
                    target: target,
                    config: config
                )
                guard !Task.isCancelled, let self, self.wordRequestID == requestID else { return }
                self.wordResultQuery = trimmed
                self.wordResult = result
                self.isWordLoading = false
                self.wordError = nil
            } catch {
                guard let self, self.wordRequestID == requestID else { return }
                self.wordResult = nil
                self.isWordLoading = false
                if !Task.isCancelled && !Self.isCancellation(error) {
                    self.wordError = error.localizedDescription
                }
            }
        }
    }

    func clearWord() {
        if wordQuery.isEmpty { resetWord() }
        else { wordQuery = Copy.empty }
    }

    private func resetTranslate() {
        translateTask?.cancel()
        translateRequestID &+= 1
        translateResult = nil
        translateError = nil
        isTranslateLoading = false
    }

    func submitTranslation(afterLanguageChange: Bool = false) {
        resetTranslate()
        let trimmed = translateInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let target = resolvedTarget(for: translateTargetLanguage)
        let cacheKey = TranslationCacheKey(
            target: target,
            baseURL: llmBaseURL,
            model: llmModel,
            reasoningEffort: llmReasoningEffort,
            text: trimmed
        )

        if let cached = translateCache[cacheKey] {
            translateResult = cached
            return
        }

        let requestID = translateRequestID
        isTranslateLoading = true

        let config = llmConfiguration

        translateTask = Task { [weak self] in
            do {
                try await Self.waitForSelectionChange(afterLanguageChange)
                let result = try await LLMService.shared.translateText(
                    text: trimmed,
                    target: target,
                    config: config
                ) { [weak self] partial in
                    guard !Task.isCancelled, let self, self.translateRequestID == requestID else { return }
                    self.translateResult = .init(translation: partial)
                }
                guard !Task.isCancelled, let self, self.translateRequestID == requestID else { return }
                self.translateCache[cacheKey] = result
                self.translateResult = result
                self.isTranslateLoading = false
                self.translateError = nil
            } catch {
                guard let self, self.translateRequestID == requestID else { return }
                self.translateResult = nil
                self.isTranslateLoading = false
                if !Task.isCancelled && !Self.isCancellation(error) {
                    self.translateError = error.localizedDescription
                }
            }
        }
    }

    func clearTranslate() {
        if translateInput.isEmpty { resetTranslate() }
        else { translateInput = Copy.empty }
    }

    private func resetImage() {
        imageTask?.cancel()
        imageRequestID &+= 1
        imageResult = nil
        imageError = nil
        isImageLoading = false
    }

    func submitImageTranslation(afterLanguageChange: Bool = false) {
        resetImage()
        guard let image = capturedImage else { return }
        let requestID = imageRequestID
        isImageLoading = true
        let target = resolvedTarget(for: imageTargetLanguage)
        let config = llmConfiguration

        imageTask = Task { [weak self] in
            do {
                try await Self.waitForSelectionChange(afterLanguageChange)
                let result = try await LLMService.shared.translateImage(
                    image: image,
                    target: target,
                    config: config
                ) { [weak self] partial in
                    guard !Task.isCancelled, let self, self.imageRequestID == requestID else { return }
                    self.imageResult = .init(translation: partial)
                }
                guard !Task.isCancelled, let self, self.imageRequestID == requestID else { return }
                self.imageResult = result
                self.isImageLoading = false
                self.imageError = nil
            } catch {
                guard let self, self.imageRequestID == requestID else { return }
                self.imageResult = nil
                self.isImageLoading = false
                if !Task.isCancelled && !Self.isCancellation(error) {
                    self.imageError = error.localizedDescription
                }
            }
        }
    }

    func testLLMConnection() {
        connectionTask?.cancel()
        connectionRequestID &+= 1
        let requestID = connectionRequestID
        connectionTestState = .testing
        let config = llmConfiguration

        connectionTask = Task { [weak self] in
            do {
                let ms = try await LLMService.shared.testConnection(config: config)
                guard !Task.isCancelled, let self, self.connectionRequestID == requestID else { return }
                self.connectionTestState = .success(ms)
            } catch {
                guard !Task.isCancelled, !Self.isCancellation(error),
                      let self, self.connectionRequestID == requestID
                else { return }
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
