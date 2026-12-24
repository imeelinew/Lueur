import Foundation
import XCTest
@testable import Lueur

final class CopyGovernanceTests: XCTestCase {

    // MARK: - 1. Zero Hardcoded Copy Across ALL Swift Files in Lueur/

    func testNoHardcodedCopyInAnySwiftFile() throws {
        let repoRoot = Self.repositoryRootURL()
        let sourceRoot = repoRoot.appendingPathComponent("Lueur")
        let swiftFiles = try Self.collectSwiftFiles(under: sourceRoot)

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
                Found \(violations.count) hardcoded copy violation(s) in Swift source code.
                All user-facing copy, labels, prompts, and alerts must live exclusively in Lueur/Copy/LueurCopy.strings \
                and be referenced via Copy.text(.key) / Copy.format(.key, ...):
                \(report)
                """
            )
        }
    }

    // MARK: - 2. Strict 1-to-1 Bijection Between CopyKey and LueurCopy.strings

    func testCopyStringsCatalogMatchesCopyKeyExactly() throws {
        let stringsURL = Self.repositoryRootURL()
            .appendingPathComponent("Lueur/Copy/LueurCopy.strings")

        XCTAssertTrue(FileManager.default.fileExists(atPath: stringsURL.path), "LueurCopy.strings is missing.")

        let rawContent = try String(contentsOf: stringsURL, encoding: .utf8)
        let rawData = try Data(contentsOf: stringsURL)

        // Check duplicate keys in raw .strings file (PropertyListSerialization silently overwrites duplicates)
        let duplicateKeys = Self.findDuplicateKeys(inStringsFile: rawContent)
        XCTAssertTrue(
            duplicateKeys.isEmpty,
            "Duplicate keys found in LueurCopy.strings: \(duplicateKeys.joined(separator: ", "))"
        )

        // Parse with Foundation's native .strings parser
        let plist = try PropertyListSerialization.propertyList(from: rawData, options: [], format: nil)
        guard let table = plist as? [String: String] else {
            XCTFail("LueurCopy.strings did not parse as a [String: String] dictionary.")
            return
        }

        let declaredKeys = Set(CopyKey.allCases.map(\.rawValue))
        let catalogKeys = Set(table.keys)

        let missingInStrings = declaredKeys.subtracting(catalogKeys).sorted()
        XCTAssertTrue(
            missingInStrings.isEmpty,
            "CopyKey cases missing from LueurCopy.strings:\n  - \(missingInStrings.joined(separator: "\n  - "))"
        )

        let orphanInStrings = catalogKeys.subtracting(declaredKeys).sorted()
        XCTAssertTrue(
            orphanInStrings.isEmpty,
            "Orphan keys in LueurCopy.strings not declared in CopyKey:\n  - \(orphanInStrings.joined(separator: "\n  - "))"
        )

        let emptyValues = table
            .filter { $0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .map(\.key)
            .sorted()
        XCTAssertTrue(
            emptyValues.isEmpty,
            "Empty copy values in LueurCopy.strings: \(emptyValues.joined(separator: ", "))"
        )

        // Verify runtime bundle resolution for every single CopyKey
        for key in CopyKey.allCases {
            let resolved = Copy.text(key)
            XCTAssertEqual(
                resolved,
                table[key.rawValue],
                "Runtime bundle resolution mismatch for key '\(key.rawValue)'. Ensure LueurCopy.strings is in Copy Bundle Resources."
            )
        }
    }

    // MARK: - 3. Scanner Self-Tests (Proves Hardcoded Copy Fails Loudly)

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

    func testScannerAllowsCopyKeyLookupsAndTechnicalIdentifiers() {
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
                    Label(Copy.text(.modeWordLabel), systemImage: "viewfinder")
                    Text(Copy.text(.feedbackCopied))
                    Button(Copy.text(.menubarQuit)) {}
                    TextField(Copy.empty, text: $query, prompt: Text(Copy.text(.modePromptWord)))
                }
                .alert(Copy.text(.alertTranslationFailedTitle), isPresented: $showAlert) {
                    Button(Copy.text(.alertConfirm)) {}
                }
            }
        }
        """

        let violations = CopyGovernanceScanner.scan(source: goodSource, filePath: "Sample/GoodView.swift")
        XCTAssertTrue(violations.isEmpty, "Unexpected violations on valid code: \(violations)")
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

    private static func findDuplicateKeys(inStringsFile content: String) -> [String] {
        let regex = try! NSRegularExpression(pattern: #"^\s*"([^"]+)"\s*="#, options: [.anchorsMatchLines])
        let fullRange = NSRange(content.startIndex..<content.endIndex, in: content)
        var seen: Set<String> = []
        var duplicates: Set<String> = []

        for match in regex.matches(in: content, options: [], range: fullRange) {
            guard let range = Range(match.range(at: 1), in: content) else { continue }
            let key = String(content[range])
            if !seen.insert(key).inserted {
                duplicates.insert(key)
            }
        }
        return duplicates.sorted()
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

        // Rule 1: UI / Alert APIs with inline string literals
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
