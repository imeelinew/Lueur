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
