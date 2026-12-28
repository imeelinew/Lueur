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

    // Default language & appearance preferences
    var nativeLanguage: LueurLanguage {
        didSet {
            UserDefaults.standard.set(nativeLanguage.rawValue, forKey: Keys.nativeLanguage)
            if nativeLanguage == foreignLanguage {
                foreignLanguage = LueurLanguage.foreignChoices.contains(oldValue) && oldValue != nativeLanguage
                    ? oldValue : nativeLanguage.defaultForeignLanguage
            }
        }
    }
    var foreignLanguage: LueurLanguage {
        didSet { UserDefaults.standard.set(foreignLanguage.rawValue, forKey: Keys.foreignLanguage) }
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
    var connectionTestState: ConnectionTestState = .idle

    // Mode 1: Word Lookup
    var wordQuery: String = Copy.empty
    var wordTargetLanguage: LueurLanguage?
    var wordResult: WordResult? = nil
    private(set) var wordResultQuery: String = Copy.empty
    var isWordLoading: Bool = false
    var wordError: String? = nil

    // Mode 2: Translation
    var translateInput: String = Copy.empty
    var translateTargetLanguage: LueurLanguage?
    var translateResult: TranslateResult? = nil
    var isTranslateLoading: Bool = false
    var translateError: String? = nil

    // Mode 3: Image Translation
    var capturedImage: NSImage? = nil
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
    @ObservationIgnored private var translateRequestID: UInt64 = 0
    @ObservationIgnored private var imageRequestID: UInt64 = 0
    @ObservationIgnored private var connectionRequestID: UInt64 = 0
    private struct TranslationCacheKey: Hashable {
        let target: TranslationTarget
        let text: String
    }
    @ObservationIgnored private var translateCache: [TranslationCacheKey: TranslateResult] = [:]

    private enum Keys {
        static let nativeLanguage = "Lueur.NativeLanguage"
        static let foreignLanguage = "Lueur.ForeignLanguage"
        static let appearance = "Lueur.Appearance"
        static let llmBaseURL = "Lueur.LLMBaseURL"
        static let llmAPIKey = "Lueur.LLMAPIKey"
        static let llmModel = "Lueur.LLMModel"
    }

    private enum Defaults {
        static let baseURL = "https://api.openai.com/v1"
        static let model = "gpt-4o-mini"
        static let temperature: Double = 0.35
    }

    init() {
        let defaults = UserDefaults.standard
        let savedNative = defaults.string(forKey: Keys.nativeLanguage)
            .flatMap(LueurLanguage.init(rawValue:)) ?? .zhHans
        let savedForeign = defaults.string(forKey: Keys.foreignLanguage)
            .flatMap(LueurLanguage.init(rawValue:)) ?? .en

        self.nativeLanguage = savedNative
        self.foreignLanguage = savedForeign == savedNative ? savedNative.defaultForeignLanguage : savedForeign

        self.appearance = defaults.string(forKey: Keys.appearance)
            .flatMap(AppAppearance.init(rawValue:)) ?? .system
        self.llmBaseURL = defaults.string(forKey: Keys.llmBaseURL) ?? Defaults.baseURL
        self.llmAPIKey = defaults.string(forKey: Keys.llmAPIKey) ?? Copy.empty
        self.llmModel = defaults.string(forKey: Keys.llmModel) ?? Defaults.model
    }

    var llmConfiguration: LLMConfiguration {
        LLMConfiguration(
            baseURL: llmBaseURL,
            apiKey: llmAPIKey,
            model: llmModel,
            temperature: Defaults.temperature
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

    /// Places the user's native & default foreign language first for fast one-click selection.
    var orderedTargetLanguages: [LueurLanguage] {
        var result: [LueurLanguage] = [nativeLanguage]
        if !result.contains(foreignLanguage) {
            result.append(foreignLanguage)
        }
        for lang in LueurLanguage.allCases where !result.contains(lang) {
            result.append(lang)
        }
        return result
    }

    /// A nil selection follows the current language pair. Explicit targets stay fixed.
    func translationTarget(for selection: LueurLanguage?) -> TranslationTarget {
        selection.map(TranslationTarget.fixed) ?? .pair(native: nativeLanguage, foreign: foreignLanguage)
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

    func setWordTarget(_ language: LueurLanguage?) {
        guard language != wordTargetLanguage else { return }
        withAnimation(.spring(response: 0.26, dampingFraction: 0.84)) {
            wordTargetLanguage = language
        }
        if !wordQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            submitWordLookup()
        }
    }

    func setTranslateTarget(_ language: LueurLanguage?) {
        guard language != translateTargetLanguage else { return }
        withAnimation(.spring(response: 0.26, dampingFraction: 0.84)) {
            translateTargetLanguage = language
        }
        if !translateInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            submitTranslation()
        }
    }

    func setImageTarget(_ language: LueurLanguage?) {
        guard language != imageTargetLanguage else { return }
        withAnimation(.spring(response: 0.26, dampingFraction: 0.84)) {
            imageTargetLanguage = language
        }
        if capturedImage != nil {
            submitImageTranslation()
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
        wordRequestID &+= 1
        let requestID = wordRequestID
        wordError = nil
        isWordLoading = true

        let target = translationTarget(for: wordTargetLanguage)
        let config = llmConfiguration

        wordTask = Task { [weak self] in
            do {
                let result = try await LLMService.shared.lookupWord(
                    query: trimmed,
                    target: target,
                    config: config
                )
                guard !Task.isCancelled, let self, self.wordRequestID == requestID else { return }
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                    self.wordResultQuery = trimmed
                    self.wordResult = result
                    self.isWordLoading = false
                    self.wordError = nil
                }
            } catch {
                guard !Task.isCancelled, !Self.isCancellation(error),
                      let self, self.wordRequestID == requestID
                else { return }
                withAnimation(.easeOut(duration: 0.18)) {
                    self.isWordLoading = false
                    self.wordError = error.localizedDescription
                }
            }
        }
    }

    func clearWord() {
        wordTask?.cancel()
        wordRequestID &+= 1
        wordQuery = Copy.empty
        wordResult = nil
        wordResultQuery = Copy.empty
        wordError = nil
        isWordLoading = false
    }

    func submitTranslation() {
        let trimmed = translateInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            clearTranslate()
            return
        }

        let target = translationTarget(for: translateTargetLanguage)
        let cacheKey = TranslationCacheKey(target: target, text: trimmed)

        if let cached = translateCache[cacheKey] {
            translateTask?.cancel()
            translateRequestID &+= 1
            withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                translateResult = cached
                translateError = nil
                isTranslateLoading = false
            }
            return
        }

        translateTask?.cancel()
        translateRequestID &+= 1
        let requestID = translateRequestID
        translateError = nil
        isTranslateLoading = true

        let config = llmConfiguration

        translateTask = Task { [weak self] in
            do {
                let result = try await LLMService.shared.translateText(
                    text: trimmed,
                    target: target,
                    config: config
                )
                guard !Task.isCancelled, let self, self.translateRequestID == requestID else { return }
                self.translateCache[cacheKey] = result
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                    self.translateResult = result
                    self.isTranslateLoading = false
                    self.translateError = nil
                }
            } catch {
                guard !Task.isCancelled, !Self.isCancellation(error),
                      let self, self.translateRequestID == requestID
                else { return }
                withAnimation(.easeOut(duration: 0.18)) {
                    self.isTranslateLoading = false
                    self.translateError = error.localizedDescription
                }
            }
        }
    }

    func clearTranslate() {
        translateTask?.cancel()
        translateRequestID &+= 1
        translateInput = Copy.empty
        translateResult = nil
        translateError = nil
        isTranslateLoading = false
    }

    func submitImageTranslation() {
        guard let image = capturedImage else { return }

        imageTask?.cancel()
        imageRequestID &+= 1
        let requestID = imageRequestID
        imageError = nil
        isImageLoading = true

        let target = translationTarget(for: imageTargetLanguage)
        let config = llmConfiguration

        imageTask = Task { [weak self] in
            do {
                let result = try await LLMService.shared.translateImage(
                    image: image,
                    target: target,
                    config: config
                )
                guard !Task.isCancelled, let self, self.imageRequestID == requestID else { return }
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                    self.imageResult = result
                    self.isImageLoading = false
                    self.imageError = nil
                }
            } catch {
                guard !Task.isCancelled, !Self.isCancellation(error),
                      let self, self.imageRequestID == requestID
                else { return }
                withAnimation(.easeOut(duration: 0.18)) {
                    self.isImageLoading = false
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
