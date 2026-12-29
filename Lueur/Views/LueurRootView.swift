import AppKit
import SwiftUI

private enum DockMetrics {
    static let diameter: CGFloat = 46
    static let spacing: CGFloat = 12
}

private struct DismissalRegions: PreferenceKey {
    static var defaultValue: [CGRect] { [] }
    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) {
        value += nextValue()
    }
}

enum ResultPosition: Hashable {
    case viewport(LueurMode)
    case wordSenses
}

private struct ResultAnchors: PreferenceKey {
    static var defaultValue: [ResultPosition: Anchor<CGRect>] { [:] }
    static func reduce(value: inout Value, nextValue: () -> Value) {
        value.merge(nextValue()) { _, new in new }
    }
}

extension View {
    func resultAnchor(_ position: ResultPosition) -> some View {
        transformAnchorPreference(key: ResultAnchors.self, value: .bounds) { $0[position] = $1 }
    }

    // The window server can pass clicks on clear pixels through to another app.
    // Report the same hit regions to the panel's outside-click monitors.
    fileprivate func dismissalBuffer(enabled: Bool = true) -> some View {
        background {
            GeometryReader { proxy in
                Color.clear
                    .preference(key: DismissalRegions.self, value: enabled ? [proxy.frame(in: .global)] : [])
                    .contentShape(Rectangle())
                    .onTapGesture { }
                    .accessibilityHidden(true)
            }
            .padding(-14)
        }
    }
}

struct LueurRootView: View {
    @Bindable var state: LueurState
    let topAnchorInset: CGFloat
    let pointerLocation: () -> CGPoint?
    let onDismissalRegions: @MainActor ([CGRect]) -> Void
    let onDragDelta: (CGSize) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dockFrames: [LueurMode: CGRect] = [:]
    @State private var lastDragTranslation: CGSize = .zero
    @State private var cardHeights: [LueurMode: CGFloat] = [:]

    private let cardWidth: CGFloat = 456
    private let maxCardHeight: CGFloat = 520

    private var isVisible: Bool {
        state.phase == .dock || state.activeMode != nil
    }

    /// Keeps the expanded workspace mounted during dismiss/reopen so hiding never flashes back to droplets.
    private var displayedMode: LueurMode? {
        state.activeMode ?? (state.phase == .hidden ? state.lastExpandedMode : nil)
    }

    private var hideWorkspace: Bool { !isVisible && displayedMode != nil }

    var body: some View {
        ZStack(alignment: .top) {
            // Transparent backdrop: clicking outside dismisses unless pinned
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    if !state.isPinned {
                        state.onRequestDismiss?()
                    }
                }

            ZStack(alignment: .top) {
                VStack(spacing: 10) {
                    if let mode = displayedMode {
                        workspaceBar(for: mode)
                            .dismissalBuffer()
                            .id(state.workspaceSession)
                            .transition(barTransition)
                            .zIndex(1)
                        workspaceCard(for: mode)
                            .dismissalBuffer()
                            .overlayPreferenceValue(ResultAnchors.self) { anchors in
                                GeometryReader { proxy in
                                    WorkspaceActions(
                                        state: state, mode: mode,
                                        resultTop: copyAnchor(for: mode, anchors: anchors, in: proxy)
                                    )
                                    .dismissalBuffer()
                                    .offset(x: proxy.size.width + 10)
                                }
                            }
                            .id(state.workspaceSession)
                            .transition(cardTransition)
                    }
                }
                .frame(width: cardWidth, alignment: .top)

                dropletDock
                    .allowsHitTesting(state.phase == .dock)
                    .accessibilityHidden(state.phase != .dock)
            }
            .frame(maxWidth: .infinity, alignment: .top)
            .padding(.top, topAnchorInset)
            .offset(y: hideWorkspace ? -44 : 0)
            .opacity(hideWorkspace ? 0 : 1)
            .animation(.spring(response: 0.38, dampingFraction: 0.80), value: hideWorkspace)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onPreferenceChange(DismissalRegions.self) { regions in
            MainActor.assumeIsolated { onDismissalRegions(regions) }
        }
    }

    // The bar sits just below the menu bar. Clear it first, then lift the
    // card through that space without changing the editor's layout bounds.
    private var barTransition: AnyTransition {
        guard !reduceMotion else { return .opacity.animation(.linear(duration: 0.12)) }
        let tuck = AnyTransition.scale(scale: 0.9)
            .combined(with: .offset(y: -6))
            .combined(with: .opacity)
        return .asymmetric(
            insertion: tuck.animation(.spring(response: 0.28, dampingFraction: 0.82).delay(0.10)),
            removal: tuck.animation(.easeOut(duration: 0.10))
        )
    }

    // Scaling selectable text can leave a blurry backing layer after the spring settles.
    // Keep both card insertion and workspace restoration at native scale.
    private var cardTransition: AnyTransition {
        guard !reduceMotion else { return .opacity.animation(.linear(duration: 0.12)) }
        let lift = AnyTransition.offset(y: -46)
            .combined(with: .opacity)
        return .asymmetric(
            insertion: lift.animation(.spring(response: 0.36, dampingFraction: 0.82).delay(0.06)),
            removal: lift.animation(.timingCurve(0.36, 0, 0.62, 1, duration: 0.22))
        )
    }

    private func dockAnimation(showing: Bool) -> Animation {
        if reduceMotion { return .linear(duration: 0.12) }
        return showing
            ? .spring(response: 0.30, dampingFraction: 0.76).delay(0.16)
            : .easeOut(duration: 0.10)
    }

    // MARK: - Four Liquid Glass Droplets (Word, Translate, Image, Live Caption)

    private var dropletDock: some View {
        let modes = LueurMode.allCases
        let middle = Double(modes.count - 1) / 2
        let showDock = displayedMode == nil
        return HStack(spacing: DockMetrics.spacing) {
            ForEach(Array(modes.enumerated()), id: \.element) { index, mode in
                let distance = abs(Double(index) - middle)
                let focused = state.focusedDockMode == mode
                DropletButton(mode: mode, isFocused: focused) {
                    state.selectMode(mode)
                }
                .animation(dockAnimation(showing: showDock)) { button in
                    button
                        .scaleEffect(showDock || reduceMotion ? 1 : 0.88, anchor: .top)
                        .offset(y: showDock || reduceMotion ? 0 : -10)
                        .opacity(showDock ? 1 : 0)
                }
                .animation(popAnimation(distance: distance)) { button in
                    button
                        .scaleEffect(isVisible || reduceMotion ? 1 : 0.68)
                        .offset(y: isVisible || reduceMotion ? 0 : -29)
                        .opacity(isVisible ? 1 : 0)
                }
                .padding(.vertical, 4)
                .onGeometryChange(for: CGRect.self) { proxy in
                    proxy.frame(in: .global)
                } action: { frame in
                    dockFrames[mode] = frame
                }
            }
        }
        .dismissalBuffer(enabled: state.phase == .dock)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        // Listen on a stationary row. Resizing a capsule cannot generate
        // another enter event, and a stationary pointer needs no mouse move.
        .onContinuousHover(coordinateSpace: .global) { phase in
            guard case .active(let point) = phase else { return setDockHover(nil) }
            updateDockHover(at: point)
        }
        .onChange(of: state.phase, initial: true) { _, phase in
            if phase == .dock, let point = pointerLocation() {
                updateDockHover(at: point)
            }
        }
        .padding(.vertical, 8)
    }

    private func updateDockHover(at point: CGPoint) {
        if let mode = LueurMode.allCases.first(where: { dockFrames[$0]?.contains(point) == true }) {
            setDockHover(mode)
        } else if !dockFrames.values.contains(where: {
            $0.insetBy(dx: -DockMetrics.spacing / 2, dy: 0).contains(point)
        }) {
            setDockHover(nil)
        }
    }

    private func popAnimation(distance: Double) -> Animation {
        if reduceMotion { return .linear(duration: 0.12) }
        return isVisible
            ? .spring(response: 0.34, dampingFraction: 0.74).delay(distance * 0.035)
            : .easeIn(duration: 0.17)
    }

    private func setDockHover(_ mode: LueurMode?) {
        guard state.phase == .dock, state.hoveredMode != mode else { return }
        if mode != nil {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
        withAnimation(.smooth(duration: 0.20)) {
            state.hoveredMode = mode
            if mode != nil { state.keyboardFocusedMode = nil }
        }
    }

    // MARK: - Symmetrical Expanded Workspace with Synchronized Horizontal Deck

    private func workspaceBar(for activeMode: LueurMode) -> some View {
        GlassEffectContainer(spacing: 8) {
            // Symmetrical Top Command Triad: [ Back ]  [ Sliding Mode Pill ]  [ Pin ]
            HStack(spacing: 10) {
                WorkspaceOrbButton(
                    symbolName: "chevron.left",
                    symbolSize: 12.5,
                    isActive: false,
                    accentTint: activeMode.accentTint,
                    helpText: Copy.text(.modeActionBack)
                ) {
                    state.returnToDock()
                }

                WorkspaceModeBar(
                    activeMode: activeMode,
                    onSelect: { mode in
                        state.selectMode(mode, fromExpandedBar: true)
                    }
                )

                WorkspaceOrbButton(
                    symbolName: state.isPinned ? "pin.fill" : "pin",
                    symbolSize: 11.5,
                    isActive: state.isPinned,
                    accentTint: activeMode.accentTint,
                    helpText: Copy.text(state.isPinned ? .modeActionUnpin : .modeActionPin)
                ) {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        state.isPinned.toggle()
                    }
                    state.onTogglePin?(state.isPinned)
                }
            }
            .gesture(tearOffDragGesture)
        }
    }

    private func copyAnchor(for mode: LueurMode, anchors: ResultAnchors.Value, in proxy: GeometryProxy) -> CGFloat? {
        guard let anchor = anchors[.viewport(mode)] else { return nil }
        let viewport = proxy[anchor]
        guard mode == .word, let senses = anchors[.wordSenses] else { return viewport.minY }

        // Follow the first definition while keeping room for the button.
        return max(viewport.minY, min(proxy[senses].minY, viewport.maxY - 28))
    }

    private func workspaceCard(for activeMode: LueurMode) -> some View {
        let activeIndex = activeMode.workspaceIndex
        let deckSpring = Animation.spring(response: 0.30, dampingFraction: 0.86)
        let cardHeight = cardHeights[activeMode].map { min($0, maxCardHeight) }

        return ZStack(alignment: .topLeading) {
            ForEach(LueurMode.workspaceModes) { mode in
                let delta = CGFloat(mode.workspaceIndex - activeIndex)
                let isCurrent = mode == activeMode
                let isInteractive = state.activeMode == mode

                workspaceContent(for: mode, isActive: isInteractive)
                    .frame(width: cardWidth, alignment: .topLeading)
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.height
                    } action: { newHeight in
                        if newHeight > 1 {
                            cardHeights[mode] = newHeight
                        }
                    }
                    .frame(height: isCurrent ? nil : 0, alignment: .top)
                    .offset(x: delta * cardWidth)
                    .opacity(isCurrent ? 1.0 : 0.0)
                    .allowsHitTesting(isInteractive)
                    .accessibilityHidden(!isInteractive)
            }
        }
        .frame(
            width: cardWidth,
            height: cardHeight,
            alignment: .topLeading
        )
        .clipShape(.rect(cornerRadius: 26))
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
        .animation(deckSpring, value: activeIndex)
        .animation(deckSpring, value: cardHeights[activeMode])
    }

    @ViewBuilder
    private func workspaceContent(for mode: LueurMode, isActive: Bool) -> some View {
        switch mode {
        case .word:
            WordModeView(state: state, isActive: isActive)
        case .translate:
            TranslateModeView(state: state, isActive: isActive)
        case .image:
            ImageModeView(state: state)
        case .liveCaption:
            EmptyView()
        }
    }

    private var tearOffDragGesture: some Gesture {
        DragGesture(minimumDistance: 3)
            .onChanged { value in
                let delta = CGSize(
                    width: value.translation.width - lastDragTranslation.width,
                    height: value.translation.height - lastDragTranslation.height
                )
                lastDragTranslation = value.translation
                onDragDelta(delta)
            }
            .onEnded { _ in
                lastDragTranslation = .zero
            }
    }
}

// MARK: - Workspace actions

private struct WorkspaceActions: View {
    let state: LueurState
    let mode: LueurMode

    let resultTop: CGFloat?

    var body: some View {
        ZStack(alignment: .top) {
            primaryAction
            if let resultTop, let text = copyText {
                ResultCopyButton(state: state, mode: mode, text: text)
                    .id(mode)
                    .padding(.top, max(46, resultTop - 8))
            }
        }
        .fixedSize()
    }

    private var copyText: String? {
        switch mode {
        case .word:
            guard let result = state.wordResult else { return nil }
            let combined = result.senses
                .map { Copy.format(.formatSenseLine, $0.partOfSpeech, $0.meaning) }
                .joined(separator: Copy.text(.formatSenseSeparator))
            return combined.isEmpty ? result.headword : combined
        case .translate:
            return state.isTranslateLoading ? nil : state.translateResult?.translation
        case .image:
            return state.isImageLoading ? nil : state.imageResult?.translation
        case .liveCaption:
            return nil
        }
    }

    @ViewBuilder private var primaryAction: some View {
        switch mode {
        case .word:
            if state.isWordLoading {
                loadingIndicator
            } else if !state.wordQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                sendButton { state.submitWordLookup() }
            }
        case .translate:
            if state.isTranslateLoading {
                loadingIndicator
            } else if !state.translateInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                sendButton { state.submitTranslation() }
            }
        case .image:
            if state.capturedImage != nil {
                WorkspaceOrbButton(
                    symbolName: "viewfinder", symbolSize: 14, isActive: false,
                    accentTint: mode.accentTint, helpText: Copy.text(.modeActionRecapture)
                ) {
                    state.onRequestCapture?()
                }
            }
        case .liveCaption:
            EmptyView()
        }
    }

    private var loadingIndicator: some View {
        ProgressView()
            .controlSize(.small)
            .frame(width: 36, height: 36)
            .glassEffect(.regular, in: Circle())
    }

    private func sendButton(action: @escaping () -> Void) -> some View {
        WorkspaceOrbButton(
            symbolName: "arrow.up", symbolSize: 14, isActive: true,
            accentTint: mode.accentTint, highlightsTint: true, helpText: mode.label, action: action
        )
    }
}

private struct ResultCopyButton: View {
    let state: LueurState
    let mode: LueurMode
    let text: String
    @State private var feedback: UUID?

    var body: some View {
        WorkspaceOrbButton(
            symbolName: feedback == nil ? "doc.on.doc" : "checkmark",
            symbolSize: 13, isActive: feedback != nil, accentTint: mode.accentTint,
            helpText: Copy.text(mode == .word ? .modeActionCopySenses : .modeActionCopy)
        ) {
            if state.copy(text) { feedback = UUID() }
        }
        .onChange(of: text) { feedback = nil }
        .task(id: feedback) {
            guard feedback != nil else { return }
            try? await Task.sleep(for: .seconds(1.3))
            if !Task.isCancelled { feedback = nil }
        }
    }
}

private struct WorkspaceOrbButton: View {
    let symbolName: String
    let symbolSize: CGFloat
    let isActive: Bool
    let accentTint: Color
    var highlightsTint = false
    let helpText: String
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbolName)
                .font(.system(size: symbolSize, weight: .semibold))
                .foregroundStyle(isActive || isHovered ? .primary : .secondary)
                .frame(width: 36, height: 36)
                .contentShape(Circle())
        }
        .buttonStyle(OrbPressStyle())
        .glassEffect(
            isActive
                ? .regular.tint(accentTint.opacity(highlightsTint ? (isHovered ? 0.34 : 0.22) : 0.24)).interactive()
                : .regular.interactive(),
            in: Circle()
        )
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
        .help(Text(helpText))
        .accessibilityLabel(Text(helpText))
    }
}

private struct OrbPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.91 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.78), value: configuration.isPressed)
    }
}

// MARK: - Single-Layer Liquid Glass Workspace Mode Bar

private struct WorkspaceModeBar: View {
    let activeMode: LueurMode
    let onSelect: (LueurMode) -> Void

    var body: some View {
        LiquidGlassSegmentedPicker(
            options: LueurMode.workspaceModes,
            selection: Binding(
                get: { activeMode },
                set: { onSelect($0) }
            ),
            style: .floatingBar
        ) { mode, inLens in
            HStack(spacing: 5.5) {
                ModeGlyph(mode: mode, size: 13.5, isActive: true)
                Text(mode.label)
                    .font(.system(size: 12.5))
            }
            .opacity(inLens ? 1.0 : 0.76)
        }
    }
}

// MARK: - Single Liquid Glass Droplet

private struct DropletPressButtonStyle: ButtonStyle {
    let isFocused: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : (isFocused ? 1.03 : 1.0))
            .animation(.spring(response: 0.24, dampingFraction: 0.74), value: configuration.isPressed)
    }
}

private struct DropletButton: View {
    let mode: LueurMode
    let isFocused: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: isFocused ? 8 : 0) {
                ModeGlyph(mode: mode, size: 16, isActive: isFocused)

                Text(mode.label)
                    .font(.system(size: 13.5))
                    .foregroundStyle(.primary)
                    .fixedSize()
                    .opacity(isFocused ? 1 : 0)
                    .frame(width: isFocused ? nil : 0, alignment: .leading)
                    .clipped()
                    .accessibilityHidden(!isFocused)
            }
            .padding(.horizontal, isFocused ? 16 : 0)
            .frame(minWidth: DockMetrics.diameter, minHeight: DockMetrics.diameter, maxHeight: DockMetrics.diameter)
            .clipShape(Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(DropletPressButtonStyle(isFocused: isFocused))
        .glassEffect(
            isFocused
                ? .regular.tint(mode.accentTint.opacity(0.16)).interactive()
                : .regular.interactive(),
            in: Capsule()
        )
    }
}
