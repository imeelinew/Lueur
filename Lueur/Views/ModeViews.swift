import SwiftUI

// MARK: - Mode 1: Word / Phrase Dictionary Card

struct WordModeView: View {
    @Bindable var state: LueurState
    @FocusState private var isFocused: Bool

    private var result: WordResult {
        WordResult.preview(for: state.wordQuery)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Minimalist frameless input row
            HStack(spacing: 10) {
                TextField(
                    LueurCopy.empty,
                    text: $state.wordQuery,
                    prompt: Text(LueurCopy.Mode.Prompt.word).foregroundStyle(.tertiary)
                )
                    .textFieldStyle(.plain)
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .focused($isFocused)
                    .onSubmit {
                        state.copy(result.senses.first?.meaning ?? result.headword)
                    }

                if !state.wordQuery.isEmpty {
                    Button {
                        state.wordQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    state.speak(result.headword)
                } label: {
                    Image(systemName: "speaker.wave.2")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 30, height: 30)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .glassEffect(.clear.interactive(), in: Circle())
            }

            // Phonetic whisper line
            HStack(spacing: 8) {
                Text(result.phonetic)
                    .font(.system(size: 12.5, weight: .regular, design: .monospaced))
                    .foregroundStyle(.secondary)

                Spacer()

                Button {
                    let combined = result.senses
                        .map { LueurCopy.Format.senseLine(partOfSpeech: $0.partOfSpeech, meaning: $0.meaning) }
                        .joined(separator: LueurCopy.Format.senseSeparator)
                    state.copy(combined)
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(.plain)
            }
            .padding(.top, -10)

            HairlineDivider()

            // Aligned Part-of-Speech Senses (constant vertical scan axis)
            VStack(alignment: .leading, spacing: 10) {
                ForEach(result.senses) { sense in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(sense.partOfSpeech)
                            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(width: 36, alignment: .trailing)

                        Text(sense.meaning)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(.primary)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            // Single distilled contextual example
            VStack(alignment: .leading, spacing: 5) {
                highlightedSentence(result.exampleEn, token: result.highlightToken)
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(.primary.opacity(0.86))
                    .lineSpacing(3)

                Text(result.exampleZh)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .lineSpacing(2)
            }
            .padding(.top, 4)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                isFocused = true
            }
        }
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

// MARK: - Mode 2: Foreign -> Native (Reading Comprehension)

struct ForeignToNativeModeView: View {
    @Bindable var state: LueurState
    @FocusState private var isFocused: Bool

    private var result: ForeignSentenceResult {
        ForeignSentenceResult.preview(for: state.foreignInput, targetLang: state.targetNativeLang)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Compact muted source input
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(LueurCopy.Format.languagePair(source: result.sourceLang, target: result.targetLang))
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(.primary.opacity(0.07)))

                    Spacer()

                    if !state.foreignInput.isEmpty {
                        Button {
                            state.foreignInput = ""
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.tertiary)
                                .frame(width: 22, height: 22)
                        }
                        .buttonStyle(.plain)
                    }
                }

                TextField(
                    LueurCopy.empty,
                    text: $state.foreignInput,
                    prompt: Text(LueurCopy.Mode.Prompt.foreignToNative).foregroundStyle(.tertiary),
                    axis: .vertical
                )
                    .textFieldStyle(.plain)
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1...4)
                    .focused($isFocused)
            }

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

                Button {
                    state.copy(result.translation)
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
            }

            // Whisper-light idiom / nuance micro-notes
            if !result.notes.isEmpty {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(result.notes.indices, id: \.self) { index in
                        let note = result.notes[index]
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(note.term)
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(.primary.opacity(0.76))
                            Text(note.explanation)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                }
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                isFocused = true
            }
        }
    }
}

// MARK: - Mode 3: Native -> Foreign (Idiomatic Expression)

struct NativeToForeignModeView: View {
    @Bindable var state: LueurState
    @FocusState private var isFocused: Bool
    @Namespace private var toneNS

    private var result: NativeExpressionResult {
        NativeExpressionResult.preview(for: state.nativeInput, tone: state.selectedTone)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Source native thought
            HStack(alignment: .top, spacing: 8) {
                TextField(
                    LueurCopy.empty,
                    text: $state.nativeInput,
                    prompt: Text(LueurCopy.Mode.Prompt.nativeToForeign).foregroundStyle(.tertiary),
                    axis: .vertical
                )
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .lineLimit(1...3)
                    .focused($isFocused)

                if !state.nativeInput.isEmpty {
                    Button {
                        state.nativeInput = ""
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.tertiary)
                            .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.plain)
                }
            }

            HairlineDivider()

            // Hero idiomatic expression (click to copy)
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 10) {
                    Text(result.primary)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineSpacing(4.5)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .contentTransition(.opacity)
                        .id(state.selectedTone)

                    Spacer(minLength: 4)

                    Button {
                        state.copy(result.primary)
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                }

                // Liquid Glass Tone Segmented Capsule
                GlassEffectContainer(spacing: 4) {
                    HStack(spacing: 4) {
                        ForEach(ExpressionTone.allCases) { tone in
                            let active = state.selectedTone == tone
                            Button {
                                withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                                    state.selectedTone = tone
                                }
                                state.performHaptic(.alignment)
                            } label: {
                                Text(tone.label)
                                    .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                                    .foregroundStyle(active ? .primary : .secondary)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 5)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .glassEffect(
                                active
                                    ? .regular.tint(LueurMode.nativeToForeign.accentTint.opacity(0.18)).interactive()
                                    : .identity,
                                in: Capsule()
                            )
                            .glassEffectID(active ? "active-tone" : tone.id, in: toneNS)
                        }
                    }
                    .padding(3)
                    .background(Capsule().fill(.primary.opacity(0.05)))
                }
            }

            // Click-to-copy alternative expressions
            if !result.alternatives.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(result.alternatives, id: \.self) { alt in
                        AlternativeRow(text: alt) {
                            state.copy(alt)
                        }
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                isFocused = true
            }
        }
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

// MARK: - Mode 4: Image Translation Card

struct ImageModeView: View {
    @Bindable var state: LueurState
    private let sample = ImageTranslationResult.sample

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Captured region preview + quick recapture trigger
            HStack(spacing: 12) {
                Group {
                    if let nsImage = state.capturedImage {
                        Image(nsImage: nsImage)
                            .resizable()
                            .scaledToFill()
                    } else {
                        SimulatedCapturePreview()
                    }
                }
                .frame(width: 112, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(.white.opacity(0.22), lineWidth: 0.75)
                )

                VStack(alignment: .leading, spacing: 5) {
                    Text(sample.detectedSource)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(.primary.opacity(0.07)))

                    Text(
                        LueurCopy.Format.pixelDimensions(
                            width: Int(state.capturePixelSize.width),
                            height: Int(state.capturePixelSize.height)
                        )
                    )
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }

                Spacer()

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
            }

            HairlineDivider()

            // Hero translated text from visual capture
            HStack(alignment: .top, spacing: 10) {
                Text(sample.translation)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineSpacing(5)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 4)

                Button {
                    state.copy(sample.translation)
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
            }

            // Distilled visual label pairs
            HStack(spacing: 8) {
                ForEach(sample.blocks.indices, id: \.self) { idx in
                    let pair = sample.blocks[idx]
                    Button {
                        state.copy(pair.translated)
                    } label: {
                        HStack(spacing: 5) {
                            Text(pair.original)
                                .foregroundStyle(.secondary)
                            Text(LueurCopy.Format.middleDot)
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
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
    }
}

private struct SimulatedCapturePreview: View {
    var body: some View {
        ZStack(alignment: .leading) {
            LinearGradient(
                colors: [
                    Color(red: 0.14, green: 0.18, blue: 0.25),
                    Color(red: 0.20, green: 0.22, blue: 0.30)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            VStack(alignment: .leading, spacing: 4) {
                Text(LueurCopy.Capture.simulatedPreviewTitle)
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                RoundedRectangle(cornerRadius: 2)
                    .fill(.white.opacity(0.35))
                    .frame(width: 72, height: 3)
                RoundedRectangle(cornerRadius: 2)
                    .fill(.white.opacity(0.22))
                    .frame(width: 54, height: 3)
            }
            .padding(10)
        }
    }
}

// MARK: - Subtle Structural Divider

private struct HairlineDivider: View {
    var body: some View {
        Rectangle()
            .fill(.primary.opacity(0.09))
            .frame(height: 0.75)
    }
}
