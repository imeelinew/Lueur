import AppKit
import Foundation

enum LLMReasoningEffort: String, CaseIterable, Identifiable, Hashable, Sendable {
    case automatic
    case none
    case low
    case medium
    case high

    var id: String { rawValue }

    /// Standard OpenAI-compatible `reasoning_effort` value, or `nil` to omit the field entirely.
    var requestValue: String? {
        switch self {
        case .automatic: nil
        case .none: "none"
        case .low: "low"
        case .medium: "medium"
        case .high: "high"
        }
    }

    var displayName: String {
        switch self {
        case .automatic: Copy.text(.settingsReasoningDefault)
        case .none: Copy.text(.settingsReasoningNone)
        case .low: Copy.text(.settingsReasoningLow)
        case .medium: Copy.text(.settingsReasoningMedium)
        case .high: Copy.text(.settingsReasoningHigh)
        }
    }
}

struct LLMConfiguration: Equatable, Sendable {
    let baseURL: String
    let apiKey: String
    let model: String
    let temperature: Double
    let reasoningEffort: LLMReasoningEffort

    init(
        baseURL: String,
        apiKey: String,
        model: String,
        temperature: Double,
        reasoningEffort: LLMReasoningEffort = .automatic
    ) {
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.model = model
        self.temperature = temperature
        self.reasoningEffort = reasoningEffort
    }

    var isConfigured: Bool {
        let trimmedURL = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedModel = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedURL.isEmpty, !trimmedModel.isEmpty else { return false }
        if isLocalEndpoint(trimmedURL) {
            return true
        }
        return !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func isLocalEndpoint(_ raw: String) -> Bool {
        guard let host = URL(string: raw)?.host?.lowercased() else { return false }
        return host == "localhost" || host == "127.0.0.1" || host == "::1"
    }
}

enum LLMServiceError: LocalizedError, Sendable {
    case notConfigured
    case invalidBaseURL
    case httpStatus(Int, String?)
    case providerError(String)
    case emptyResponse
    case invalidJSON
    case incompleteResponse

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return Copy.text(.modeErrorModelNotConfigured)
        case .invalidBaseURL:
            return Copy.text(.errorInvalidBaseURL)
        case .httpStatus(let code, let detail):
            if let detail, !detail.isEmpty {
                return "\(Copy.format(.errorHTTPStatusFormat, code)) · \(detail)"
            }
            return Copy.format(.errorHTTPStatusFormat, code)
        case .providerError(let detail):
            return detail
        case .emptyResponse:
            return Copy.text(.errorEmptyResponse)
        case .incompleteResponse:
            return Copy.text(.errorIncompleteResponse)
        case .invalidJSON:
            return Copy.text(.errorInvalidJSON)
        }
    }
}

typealias TranslationUpdate = @MainActor @Sendable (String) -> Void

final class LLMService: Sendable {
    static let shared = LLMService()

    private static let promptsResourceName = "Prompts"
    private static let promptsResourceExt = "json"
    private static let chatCompletionsPath = "chat/completions"
    private static let bearerPrefix = "Bearer"
    private static let postMethod = "POST"
    private static let authHeader = "Authorization"
    private static let contentTypeHeader = "Content-Type"
    private static let jsonContentType = "application/json"

    private let session: URLSession
    private let prompts: [String: String]

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 45
        config.timeoutIntervalForResource = 300
        self.session = URLSession(configuration: config)
        self.prompts = Self.loadPrompts()
    }

    // MARK: - Public API

    func testConnection(config: LLMConfiguration) async throws -> Int {
        guard config.isConfigured else { throw LLMServiceError.notConfigured }
        let started = ContinuousClock.now
        let systemPrompt = prompts["connection_test"] ?? Copy.empty
        _ = try await sendTextCompletion(
            config: config,
            systemPrompt: systemPrompt,
            userContent: "ping",
            maxTokens: 256,
            allowReasoningFallback: true
        )
        let elapsed = ContinuousClock.now - started
        let ms = Int(elapsed.components.seconds * 1000)
            + Int(elapsed.components.attoseconds / 1_000_000_000_000_000)
        return max(1, ms)
    }

    func lookupWord(
        query: String,
        target: LueurLanguage,
        config: LLMConfiguration
    ) async throws -> WordResult {
        guard config.isConfigured else { throw LLMServiceError.notConfigured }
        let systemPrompt = prompts["word_lookup"] ?? Copy.empty
        let userContent = encodeJSONPayload([
            "query": query,
            "target_lang": target.llmCode,
        ])
        let raw = try await sendTextCompletion(
            config: config,
            systemPrompt: systemPrompt,
            userContent: userContent,
            maxTokens: nil,
            allowReasoningFallback: false
        )
        let dto = try decodeJSON(WordResponseDTO.self, from: raw)
        let senses = dto.senses.map { WordSense(partOfSpeech: $0.pos, meaning: $0.meaning) }
        return WordResult(
            headword: dto.headword.isEmpty ? query : dto.headword,
            phonetic: dto.phonetic ?? Copy.empty,
            senses: senses,
            exampleSource: dto.exampleSource ?? Copy.empty,
            exampleTarget: dto.exampleTarget ?? Copy.empty,
            highlightToken: dto.highlightToken ?? dto.headword
        )
    }

    func translateText(
        text: String,
        target: LueurLanguage,
        config: LLMConfiguration,
        onUpdate: @escaping TranslationUpdate
    ) async throws -> TranslateResult {
        guard config.isConfigured else { throw LLMServiceError.notConfigured }
        let systemPrompt = prompts["translate"] ?? Copy.empty
        let payload = [
            "text": text,
            "target_lang": target.llmCode,
        ]
        let raw = try await sendTextCompletion(
            config: config,
            systemPrompt: systemPrompt,
            userContent: encodeJSONPayload(payload),
            maxTokens: nil,
            allowReasoningFallback: false,
            onUpdate: onUpdate
        )
        return TranslateResult(translation: raw)
    }

    @MainActor
    func translateImage(
        image: NSImage,
        target: LueurLanguage,
        config: LLMConfiguration,
        onUpdate: @escaping TranslationUpdate
    ) async throws -> ImageTranslationResult {
        guard config.isConfigured else { throw LLMServiceError.notConfigured }
        // Drawing-backed NSImages may invoke main-actor drawing closures when rasterized.
        guard let tiff = image.tiffRepresentation,
              let dataURL = await encodeImageAsJPEGDataURL(tiff) else {
            throw LLMServiceError.emptyResponse
        }
        let systemPrompt = prompts["translate_image"] ?? Copy.empty
        let instruction = encodeJSONPayload(["target_lang": target.llmCode])

        let requestBody = ChatRequest<VisionMessage>(
            model: config.model.trimmingCharacters(in: .whitespacesAndNewlines),
            temperature: config.temperature,
            maxTokens: nil,
            reasoningEffort: config.reasoningEffort.requestValue,
            messages: [
                .text(role: "system", content: systemPrompt),
                .multimodal(role: "user", text: instruction, imageURL: dataURL),
            ]
        )
        let raw = try await executeRequest(
            config: config, body: requestBody, allowReasoningFallback: false, onUpdate: onUpdate
        )
        return ImageTranslationResult(translation: raw)
    }

    // MARK: - HTTP Transport

    private func sendTextCompletion(
        config: LLMConfiguration,
        systemPrompt: String,
        userContent: String,
        maxTokens: Int?,
        allowReasoningFallback: Bool,
        onUpdate: TranslationUpdate? = nil
    ) async throws -> String {
        let body = ChatRequest(
            model: config.model.trimmingCharacters(in: .whitespacesAndNewlines),
            temperature: config.temperature,
            maxTokens: maxTokens,
            reasoningEffort: config.reasoningEffort.requestValue,
            messages: [
                TextMessage(role: "system", content: systemPrompt),
                TextMessage(role: "user", content: userContent),
            ]
        )
        return try await executeRequest(
            config: config,
            body: body,
            allowReasoningFallback: allowReasoningFallback,
            onUpdate: onUpdate
        )
    }

    private func executeRequest<Message: Encodable>(
        config: LLMConfiguration,
        body: ChatRequest<Message>,
        allowReasoningFallback: Bool,
        onUpdate: TranslationUpdate? = nil
    ) async throws -> String {
        let endpoint = try resolveEndpointURL(baseURL: config.baseURL)
        var request = URLRequest(url: endpoint)
        request.httpMethod = Self.postMethod
        request.setValue(Self.jsonContentType, forHTTPHeaderField: Self.contentTypeHeader)

        let trimmedKey = config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedKey.isEmpty {
            request.setValue("\(Self.bearerPrefix) \(trimmedKey)", forHTTPHeaderField: Self.authHeader)
        }
        try Task.checkCancellation()
        if let onUpdate {
            var streaming = body
            streaming.stream = true
            request.httpBody = try JSONEncoder().encode(streaming)
            do {
                return try await receiveTranslation(request, onUpdate: onUpdate)
            } catch LLMServiceError.httpStatus(let status, let detail)
                where [400, 422, 501].contains(status) && detail?.localizedCaseInsensitiveContains("stream") == true {
                // Retry only explicit stream rejection, never a partially delivered translation.
                try Task.checkCancellation()
            }
        }
        request.httpBody = try JSONEncoder().encode(body)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw LLMServiceError.emptyResponse
        }
        guard (200...299).contains(http.statusCode) else {
            let detail = extractAPIErrorMessage(from: data)
            throw LLMServiceError.httpStatus(http.statusCode, detail)
        }

        return try decodeCompletion(data, allowReasoningFallback: allowReasoningFallback)
    }

    private func receiveTranslation(_ request: URLRequest, onUpdate: TranslationUpdate) async throws -> String {
        let (bytes, response) = try await session.bytes(for: request)
        defer { bytes.task.cancel() }
        guard let http = response as? HTTPURLResponse else { throw LLMServiceError.emptyResponse }
        return try await withTaskCancellationHandler {
            var stream = TranslationStream()
            var json = Data()
            var nextUpdate = ContinuousClock.now
            let success = (200...299).contains(http.statusCode)
            for try await line in bytes.lines {
                try Task.checkCancellation()
                if success, line.hasPrefix("data:") {
                    let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                    if payload.isEmpty { continue }
                    if try stream.consume(payload) { break }
                    if ContinuousClock.now >= nextUpdate, stream.hasVisibleContent {
                        await onUpdate(stream.text)
                        nextUpdate = .now + .milliseconds(50)
                    }
                } else if !success || !stream.started {
                    json.append(contentsOf: line.utf8)
                }
            }
            try Task.checkCancellation()
            guard success else {
                throw LLMServiceError.httpStatus(http.statusCode, extractAPIErrorMessage(from: json))
            }
            // Some providers ignore stream=true and send an ordinary completion.
            if !stream.started, !json.isEmpty {
                return try decodeCompletion(json, allowReasoningFallback: false)
            }
            return try stream.completedText()
        } onCancel: {
            bytes.task.cancel()
        }
    }

    private func decodeCompletion(_ data: Data, allowReasoningFallback: Bool) throws -> String {
        // Some OpenAI-compatible proxies return HTTP 200 with an error payload instead of choices.
        if let providerError = extractAPIErrorMessage(from: data), !providerError.isEmpty {
            throw LLMServiceError.providerError(providerError)
        }

        let decoded = try JSONDecoder().decode(ChatCompletionResponse.self, from: data)
        if let reason = decoded.choices.first?.finishReason, reason == "length" || reason == "content_filter" {
            throw LLMServiceError.incompleteResponse
        }
        if let message = decoded.choices.first?.message {
            let content = message.resolvedText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !content.isEmpty {
                return content
            }
            if allowReasoningFallback,
               let reasoning = message.reasoningContent?.trimmingCharacters(in: .whitespacesAndNewlines),
               !reasoning.isEmpty
            {
                return reasoning
            }
        }
        throw LLMServiceError.emptyResponse
    }

    private func resolveEndpointURL(baseURL: String) throws -> URL {
        let trimmed = baseURL
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !trimmed.isEmpty, var url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              url.host != nil
        else {
            throw LLMServiceError.invalidBaseURL
        }
        let normalizedPath = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if !normalizedPath.hasSuffix(Self.chatCompletionsPath) {
            url.appendPathComponent(Self.chatCompletionsPath)
        }
        return url
    }

    private func extractAPIErrorMessage(from data: Data) -> String? {
        if let envelope = try? JSONDecoder().decode(APIErrorEnvelope.self, from: data),
           let msg = envelope.resolvedMessage, !msg.isEmpty
        {
            return msg
        }
        return nil
    }

    // MARK: - JSON & Resource Helpers

    private static func loadPrompts() -> [String: String] {
        guard let url = Bundle.main.url(
            forResource: promptsResourceName,
            withExtension: promptsResourceExt
        ),
            let data = try? Data(contentsOf: url),
            let decoded = try? JSONDecoder().decode([String: String].self, from: data)
        else {
            return [:]
        }
        return decoded
    }

    private func encodeJSONPayload(_ dict: [String: String]) -> String {
        guard let data = try? JSONEncoder().encode(dict),
              let str = String(data: data, encoding: .utf8)
        else {
            return Copy.empty
        }
        return str
    }

    private func decodeJSON<T: Decodable>(_ type: T.Type, from raw: String) throws -> T {
        let cleaned = stripMarkdownCodeFences(raw)
        if let data = cleaned.data(using: .utf8),
           let parsed = try? JSONDecoder().decode(type, from: data)
        {
            return parsed
        }
        if let firstBrace = cleaned.firstIndex(of: "{"),
           let lastBrace = cleaned.lastIndex(of: "}"),
           firstBrace <= lastBrace
        {
            let slice = String(cleaned[firstBrace...lastBrace])
            if let data = slice.data(using: .utf8),
               let parsed = try? JSONDecoder().decode(type, from: data)
            {
                return parsed
            }
        }
        throw LLMServiceError.invalidJSON
    }

    private func stripMarkdownCodeFences(_ text: String) -> String {
        var result = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if result.hasPrefix("```") {
            if let newline = result.firstIndex(of: "\n") {
                result = String(result[result.index(after: newline)...])
            }
            if result.hasSuffix("```") {
                result = String(result.dropLast(3))
            }
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func encodeImageAsJPEGDataURL(_ tiff: Data) async -> String? {
        guard let bitmap = NSBitmapImageRep(data: tiff),
              let jpeg = bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.78])
        else {
            return nil
        }
        let prefix = "data:image/jpeg;base64,"
        return prefix + jpeg.base64EncodedString()
    }
}

// MARK: - OpenAI Wire DTOs

private struct ChatRequest<Message: Encodable>: Encodable {
    var stream: Bool?
    let model: String
    let temperature: Double
    let maxTokens: Int?
    let reasoningEffort: String?
    let messages: [Message]

    enum CodingKeys: String, CodingKey {
        case model, temperature, messages, stream
        case maxTokens = "max_tokens"
        case reasoningEffort = "reasoning_effort"
    }
}

private struct TextMessage: Encodable {
    let role: String
    let content: String
}

private enum VisionMessage: Encodable {
    case text(role: String, content: String)
    case multimodal(role: String, text: String, imageURL: String)

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .text(let role, let content):
            try container.encode(role, forKey: .role)
            try container.encode(content, forKey: .content)
        case .multimodal(let role, let text, let imageURL):
            try container.encode(role, forKey: .role)
            let parts: [VisionPart] = [
                .text(text),
                .imageURL(imageURL),
            ]
            try container.encode(parts, forKey: .content)
        }
    }

    enum CodingKeys: String, CodingKey {
        case role, content
    }
}

private enum VisionPart: Encodable {
    case text(String)
    case imageURL(String)

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .text(let value):
            try container.encode("text", forKey: .type)
            try container.encode(value, forKey: .text)
        case .imageURL(let url):
            try container.encode("image_url", forKey: .type)
            try container.encode(ImageURLPayload(url: url), forKey: .imageURL)
        }
    }

    enum CodingKeys: String, CodingKey {
        case type, text
        case imageURL = "image_url"
    }
}

private struct ImageURLPayload: Encodable {
    let url: String
}

private struct ChatCompletionResponse: Decodable {
    let choices: [Choice]

    struct Choice: Decodable {
        let message: Message
        let finishReason: String?

        enum CodingKeys: String, CodingKey {
            case message
            case finishReason = "finish_reason"
        }
    }

    struct Message: Decodable {
        let content: MessageContent?
        let reasoningContent: String?

        var resolvedText: String {
            content?.text ?? Copy.empty
        }

        enum CodingKeys: String, CodingKey {
            case content
            case reasoningContent = "reasoning_content"
        }
    }

    enum MessageContent: Decodable {
        case text(String)
        case parts([Part])

        struct Part: Decodable {
            let text: String?
        }

        var text: String {
            switch self {
            case .text(let s): return s
            case .parts(let items): return items.compactMap(\.text).joined()
            }
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let str = try? container.decode(String.self) {
                self = .text(str)
            } else if let arr = try? container.decode([Part].self) {
                self = .parts(arr)
            } else {
                self = .text(Copy.empty)
            }
        }
    }
}

private struct APIErrorEnvelope: Decodable {
    let error: ErrorPayload?
    let message: String?
    let detail: String?

    var resolvedMessage: String? {
        if let msg = error?.message, !msg.isEmpty { return msg }
        if let msg = message, !msg.isEmpty { return msg }
        if let msg = detail, !msg.isEmpty { return msg }
        return nil
    }

    enum ErrorPayload: Decodable {
        case object(String?)
        case string(String)

        var message: String? {
            switch self {
            case .object(let s): return s
            case .string(let s): return s
            }
        }

        private enum Keys: String, CodingKey { case message }

        init(from decoder: Decoder) throws {
            if let single = try? decoder.singleValueContainer(),
               let str = try? single.decode(String.self)
            {
                self = .string(str)
                return
            }
            let keyed = try decoder.container(keyedBy: Keys.self)
            self = .object(try keyed.decodeIfPresent(String.self, forKey: .message))
        }
    }
}

private struct WordResponseDTO: Decodable {
    let headword: String
    let phonetic: String?
    let senses: [SenseDTO]
    let exampleSource: String?
    let exampleTarget: String?
    let highlightToken: String?

    struct SenseDTO: Decodable {
        let pos: String
        let meaning: String
    }

    enum CodingKeys: String, CodingKey {
        case headword, phonetic, senses
        case exampleSource = "example_source"
        case exampleTarget = "example_target"
        case highlightToken = "highlight_token"
    }
}

/// Accumulate only visible choice-zero content. An unexpected EOF must never populate the cache.
struct TranslationStream {
    private(set) var text = ""
    private(set) var started = false
    private var finished = false

    // Avoid replacing the loading indicator with a lone Markdown delimiter.
    var hasVisibleContent: Bool {
        text.contains { !$0.isWhitespace && !"*_#->`~".contains($0) }
    }

    private struct Chunk: Decodable {
        let choices: [Choice]?
        let error: APIErrorEnvelope.ErrorPayload?

        struct Choice: Decodable {
            let index: Int?
            let delta: ChatCompletionResponse.Message?
            let finishReason: String?

            enum CodingKeys: String, CodingKey {
                case delta, index
                case finishReason = "finish_reason"
            }
        }
    }

    mutating func consume(_ payload: String) throws -> Bool {
        started = true
        if payload == "[DONE]" {
            finished = true
            return true
        }
        guard let chunk = try? JSONDecoder().decode(Chunk.self, from: Data(payload.utf8)) else {
            throw LLMServiceError.invalidJSON
        }
        if let error = chunk.error {
            throw LLMServiceError.providerError(error.message ?? Copy.text(.errorInvalidJSON))
        }
        guard let choices = chunk.choices else { throw LLMServiceError.invalidJSON }
        guard let choice = choices.first(where: { ($0.index ?? 0) == 0 }) else { return false }
        if let reason = choice.finishReason, !reason.isEmpty, reason != "stop" {
            throw LLMServiceError.incompleteResponse
        }
        if let content = choice.delta?.resolvedText { text += content }
        finished = choice.finishReason == "stop"
        return finished
    }

    func completedText() throws -> String {
        guard finished else { throw LLMServiceError.incompleteResponse }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw LLMServiceError.emptyResponse
        }
        return text
    }
}
