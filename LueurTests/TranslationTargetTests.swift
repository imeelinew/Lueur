import XCTest
@testable import Lueur

final class TranslationTargetTests: XCTestCase {
    @MainActor
    func testModesFollowDefaultTargetUntilOverriddenIndependently() {
        let state = LueurState()
        let savedDefault = state.defaultTargetLanguage
        defer { state.defaultTargetLanguage = savedDefault }

        state.defaultTargetLanguage = .zhHans
        XCTAssertEqual(state.resolvedTarget(for: state.wordTargetLanguage), .zhHans)
        XCTAssertEqual(state.resolvedTarget(for: state.translateTargetLanguage), .zhHans)
        XCTAssertEqual(state.resolvedTarget(for: state.imageTargetLanguage), .zhHans)

        state.setWordTarget(.en)
        state.setTranslateTarget(.fr)
        state.setImageTarget(.ja)
        XCTAssertEqual(state.resolvedTarget(for: state.wordTargetLanguage), .en)
        XCTAssertEqual(state.resolvedTarget(for: state.translateTargetLanguage), .fr)
        XCTAssertEqual(state.resolvedTarget(for: state.imageTargetLanguage), .ja)

        // Changing the default target orders it first without overwriting explicit mode choices.
        state.defaultTargetLanguage = .ko
        XCTAssertEqual(state.orderedTargetLanguages.first, .ko)
        XCTAssertEqual(state.resolvedTarget(for: state.translateTargetLanguage), .fr)
    }

    func testReasoningEffortMapsStandardOpenAIValuesAndOmitsDefault() {
        XCTAssertNil(LLMReasoningEffort.automatic.requestValue)
        XCTAssertEqual(LLMReasoningEffort.none.requestValue, "none")
        XCTAssertEqual(LLMReasoningEffort.low.requestValue, "low")
        XCTAssertEqual(LLMReasoningEffort.medium.requestValue, "medium")
        XCTAssertEqual(LLMReasoningEffort.high.requestValue, "high")
    }
}

final class TranslationInterruptionTests: XCTestCase {
    @MainActor
    func testSwitchInvalidatesVisibleTranslationBeforeNextRequest() {
        let state = LueurState()
        state.translateInput = "sample"
        state.translateResult = .init(translation: "old")
        let next: LueurLanguage = state.defaultTargetLanguage == .fr ? .ja : .fr
        state.setTranslateTarget(next)
        XCTAssertNil(state.translateResult)
        XCTAssertTrue(state.isTranslateLoading)
        let id = state.translateRequestID
        state.setTranslateTarget(next)
        XCTAssertEqual(state.translateRequestID, id)

        state.translateResult = .init(translation: "partial")
        state.translateInput = "another draft"
        XCTAssertNil(state.translateResult)
        XCTAssertFalse(state.isTranslateLoading)
        XCTAssertNotEqual(state.translateRequestID, id)
    }

    @MainActor
    func testClearingDuringRequestsAndChangingLanguagesDoesNotLeaveStaleState() {
        let state = LueurState()
        state.wordQuery = "word"
        state.translateInput = "sentence"
        state.submitWordLookup()
        state.submitTranslation()
        state.translateResult = .init(translation: "partial")
        state.wordQuery = ""
        state.translateInput = "  \n"
        XCTAssertFalse(state.isWordLoading)
        XCTAssertFalse(state.isTranslateLoading)
        XCTAssertNil(state.translateResult)
        state.setWordTarget(.de)
        state.setTranslateTarget(.de)
        XCTAssertFalse(state.isWordLoading)
        XCTAssertFalse(state.isTranslateLoading)
    }

    func testStreamPreservesWhitespaceAndSkipsReasoningAndOtherChoices() throws {
        var stream = TranslationStream()
        XCTAssertFalse(try stream.consume(#"{"choices":[{"delta":{"reasoning_content":"hidden"}}]}"#))
        XCTAssertEqual(stream.text, "")
        XCTAssertFalse(try stream.consume(#"{"choices":[{"index":1,"delta":{"content":"skip"}},{"index":0,"delta":{"content":"**你好"}}]}"#))
        XCTAssertEqual(stream.text, "**你好")
        XCTAssertFalse(try stream.consume(#"{"choices":[{"delta":{"content":"**\n\n  🌏"}}]}"#))
        XCTAssertTrue(try stream.consume("[DONE]"))
        XCTAssertEqual(try stream.completedText(), "**你好**\n\n  🌏")
    }

    func testIncompleteAndFailedStreamsCannotBeCachedAsSuccess() throws {
        var stream = TranslationStream()
        _ = try stream.consume(#"{"choices":[{"delta":{"content":"partial"}}]}"#)
        XCTAssertThrowsError(try stream.completedText())
        XCTAssertThrowsError(try stream.consume(#"{"choices":[{"finish_reason":"length"}]}"#))
        XCTAssertThrowsError(try stream.consume(#"{"error":{"message":"provider failed"}}"#))
        XCTAssertThrowsError(try stream.consume("{"))
        var empty = TranslationStream()
        _ = try empty.consume("[DONE]")
        XCTAssertThrowsError(try empty.completedText())
    }

    func testOpeningDelimiterWaitsForContentWithoutLosingFormatting() throws {
        var stream = TranslationStream()
        _ = try stream.consume(#"{"choices":[{"delta":{"content":"**"}}]}"#)
        XCTAssertFalse(stream.hasVisibleContent)
        _ = try stream.consume(#"{"choices":[{"delta":{"content":"标题**"}}]}"#)
        XCTAssertTrue(stream.hasVisibleContent)
        _ = try stream.consume("[DONE]")
        XCTAssertEqual(try stream.completedText(), "**标题**")
    }

    func testFinishReasonCanCompleteLastContentChunk() throws {
        var stream = TranslationStream()
        XCTAssertTrue(try stream.consume(#"{"choices":[{"delta":{"content":[{"text":"ok"}]},"finish_reason":"stop"}]}"#))
        XCTAssertEqual(try stream.completedText(), "ok")
    }
}
