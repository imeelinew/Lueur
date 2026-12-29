import XCTest
@testable import Lueur

final class MarkdownResultTests: XCTestCase {
    func testPlainTextKeepsWhitespaceAndLineBreaks() {
        let source = "  清单\n第二行\n\n\nA & B  "
        XCTAssertEqual(String(MarkdownResult.render(source, size: 14).characters), source)
    }

    func testBilingualListKeepsInlineStyles() {
        let source = "- **查词**默认使用 `简体中文 ⇄ English`\n- *Translation*"
        let rendered = MarkdownResult.render(source, size: 14)
        XCTAssertEqual(String(rendered.characters), "• 查词默认使用 简体中文 ⇄ English\n• Translation")
        XCTAssertTrue(rendered.runs.contains { $0.inlinePresentationIntent == .stronglyEmphasized })
        XCTAssertTrue(rendered.runs.contains { $0.inlinePresentationIntent == .emphasized })
        XCTAssertTrue(rendered.runs.contains { $0.inlinePresentationIntent == .code })
    }

    func testBlocksPreserveLineBoundariesAndCode() {
        let source = "# Title\n\nFirst\nsecond\n\n1. One\n2. Two\n\n```swift\nlet x = **a**\n```"
        let rendered = MarkdownResult.render(source, size: 14)
        XCTAssertEqual(String(rendered.characters), "Title\n\nFirst\nsecond\n\n1. One\n2. Two\n\nlet x = **a**")
    }

    func testCJKStrongClosingPunctuationKeepsExactSpacing() {
        let rendered = MarkdownResult.render("**新图书馆周一开放。**读者可以预约。", size: 14)
        XCTAssertEqual(String(rendered.characters), "新图书馆周一开放。读者可以预约。")
        XCTAssertEqual(rendered.runs.first?.inlinePresentationIntent, .stronglyEmphasized)
        XCTAssertNil(rendered.runs.last?.inlinePresentationIntent)
        let code = MarkdownResult.render("`**示例。**正文`", size: 14)
        XCTAssertEqual(String(code.characters), "**示例。**正文")
    }

    func testLinkDestinations() {
        let rendered = MarkdownResult.render("[web](https://example.org) [file](file:///etc/hosts)", size: 14)
        XCTAssertEqual(rendered.runs.compactMap(\.link).map(\.scheme), ["https"])
    }
}
