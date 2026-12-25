import AppKit
import SwiftUI

// MARK: - Shared Interactive Language Direction Button (Used in Mode 1 & Mode 2)

struct LanguageDirectionButton: View {
    let source: LueurLanguage
    let target: LueurLanguage
    let accentTint: Color
    let onSwap: () -> Void
    let onPickForeign: ((LueurLanguage) -> Void)?

    @State private var isHovered = false
    @State private var flipTurns = 0

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.78)) {
                flipTurns += 1
            }
            onSwap()
        } label: {
            HStack(spacing: 6) {
                Text(source.shortLabel)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary.opacity(isHovered ? 0.95 : 0.76))
                    .contentTransition(.numericText())

                Image(systemName: isHovered ? "arrow.left.arrow.right" : "arrow.right")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(isHovered ? accentTint : .secondary)
                    .rotationEffect(.degrees(Double(flipTurns) * 180))
                    .frame(width: 12)

                Text(target.shortLabel)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary.opacity(isHovered ? 0.95 : 0.76))
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule(style: .continuous)
                    .fill(.primary.opacity(isHovered ? 0.11 : 0.065))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(.primary.opacity(isHovered ? 0.12 : 0.05), lineWidth: 0.6)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(DirectionPillPressStyle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
        .contextMenu {
            if let onPickForeign {
                ForEach(LueurLanguage.foreignChoices) { lang in
                    Button(lang.displayName) {
                        onPickForeign(lang)
                    }
                }
            }
        }
        .help(Text(Copy.text(.modeActionSwapDirection)))
        .accessibilityLabel(Text(Copy.text(.modeActionSwapDirection)))
    }
}

private struct DirectionPillPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .animation(.spring(response: 0.20, dampingFraction: 0.78), value: configuration.isPressed)
    }
}

// MARK: - Mode 1: Word / Phrase Dictionary Card

struct WordModeView: View {
    @Bindable var state: LueurState
    let isActive: Bool
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Top anchor row: interactive direction switcher + trailing utilities
            HStack(spacing: 8) {
                LanguageDirectionButton(
                    source: state.wordSourceLanguage,
                    target: state.wordTargetLanguage,
                    accentTint: LueurMode.word.accentTint,
                    onSwap: { state.swapWordDirection() },
                    onPickForeign: { state.foreignLanguage = $0 }
                )

                Spacer()

                if state.isWordLoading {
                    ProgressView()
                        .controlSize(.small)
                } else if !state.wordQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    SubmitCapsuleButton(accentTint: LueurMode.word.accentTint) {
                        state.submitWordLookup()
                    }
                }

                if !state.wordQuery.isEmpty {
                    ClearIconButton {
                        state.clearWord()
                        isFocused = true
                    }
                }
            }

            // Minimalist frameless input row
            TextField(
                Copy.empty,
                text: $state.wordQuery,
                prompt: Text(Copy.text(.modePromptWord)).foregroundStyle(.tertiary)
            )
            .textFieldStyle(.plain)
            .font(.system(size: 22, weight: .semibold, design: .rounded))
            .focused($isFocused)
            .onSubmit {
                state.submitWordLookup()
            }
            .frame(minHeight: 28)

            // Dynamic result / loading / error section (zero static placeholder prose)
            if state.isWordLoading && state.wordResult == nil {
                HairlineDivider()
                LoadingShimmerView(lineCount: 3)
            } else if let error = state.wordError {
                HairlineDivider()
                InlineErrorView(
                    message: error,
                    isNotConfigured: !state.llmConfiguration.isConfigured,
                    onConfigure: { state.onOpenSettings?(.model) },
                    onRetry: { state.submitWordLookup() }
                )
            } else if let result = state.wordResult {
                wordResultSection(result)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
        .onAppear {
            guard isActive else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                if isActive { isFocused = true }
            }
        }
        .onChange(of: isActive) { _, active in
            if active {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    if isActive { isFocused = true }
                }
            } else {
                isFocused = false
            }
        }
    }

    @ViewBuilder
    private func wordResultSection(_ result: WordResult) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if !result.phonetic.isEmpty || result.headword.lowercased() != state.wordQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
                HStack(spacing: 8) {
                    if result.headword.lowercased() != state.wordQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
                        Text(result.headword)
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundStyle(.primary.opacity(0.9))
                    }
                    if !result.phonetic.isEmpty {
                        Text(result.phonetic)
                            .font(.system(size: 12.5, weight: .regular, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    CopyIconButton {
                        let combined = result.senses
                            .map { Copy.format(.formatSenseLine, $0.partOfSpeech, $0.meaning) }
                            .joined(separator: Copy.text(.formatSenseSeparator))
                        state.copy(combined.isEmpty ? result.headword : combined)
                    }
                }
                .padding(.top, -6)
            }

            HairlineDivider()

            // Aligned Part-of-Speech Senses (constant vertical scan axis)
            if !result.senses.isEmpty {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(result.senses) { sense in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(sense.partOfSpeech)
                                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .frame(width: 38, alignment: .trailing)

                            Text(sense.meaning)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(.primary)
                                .lineSpacing(3)
                                .textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }

            // Contextual bilingual example
            if !result.exampleSource.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    highlightedSentence(result.exampleSource, token: result.highlightToken)
                        .font(.system(size: 13.5, weight: .regular))
                        .foregroundStyle(.primary.opacity(0.86))
                        .lineSpacing(3)
                        .textSelection(.enabled)

                    if !result.exampleTarget.isEmpty {
                        Text(result.exampleTarget)
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                            .lineSpacing(2)
                            .textSelection(.enabled)
                    }
                }
                .padding(.top, 2)
            }
        }
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    private func highlightedSentence(_ sentence: String, token: String) -> Text {
        var attributed = AttributedString(sentence)
        if !token.isEmpty, let range = attributed.range(of: token, options: .caseInsensitive) {
            attributed[range].foregroundColor = LueurMode.word.accentTint
            attributed[range].inlinePresentationIntent = .stronglyEmphasized
        }
        return Text(attributed)
    }
}

// MARK: - Mode 2: Unified Bidirectional Translation Card (Foreign <-> Native)

struct TranslateModeView: View {
    @Bindable var state: LueurState
    let isActive: Bool
    @FocusState private var isFocused: Bool
    @Namespace private var toneNS

    private var hasResult: Bool {
        state.translateResult != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Top anchor row: interactive direction button (exact same position as WordModeView)
            HStack(spacing: 8) {
                LanguageDirectionButton(
                    source: state.translateSourceLanguage,
                    target: state.translateTargetLanguage,
                    accentTint: LueurMode.translate.accentTint,
                    onSwap: { state.swapTranslateDirection() },
                    onPickForeign: { state.foreignLanguage = $0 }
                )

                Spacer()

                if state.isTranslateLoading {
                    ProgressView()
                        .controlSize(.small)
                } else if !state.translateInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    SubmitCapsuleButton(accentTint: LueurMode.translate.accentTint) {
                        state.submitTranslation()
                    }
                }

                if !state.translateInput.isEmpty {
                    ClearIconButton {
                        state.clearTranslate()
                        isFocused = true
                    }
                }
            }

            // Source input
            TextField(
                Copy.empty,
                text: $state.translateInput,
                prompt: Text(Copy.text(.modePromptTranslate)).foregroundStyle(.tertiary),
                axis: .vertical
            )
            .textFieldStyle(.plain)
            .font(.system(size: hasResult ? 13.5 : 15))
            .foregroundStyle(hasResult ? .secondary : .primary)
            .lineLimit(1...5)
            .focused($isFocused)
            .onSubmit {
                state.submitTranslation()
            }

            // Tone selector (honestly revealed only when writing into a foreign language)
            if state.isTranslateReversed {
                toneSelectorBar
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            // Result / loading / error section
            if state.isTranslateLoading && state.translateResult == nil {
                HairlineDivider()
                LoadingShimmerView(lineCount: 2)
            } else if let error = state.translateError {
                HairlineDivider()
                InlineErrorView(
                    message: error,
                    isNotConfigured: !state.llmConfiguration.isConfigured,
                    onConfigure: { state.onOpenSettings?(.model) },
                    onRetry: { state.submitTranslation() }
                )
            } else if let result = state.translateResult {
                translateResultSection(result)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
        .onAppear {
            guard isActive else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                if isActive { isFocused = true }
            }
        }
        .onChange(of: isActive) { _, active in
            if active {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    if isActive { isFocused = true }
                }
            } else {
                isFocused = false
            }
        }
    }

    private var toneSelectorBar: some View {
        HStack(spacing: 2) {
            ForEach(ExpressionTone.allCases) { tone in
                let active = state.selectedTone == tone
                Button {
                    state.selectTone(tone)
                } label: {
                    Text(tone.label)
                        .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                        .foregroundStyle(active ? .primary : .secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4.5)
                        .background {
                            if active {
                                Capsule(style: .continuous)
                                    .fill(.primary.opacity(0.11))
                                    .matchedGeometryEffect(id: "lueur-tone-pill", in: toneNS)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2.5)
        .background(Capsule(style: .continuous).fill(.primary.opacity(0.05)))
        .animation(.spring(response: 0.26, dampingFraction: 0.86), value: state.selectedTone)
    }

    @ViewBuilder
    private func translateResultSection(_ result: TranslateResult) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HairlineDivider()

            // Hero translation output
            HStack(alignment: .top, spacing: 12) {
                Text(result.translation)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineSpacing(5)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 4)

                CopyIconButton {
                    state.copy(result.translation)
                }
            }

            // Idiom / nuance micro-notes (foreign -> native)
            if !result.notes.isEmpty {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(result.notes) { note in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(note.term)
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(.primary.opacity(0.80))
                            Text(note.explanation)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.top, 2)
            }

            // Click-to-copy alternative expressions (native -> foreign)
            if !result.alternatives.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(result.alternatives, id: \.self) { alt in
                        AlternativeRow(text: alt) {
                            state.copy(alt)
                        }
                    }
                }
            }
        }
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }
}

private struct AlternativeRow: View {
    let text: String
    let onTap: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Circle()
                    .fill(.tertiary)
                    .frame(width: 4, height: 4)
                    .offset(y: -2)

                Text(text)
                    .font(.system(size: 12.5))
                    .foregroundStyle(isHovered ? .primary : .secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 4)

                if isHovered {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(.primary.opacity(isHovered ? 0.06 : 0))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
    }
}

// MARK: - Mode 3: Image Translation Card

struct ImageModeView: View {
    @Bindable var state: LueurState

    private static let screenCapturePrivacyURL = "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let nsImage = state.capturedImage {
                capturedHeader(nsImage: nsImage)

                if state.isImageLoading && state.imageResult == nil {
                    HairlineDivider()
                    LoadingShimmerView(lineCount: 2)
                } else if let error = state.imageError {
                    HairlineDivider()
                    InlineErrorView(
                        message: error,
                        isNotConfigured: !state.llmConfiguration.isConfigured,
                        onConfigure: { state.onOpenSettings?(.model) },
                        onRetry: { state.submitImageTranslation() }
                    )
                } else if let result = state.imageResult {
                    imageResultSection(result)
                }
            } else if state.capturePermissionMissing {
                permissionEmptyState
            } else {
                readyToCaptureEmptyState
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
    }

    private func capturedHeader(nsImage: NSImage) -> some View {
        HStack(spacing: 12) {
            Image(nsImage: nsImage)
                .resizable()
                .scaledToFill()
                .frame(width: 112, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(.primary.opacity(0.14), lineWidth: 0.75)
                )

            VStack(alignment: .leading, spacing: 5) {
                if let detected = state.imageResult?.detectedSource, !detected.isEmpty {
                    Text(detected)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(.primary.opacity(0.07)))
                }

                if state.capturePixelSize.width > 0 {
                    Text(
                        Copy.format(
                            .formatPixelDimensions,
                            Int(state.capturePixelSize.width),
                            Int(state.capturePixelSize.height)
                        )
                    )
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(.tertiary)
                }
            }

            Spacer()

            if state.isImageLoading {
                ProgressView()
                    .controlSize(.small)
            }

            Button {
                state.onRequestCapture?()
            } label: {
                Image(systemName: "viewfinder")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.primary.opacity(0.85))
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
            .glassEffect(.clear.interactive(), in: Circle())
            .help(Text(Copy.text(.modeActionRecapture)))
        }
    }

    @ViewBuilder
    private func imageResultSection(_ result: ImageTranslationResult) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HairlineDivider()

            HStack(alignment: .top, spacing: 10) {
                Text(result.translation)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineSpacing(5)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 4)

                CopyIconButton {
                    state.copy(result.translation)
                }
            }

            if !result.blocks.isEmpty {
                FlowChipsRow(blocks: result.blocks) { translated in
                    state.copy(translated)
                }
            }
        }
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    private var readyToCaptureEmptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "viewfinder")
                .font(.system(size: 24, weight: .light))
                .foregroundStyle(.secondary)

            Text(Copy.text(.modeImageEmptyTitle))
                .font(.system(size: 13))
                .foregroundStyle(.secondary)

            Button {
                state.onRequestCapture?()
            } label: {
                Text(Copy.text(.modeActionStartCapture))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6.5)
                    .background(Capsule(style: .continuous).fill(.primary.opacity(0.09)))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
    }

    private var permissionEmptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "rectangle.dashed.badge.record")
                .font(.system(size: 22, weight: .light))
                .foregroundStyle(.secondary)

            Text(Copy.text(.modeImageNoPermission))
                .font(.system(size: 13))
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                Button {
                    if let url = URL(string: Self.screenCapturePrivacyURL) {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    Text(Copy.text(.alertOpenSystemSettings))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5.5)
                        .background(Capsule(style: .continuous).fill(.primary.opacity(0.09)))
                }
                .buttonStyle(.plain)

                Button {
                    state.onRequestCapture?()
                } label: {
                    Text(Copy.text(.modeActionRecapture))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5.5)
                        .background(Capsule(style: .continuous).fill(.primary.opacity(0.05)))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
    }
}

private struct FlowChipsRow: View {
    let blocks: [ImageTranslationBlock]
    let onCopy: (String) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(blocks) { pair in
                    Button {
                        onCopy(pair.translated)
                    } label: {
                        HStack(spacing: 5) {
                            Text(pair.original)
                                .foregroundStyle(.secondary)
                            Text(Copy.text(.formatMiddleDot))
                                .foregroundStyle(.tertiary)
                            Text(pair.translated)
                                .foregroundStyle(.primary.opacity(0.88))
                        }
                        .font(.system(size: 11.5, weight: .medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(.primary.opacity(0.06)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - Micro Utility Controls

private struct SubmitCapsuleButton: View {
    let accentTint: Color
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "arrow.up")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.primary)
                .frame(width: 24, height: 24)
                .background(
                    Circle()
                        .fill(accentTint.opacity(isHovered ? 0.34 : 0.22))
                )
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(Text(Copy.text(.modeActionSubmit)))
    }
}

private struct ClearIconButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.tertiary)
                .frame(width: 22, height: 22)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(Text(Copy.text(.modeActionClear)))
    }
}

private struct CopyIconButton: View {
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "doc.on.doc")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(isHovered ? .primary : .secondary)
                .frame(width: 28, height: 28)
                .background(
                    Circle()
                        .fill(.primary.opacity(isHovered ? 0.08 : 0))
                )
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(Text(Copy.text(.modeActionCopy)))
    }
}

private struct LoadingShimmerView: View {
    let lineCount: Int
    @State private var pulse = false

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(0..<lineCount, id: \.self) { index in
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(.primary.opacity(pulse ? 0.11 : 0.05))
                    .frame(
                        maxWidth: index == lineCount - 1 ? 240 : .infinity,
                        minHeight: index == 0 ? 15 : 11,
                        maxHeight: index == 0 ? 15 : 11
                    )
            }
        }
        .padding(.vertical, 4)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

private struct InlineErrorView: View {
    let message: String
    let isNotConfigured: Bool
    let onConfigure: () -> Void
    let onRetry: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isNotConfigured ? "sparkles" : "exclamationmark.circle")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)

            Text(message)
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .lineLimit(2)

            Spacer(minLength: 8)

            Button {
                if isNotConfigured {
                    onConfigure()
                } else {
                    onRetry()
                }
            } label: {
                Text(Copy.text(isNotConfigured ? .modeErrorConfigureModel : .modeErrorRetry))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4.5)
                    .background(Capsule(style: .continuous).fill(.primary.opacity(0.09)))
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 2)
    }
}

private struct HairlineDivider: View {
    var body: some View {
        Rectangle()
            .fill(.primary.opacity(0.09))
            .frame(height: 0.75)
    }
}
