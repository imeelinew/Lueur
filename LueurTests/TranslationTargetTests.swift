import XCTest
@testable import Lueur

final class TranslationTargetTests: XCTestCase {
    @MainActor
    func testIndependentSelectionsFollowThePairByDefault() {
        let state = LueurState()
        let pair = TranslationTarget.pair(native: state.nativeLanguage, foreign: state.foreignLanguage)
        XCTAssertNotEqual(state.nativeLanguage, state.foreignLanguage)
        XCTAssertEqual(state.translationTarget(for: state.wordTargetLanguage), pair)
        XCTAssertEqual(state.translationTarget(for: state.translateTargetLanguage), pair)
        XCTAssertEqual(state.translationTarget(for: state.imageTargetLanguage), pair)

        state.setWordTarget(state.nativeLanguage)
        state.setTranslateTarget(.fr)
        state.setImageTarget(.ja)
        XCTAssertEqual(state.translationTarget(for: state.wordTargetLanguage), .fixed(state.nativeLanguage))
        XCTAssertEqual(state.translationTarget(for: state.translateTargetLanguage), .fixed(.fr))
        XCTAssertEqual(state.translationTarget(for: state.imageTargetLanguage), .fixed(.ja))

        state.setTranslateTarget(nil)
        XCTAssertEqual(state.translationTarget(for: state.translateTargetLanguage), pair)
        XCTAssertEqual(state.imageTargetLanguage, .ja)
    }

    func testRequestFieldsKeepFixedAndBidirectionalTargetsDistinct() {
        let pair = TranslationTarget.pair(native: .ja, foreign: .ko)
        XCTAssertEqual(pair.requestFields, ["target_lang": "auto", "native_lang": "ja", "foreign_lang": "ko"])
        XCTAssertEqual(TranslationTarget.fixed(.zhHant).requestFields, ["target_lang": "zh-Hant"])
        XCTAssertEqual(Set([pair, .fixed(.ja), .fixed(.ko), .pair(native: .ko, foreign: .ja)]).count, 4)
    }
}
