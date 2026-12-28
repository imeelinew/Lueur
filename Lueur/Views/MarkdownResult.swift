import SwiftUI

/// Keep the entire result selectable as one string. SwiftUI handles inline
/// emphasis and links, but needs explicit separators for Markdown blocks.
enum MarkdownResult {
    static func render(_ source: String, size: CGFloat) -> AttributedString {
        guard let parsed = try? AttributedString(markdown: source),
              parsed.runs.contains(where: { run in
                  if run.link != nil || run.imageURL != nil { return true }
                  if let inline = run.inlinePresentationIntent, inline != .softBreak { return true }
                  return run.presentationIntent?.components.contains {
                      if case .paragraph = $0.kind { return false }
                      return true
                  } == true
              }) else { return AttributedString(source) }

        var output = AttributedString()
        var previous: PresentationIntent?
        for run in parsed.runs {
            let block = run.presentationIntent
            let components = block?.components ?? []
            if block != previous {
                if previous != nil {
                    output += AttributedString(separator(from: previous, to: block))
                }
                output += AttributedString(prefix(for: block))
                previous = block
            }

            let inline = run.inlinePresentationIntent
            if inline == .softBreak || inline == .lineBreak {
                output += AttributedString("\n")
                continue
            }

            var text = AttributedString(parsed[run.range])
            text.presentationIntent = nil
            if let link = run.link, !["https", "http", "mailto"].contains(link.scheme?.lowercased() ?? "") {
                text.link = nil
            }
            var code = inline?.contains(.code) == true
            for component in components {
                switch component.kind {
                case .header(let level):
                    text.font = .system(size: size + CGFloat(max(1, 6 - 2 * level)), weight: .semibold)
                case .codeBlock:
                    code = true
                    if text.characters.last == "\n" { text.characters.removeLast() }
                case .blockQuote:
                    text.foregroundColor = .secondary
                case .tableHeaderRow:
                    text.font = .system(size: size, weight: .semibold)
                default: break
                }
            }
            if code {
                text.font = .system(size: size - 1, design: .monospaced)
                text.backgroundColor = .primary.opacity(0.08)
            }
            output += text
        }
        return output.characters.isEmpty ? AttributedString(source) : output
    }

    private static func separator(from previous: PresentationIntent?, to next: PresentationIntent?) -> String {
        guard let next else { return "\n" }
        if case .tableCell(let column) = next.components.first?.kind {
            return column > 0 ? "  │  " : "\n"
        }
        let sharesContainer = next.components.last?.identity == previous?.components.last?.identity
        return sharesContainer ? "\n" : "\n\n"
    }

    private static func prefix(for block: PresentationIntent?) -> String {
        guard let components = block?.components else { return "" }
        var prefix = ""
        var marker = ""
        var ordered = false
        for component in components.reversed() {
            switch component.kind {
            case .blockQuote: prefix += "▏ "
            case .orderedList: ordered = true
            case .unorderedList: ordered = false
            case .listItem(let ordinal):
                if !marker.isEmpty { prefix += "    " }
                marker = ordered ? "\(ordinal). " : "• "
            default: break
            }
        }
        return prefix + marker
    }
}

struct TranslationResultText: View, Equatable {
    let source: String
    let shortSize: CGFloat

    var body: some View {
        let isLong = source.count > 160 || source.contains("\n")
        let size = isLong ? 14 : shortSize
        Text(MarkdownResult.render(source, size: size))
            .font(.system(size: size, weight: isLong ? .regular : .medium))
            .foregroundStyle(.primary)
            .lineSpacing(isLong ? 5.5 : 5)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.trailing, 4)
    }
}
