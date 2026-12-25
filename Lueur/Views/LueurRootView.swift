import AppKit
import SwiftUI

private enum DockMetrics {
    static let diameter: CGFloat = 46
    static let spacing: CGFloat = 12

    static func restingCenterX(for mode: LueurMode) -> CGFloat {
        let modes = LueurMode.allCases
        let index = modes.firstIndex(of: mode) ?? 0
        return (CGFloat(index) - CGFloat(modes.count - 1) / 2) * (diameter + spacing)
    }
}

struct LueurRootView: View {
    @Bindable var state: LueurState
    let topAnchorInset: CGFloat
    let onDragDelta: (CGSize) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dockWidth: CGFloat = 0
    @State private var dockFrames: [LueurMode: CGRect] = [:]
    @Namespace private var glassNS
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

            // Both branches keep the same centerline while SwiftUI inserts/removes the dock.
            ZStack(alignment: .top) {
                VStack(spacing: 10) {
                    if let mode = displayedMode {
                        workspaceBar(for: mode)
                            .transition(.asymmetric(
                                insertion: reduceMotion ? .opacity : .offset(y: 17).combined(with: .opacity),
                                removal: .opacity.animation(.easeOut(duration: 0.08))
                            ))
                        workspaceCard(for: mode)
                    }
                }
                .frame(width: cardWidth, alignment: .top)

                if displayedMode == nil {
                    GlassEffectContainer(spacing: 8) {
                        dropletDock
                    }
                    .transition(.asymmetric(
                        insertion: .opacity.animation(.easeOut(duration: 0.10).delay(reduceMotion ? 0 : 0.09)),
                        removal: .opacity
                    ))
                }
            }
            .frame(maxWidth: .infinity, alignment: .top)
            .overlay(alignment: .bottom) {
                if displayedMode != nil, state.copiedLabel != nil {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                        Text(Copy.text(.feedbackCopied))
                            .font(.system(size: 11))
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .glassEffect(.regular, in: Capsule())
                    .offset(y: 38)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .padding(.top, topAnchorInset)
            .offset(y: isVisible ? 0 : -44)
            .scaleEffect(isVisible ? 1.0 : 0.64, anchor: .top)
            .opacity(isVisible ? 1.0 : 0.0)
            .animation(.spring(response: 0.38, dampingFraction: 0.80), value: isVisible)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: - Four Liquid Glass Droplets (Word, Translate, Image, Live Caption)

    private var dropletDock: some View {
        HStack(spacing: state.phase == .dock ? DockMetrics.spacing : -14) {
            ForEach(LueurMode.allCases) { mode in
                let isFocused = state.focusedDockMode == mode
                DropletButton(
                    mode: mode,
                    isFocused: isFocused,
                    isMerged: state.phase != .dock,
                    namespace: glassNS,
                    onTap: {
                        state.selectMode(mode)
                    }
                )
                .onGeometryChange(for: CGRect.self) { proxy in
                    proxy.frame(in: .named("dropletDock"))
                } action: { frame in
                    if state.phase == .dock { dockFrames[mode] = frame }
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
                .onHover { inside in
                    if inside {
                        setDockHover(mode)
                    }
                }
            }
        }
        .contentShape(Rectangle())
        .onHover { inside in
            if !inside { setDockHover(nil) }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { dockWidth = $0 }
        .coordinateSpace(name: "dropletDock")
        .animation(.spring(response: 0.38, dampingFraction: 0.78), value: state.phase == .dock)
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
                TopOrbButton(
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

                TopOrbButton(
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

    private func workspaceCard(for activeMode: LueurMode) -> some View {
        let activeIndex = activeMode.workspaceIndex
        let deckSpring = Animation.spring(response: 0.30, dampingFraction: 0.86)
        let source = dockFrames[state.morphOriginMode ?? activeMode]
        let cardHeight = cardHeights[activeMode].map { min($0, maxCardHeight) }
        let reveal = CardReveal(
            cardWidth: cardWidth,
            cardHeight: cardHeight,
            sourceWidth: source?.width ?? DockMetrics.diameter,
            returnX: DockMetrics.restingCenterX(for: activeMode),
            offsetX: (source?.midX ?? dockWidth / 2) - dockWidth / 2,
            offsetY: (source?.minY ?? 12) - 46
        )

        return ZStack(alignment: .topLeading) {
            ForEach(LueurMode.workspaceModes) { mode in
                let delta = CGFloat(mode.workspaceIndex - activeIndex)
                let isCurrent = mode == activeMode
                let isInteractive = state.activeMode == mode

                workspaceContent(for: mode, isActive: isInteractive)
                    .frame(width: cardWidth, alignment: .topLeading)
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
        .clipped()
        .animation(deckSpring, value: activeIndex)
        .animation(deckSpring, value: cardHeights[activeMode])
        .transition(reveal.animation(reduceMotion ? nil : .spring(response: 0.39, dampingFraction: 0.85)))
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

// Animate the glass boundary while keeping the editor at its final layout width.
private struct CardReveal: Transition {
    let cardWidth: CGFloat
    let cardHeight: CGFloat?
    let sourceWidth: CGFloat
    let returnX: CGFloat
    let offsetX: CGFloat
    let offsetY: CGFloat

    func body(content: Content, phase: TransitionPhase) -> some View {
        // Hover and keyboard focus widen the source. Returning always clears focus.
        let returning = phase == .didDisappear
        content
            .opacity(returning ? 0 : 1)
            .animation(.linear(duration: 0.035), value: returning)
            .modifier(Surface(phaseValue: CGFloat(phase.value), reveal: self))
    }

    private struct Surface: ViewModifier, Animatable {
        // Animate direction with distance. A separate Bool can stay frozen at
        // its identity value while SwiftUI renders the outgoing view.
        nonisolated var phaseValue: CGFloat
        let reveal: CardReveal

        nonisolated var animatableData: CGFloat {
            get { phaseValue }
            set { phaseValue = newValue }
        }

        func body(content: Content) -> some View {
            let returning = phaseValue > 0
            let remaining = min(1, abs(phaseValue))
            let progress = 1 - remaining
            let width = returning ? DockMetrics.diameter : reveal.sourceWidth
            let x = returning ? reveal.returnX : reveal.offsetX
            RevealLayout(progress: progress, sourceWidth: width) {
                content
            }
            .clipShape(.rect(cornerRadius: 26))
            .glassEffect(.regular, in: .rect(cornerRadius: 26))
            // Keep the top edge fixed even when SwiftUI centers the outgoing view.
            .frame(width: reveal.cardWidth, height: reveal.cardHeight, alignment: .top)
            .offset(x: remaining * x, y: remaining * reveal.offsetY)

        }
    }
}

private struct RevealLayout: Layout {
    let progress: CGFloat
    let sourceWidth: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews[0].sizeThatFits(proposal)
        return CGSize(width: sourceWidth + (size.width - sourceWidth) * progress,
                      height: DockMetrics.diameter + (size.height - DockMetrics.diameter) * progress)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at: CGPoint(x: bounds.midX, y: bounds.minY), anchor: .top, proposal: proposal)
    }
}

// MARK: - Symmetrical Left/Right Circular Liquid Glass Orbs

private struct TopOrbButton: View {
    let symbolName: String
    let symbolSize: CGFloat
    let isActive: Bool
    let accentTint: Color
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
                ? .regular.tint(accentTint.opacity(0.24)).interactive()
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

// MARK: - Luminous Sliding Liquid Glass Workspace Mode Bar

private struct WorkspaceModeBar: View {
    let activeMode: LueurMode
    let onSelect: (LueurMode) -> Void

    @Namespace private var tabNS
    @Environment(\.colorScheme) private var colorScheme
    @State private var hoveredMode: LueurMode? = nil
    @State private var segmentFrames: [LueurMode: CGRect] = [:]
    @State private var isScrubbing = false

    private let trackSpace = "lueur-mode-bar-track"

    var body: some View {
        HStack(spacing: 2) {
            ForEach(LueurMode.workspaceModes) { mode in
                tabSegment(for: mode)
            }
        }
        .padding(3)
        .coordinateSpace(name: trackSpace)
        .onPreferenceChange(ModeSegmentFrameKey.self) { segmentFrames = $0 }
        .glassEffect(.regular.interactive(), in: Capsule())
        .overlay(ArrowCursorOverlay().allowsHitTesting(false))
        .contentShape(Capsule())
        .gesture(scrubGesture)
        .animation(.spring(response: 0.30, dampingFraction: 0.86), value: activeMode)
    }

    private func tabSegment(for mode: LueurMode) -> some View {
        let isSelected = mode == activeMode
        let isHovered = hoveredMode == mode
        let labelOpacity: Double = isSelected ? 1.0 : (isHovered ? 0.86 : 0.58)

        return HStack(spacing: 6) {
            ModeGlyph(mode: mode, size: 13.5, isActive: isSelected || isHovered)
            Text(mode.label)
                .font(.system(size: 12.5))
                .foregroundStyle(.primary.opacity(labelOpacity))
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .frame(height: 30)
        .background {
            if isSelected {
                selectedCapsule
                    .matchedGeometryEffect(id: "lueur-active-tab", in: tabNS)
            } else if isHovered {
                Capsule(style: .continuous)
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05))
            }
        }
        .background {
            GeometryReader { proxy in
                let frame = proxy.frame(in: .named(trackSpace))
                Color.clear.preference(key: ModeSegmentFrameKey.self, value: [mode: frame])
            }
        }
        .contentShape(Capsule())
        .onHover { inside in
            let nextHovered = inside ? mode : (hoveredMode == mode ? nil : hoveredMode)
            guard nextHovered != hoveredMode else { return }
            if nextHovered != nil {
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
            withAnimation(.easeOut(duration: 0.14)) {
                hoveredMode = nextHovered
            }
        }
    }

    private var scrubGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(trackSpace))
            .onChanged { value in
                isScrubbing = true
                guard let target = mode(at: value.location.x) else { return }
                if target != activeMode {
                    onSelect(target)
                }
            }
            .onEnded { value in
                isScrubbing = false
                if let target = mode(at: value.location.x), target != activeMode {
                    onSelect(target)
                }
            }
    }

    private var selectedCapsule: some View {
        let dark = colorScheme == .dark
        return Capsule(style: .continuous)
            .fill(dark ? Color.white.opacity(0.18) : Color.white.opacity(0.88))
            .overlay {
                Capsule(style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(dark ? 0.34 : 0.95),
                                Color.primary.opacity(dark ? 0.08 : 0.08),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.6
                    )
            }
            .shadow(
                color: Color.black.opacity(dark ? 0.28 : 0.10),
                radius: isScrubbing ? 4.5 : 2.5,
                y: isScrubbing ? 2 : 1
            )
    }

    private func mode(at x: CGFloat) -> LueurMode? {
        LueurMode.workspaceModes.first { mode in
            guard let frame = segmentFrames[mode] else { return false }
            return frame.minX <= x && x <= frame.maxX
        } ?? LueurMode.workspaceModes.min {
            abs((segmentFrames[$0]?.midX ?? 0) - x) < abs((segmentFrames[$1]?.midX ?? 0) - x)
        }
    }
}

private struct ModeSegmentFrameKey: PreferenceKey {
    static var defaultValue: [LueurMode: CGRect] { [:] }
    static func reduce(value: inout [LueurMode: CGRect], nextValue: () -> [LueurMode: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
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
    let isMerged: Bool
    let namespace: Namespace.ID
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
        .glassEffectID(mode.id, in: namespace)
        .glassEffectUnion(id: isMerged ? "notch-origin" : mode.id, namespace: namespace)
    }
}
