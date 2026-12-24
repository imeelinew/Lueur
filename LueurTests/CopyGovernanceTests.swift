import Foundation
import XCTest
@testable import Lueur

final class CopyGovernanceTests: XCTestCase {

    // MARK: - Production Codebase Enforcement

    func testNoHardcodedCopyOutsideCentralizedCopyDirectory() throws {
        let repoRoot = Self.repositoryRootURL()
        let sourceRoot = repoRoot.appendingPathComponent("Lueur")
        let copyDirectory = sourceRoot.appendingPathComponent("Copy").standardizedFileURL

        let swiftFiles = try Self.collectSwiftFiles(under: sourceRoot)
            .filter { !$0.standardizedFileURL.path.hasPrefix(copyDirectory.path + "/") }

        XCTAssertFalse(swiftFiles.isEmpty, "Expected Swift source files under Lueur/ to scan.")

        var violations: [CopyViolation] = []
        for fileURL in swiftFiles {
            let content = try String(contentsOf: fileURL, encoding: .utf8)
            let relativePath = fileURL.path.replacingOccurrences(of: repoRoot.path + "/", with: "")
            violations.append(contentsOf: CopyGovernanceScanner.scan(source: content, filePath: relativePath))
        }

        if !violations.isEmpty {
            let report = violations
                .map { "  - \($0.filePath):\($0.line) [\($0.rule)] \($0.snippet)" }
                .joined(separator: "\n")
            XCTFail(
                """
                Found \(violations.count) hardcoded copy violation(s) outside Lueur/Copy/.
                Move all user-facing text, labels, prompts, and alerts into Lueur/Copy/LueurCopy.swift:
                \(report)
                """
            )
        }
    }

    // MARK: - Scanner Self-Tests (Proves Violations Are Caught Accurately)

    func testScannerDetectsHardcodedTextAlertsAndMessages() {
        let badSource = """
        import SwiftUI
        import AppKit

        struct BadView: View {
            @State private var showAlert = false
            @State private var query = ""
            let hint = "硬编码提示文案"
            let errorMessage = "Something went wrong while translating"

            var body: some View {
                VStack {
                    Text("Hello")
                    Button("确定") {}
                    TextField("请输入内容", text: $query)
                    Toggle("Enable feature", isOn: .constant(true))
                }
                .alert("出错了", isPresented: $showAlert) {
                    Button("好的") {}
                }
                .confirmationDialog("Delete item?", isPresented: $showAlert) {}
                .help("Tooltip text")
            }

            func showNativeAlert() {
                let alert = NSAlert()
                alert.messageText = "Permission Required"
                alert.informativeText = "Please enable Screen Recording."
                alert.addButton(withTitle: "Open")
            }
        }
        """

        let violations = CopyGovernanceScanner.scan(source: badSource, filePath: "Sample/BadView.swift")

        let lines = Set(violations.map(\.line))
        XCTAssertTrue(lines.contains(7), "Should catch hardcoded CJK literal")
        XCTAssertTrue(lines.contains(8), "Should catch hardcoded English prose message")
        XCTAssertTrue(lines.contains(12), "Should catch Text(\"Hello\")")
        XCTAssertTrue(lines.contains(13), "Should catch Button(\"确定\")")
        XCTAssertTrue(lines.contains(14), "Should catch TextField(\"...\")")
        XCTAssertTrue(lines.contains(15), "Should catch Toggle(\"...\")")
        XCTAssertTrue(lines.contains(17), "Should catch .alert(\"...\")")
        XCTAssertTrue(lines.contains(20), "Should catch .confirmationDialog(\"...\")")
        XCTAssertTrue(lines.contains(21), "Should catch .help(\"...\")")
        XCTAssertTrue(lines.contains(26), "Should catch NSAlert.messageText")
        XCTAssertTrue(lines.contains(27), "Should catch NSAlert.informativeText")
        XCTAssertTrue(lines.contains(28), "Should catch NSAlert.addButton(withTitle:)")
    }

    func testScannerAllowsCentralizedCopyAndTechnicalIdentifiers() {
        let goodSource = """
        import SwiftUI

        // 中文注释应该被忽略，不算硬编码文案
        /* 多行注释里的 Text("忽略我") 也不应报错 */
        struct GoodView: View {
            @State private var showAlert = false
            @State private var query = ""
            private let defaultsKey = "Lueur.HotKeyCombo"
            private let voiceLocale = "en-US"

            var body: some View {
                VStack {
                    Image(systemName: "sparkles")
                    Label(LueurCopy.Mode.word, systemImage: "viewfinder")
                    Text(LueurCopy.Feedback.copied)
                    Button(LueurCopy.MenuBar.quit) {}
                    TextField(LueurCopy.empty, text: $query, prompt: Text(LueurCopy.Mode.Prompt.word))
                }
                .alert(LueurCopy.Alert.translationFailedTitle, isPresented: $showAlert) {
                    Button(LueurCopy.Alert.confirm) {}
                }
            }
        }
        """

        let violations = CopyGovernanceScanner.scan(source: goodSource, filePath: "Sample/GoodView.swift")
        XCTAssertTrue(violations.isEmpty, "Unexpected violations on valid code: \(violations)")
    }

    func testCentralizedCopyDefinitionsAreValid() {
        let requiredNonEmpty: [String] = [
            LueurCopy.App.name,
            LueurCopy.MenuBar.summon,
            LueurCopy.MenuBar.settings,
            LueurCopy.MenuBar.quit,
            LueurCopy.Mode.word,
            LueurCopy.Mode.foreignToNative,
            LueurCopy.Mode.nativeToForeign,
            LueurCopy.Mode.image,
            LueurCopy.Feedback.copied,
            LueurCopy.Settings.globalShortcut,
            LueurCopy.Alert.confirm,
            LueurCopy.Alert.cancel,
            LueurCopy.Alert.screenCapturePermissionTitle,
            LueurCopy.Alert.translationFailedTitle,
        ]

        for copy in requiredNonEmpty {
            XCTAssertFalse(copy.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }

        XCTAssertEqual(LueurCopy.Format.pixelDimensions(width: 420, height: 196), "420 × 196")
        XCTAssertEqual(LueurCopy.Format.languagePair(source: "EN", target: "简中"), "EN → 简中")
    }

    // MARK: - Helpers

    private static func repositoryRootURL(filePath: StaticString = #filePath) -> URL {
        URL(fileURLWithPath: "\(filePath)")
            .deletingLastPathComponent() // LueurTests/
            .deletingLastPathComponent() // repo root
    }

    private static func collectSwiftFiles(under directory: URL) throws -> [URL] {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var files: [URL] = []
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            files.append(url)
        }
        return files.sorted { $0.path < $1.path }
    }
}

// MARK: - Static Source Scanner

struct CopyViolation: Equatable {
    let filePath: String
    let line: Int
    let rule: String
    let snippet: String
}

enum CopyGovernanceScanner {
    /// SwiftUI / AppKit UI & alert APIs that must receive copy from `LueurCopy` rather than inline string literals.
    private static let uiAndAlertPatterns: [(name: String, regex: NSRegularExpression)] = {
        let specs: [(String, String)] = [
            (
                "Hardcoded SwiftUI UI Copy",
                #"\b(?:Text|Button|Section|Toggle|Picker|Label|Menu|NavigationLink|LabeledContent|GroupBox|TextField|SecureField|SettingsLink)\s*\(\s*(?:verbatim\s*:\s*)?""#
            ),
            (
                "Hardcoded Alert / Modifier Copy",
                #"\.(?:alert|confirmationDialog|navigationTitle|navigationSubtitle|help|accessibilityLabel|accessibilityHint)\s*\(\s*""#
            ),
            (
                "Hardcoded NSAlert Copy",
                #"(?:\.(?:messageText|informativeText)\s*=\s*"|\baddButton\s*\(\s*withTitle\s*:\s*")"#
            ),
            (
                "Raw NSLocalizedString Bypass",
                #"\bNSLocalizedString\s*\(\s*""#
            ),
        ]
        return specs.map { name, pattern in
            // swiftlint:disable:next force_try
            (name, try! NSRegularExpression(pattern: pattern, options: []))
        }
    }()

    private static let cjkRegex = try! NSRegularExpression(
        pattern: #"[\p{Han}\p{Hiragana}\p{Katakana}]"#,
        options: []
    )

    private static let multiWordEnglishProseRegex = try! NSRegularExpression(
        pattern: #"[A-Za-z]{2,}\s+[A-Za-z]{2,}"#,
        options: []
    )

    static func scan(source: String, filePath: String) -> [CopyViolation] {
        let stripped = stripCommentsPreservingLineNumbers(source)
        let originalLines = source.components(separatedBy: "\n")
        let strippedLines = stripped.components(separatedBy: "\n")

        var violations: [CopyViolation] = []
        var recordedKeys: Set<String> = []

        func record(line: Int, rule: String) {
            let key = "\(line)|\(rule)"
            guard !recordedKeys.contains(key) else { return }
            recordedKeys.insert(key)
            let raw = (line - 1 < originalLines.count) ? originalLines[line - 1] : ""
            violations.append(
                CopyViolation(
                    filePath: filePath,
                    line: line,
                    rule: rule,
                    snippet: raw.trimmingCharacters(in: .whitespaces)
                )
            )
        }

        // Rule 1: UI / Alert APIs with inline string literals (evaluated across stripped full source to catch multiline calls)
        let fullNSRange = NSRange(stripped.startIndex..<stripped.endIndex, in: stripped)
        for (ruleName, regex) in uiAndAlertPatterns {
            for match in regex.matches(in: stripped, options: [], range: fullNSRange) {
                guard let range = Range(match.range, in: stripped) else { continue }
                let line = lineNumber(at: range.lowerBound, in: stripped)
                record(line: line, rule: ruleName)
            }
        }

        // Rule 2 & 3: Inspect every Swift string literal outside comments
        for (index, lineText) in strippedLines.enumerated() {
            let lineNum = index + 1
            for literal in extractStringLiterals(from: lineText) {
                let nsRange = NSRange(literal.startIndex..<literal.endIndex, in: literal)
                if cjkRegex.firstMatch(in: literal, options: [], range: nsRange) != nil {
                    record(line: lineNum, rule: "Hardcoded CJK Copy Literal")
                } else if multiWordEnglishProseRegex.firstMatch(in: literal, options: [], range: nsRange) != nil {
                    record(line: lineNum, rule: "Hardcoded Natural-Language Copy Literal")
                }
            }
        }

        return violations.sorted { ($0.line, $0.rule) < ($1.line, $1.rule) }
    }

    private static func lineNumber(at index: String.Index, in text: String) -> Int {
        var count = 1
        var cursor = text.startIndex
        while cursor < index {
            if text[cursor] == "\n" { count += 1 }
            cursor = text.index(after: cursor)
        }
        return count
    }

    /// Removes `//` and nested `/* ... */` comments while respecting string literals and keeping `\n` intact.
    private static func stripCommentsPreservingLineNumbers(_ source: String) -> String {
        let chars = Array(source)
        var result: [Character] = []
        result.reserveCapacity(chars.count)

        var i = 0
        var inString = false
        var blockCommentDepth = 0

        while i < chars.count {
            let c = chars[i]
            let next: Character? = (i + 1 < chars.count) ? chars[i + 1] : nil

            if blockCommentDepth > 0 {
                if c == "/" && next == "*" {
                    blockCommentDepth += 1
                    i += 2
                } else if c == "*" && next == "/" {
                    blockCommentDepth -= 1
                    i += 2
                } else {
                    if c == "\n" { result.append("\n") }
                    i += 1
                }
                continue
            }

            if inString {
                result.append(c)
                if c == "\\" && next != nil {
                    result.append(next!)
                    i += 2
                    continue
                }
                if c == "\"" {
                    inString = false
                }
                i += 1
                continue
            }

            if c == "\"" {
                inString = true
                result.append(c)
                i += 1
                continue
            }

            if c == "/" && next == "/" {
                i += 2
                while i < chars.count && chars[i] != "\n" {
                    i += 1
                }
                continue
            }

            if c == "/" && next == "*" {
                blockCommentDepth = 1
                i += 2
                continue
            }

            result.append(c)
            i += 1
        }

        return String(result)
    }

    /// Extracts unescaped contents of double-quoted string literals on a single line.
    private static func extractStringLiterals(from line: String) -> [String] {
        let chars = Array(line)
        var literals: [String] = []
        var i = 0

        while i < chars.count {
            if chars[i] == "\"" {
                i += 1
                var current: [Character] = []
                while i < chars.count {
                    let c = chars[i]
                    if c == "\\" && i + 1 < chars.count {
                        current.append(c)
                        current.append(chars[i + 1])
                        i += 2
                        continue
                    }
                    if c == "\"" {
                        i += 1
                        break
                    }
                    current.append(c)
                    i += 1
                }
                literals.append(String(current))
            } else {
                i += 1
            }
        }
        return literals
    }
}
