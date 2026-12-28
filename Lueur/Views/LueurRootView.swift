import AppKit
import SwiftUI

private enum DockMetrics {
    static let diameter: CGFloat = 46
    static let spacing: CGFloat = 12
}

struct LueurRootView: View {
    @Bindable var state: LueurState
    let topAnchorInset: CGFloat
    let pointerLocation: () -> CGPoint?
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
                            .id(state.workspaceSession)
                            .transition(barTransition)
                        workspaceCard(for: mode)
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
            .offset(y: hideWorkspace ? -44 : 0)
            .scaleEffect(hideWorkspace ? 0.64 : 1, anchor: .top)
            .opacity(hideWorkspace ? 0 : 1)
            .animation(.spring(response: 0.38, dampingFraction: 0.80), value: hideWorkspace)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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

    private var cardTransition: AnyTransition {
        guard !reduceMotion else { return .opacity.animation(.linear(duration: 0.12)) }
        let lift = AnyTransition.scale(scale: 0.76, anchor: .top)
            .combined(with: .offset(y: -46))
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
