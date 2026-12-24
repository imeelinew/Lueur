import SwiftUI

struct LueurRootView: View {
    @Bindable var state: LueurState
    let topAnchorInset: CGFloat
    let onDragDelta: (CGSize) -> Void

    @Namespace private var glassNS
    @State private var lastDragTranslation: CGSize = .zero
    @State private var dropletFrames: [LueurMode: CGRect] = [:]

    private var isVisible: Bool {
        state.phase == .dock || state.activeMode != nil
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

            // spacing: 8 stays below the 12pt dock gap so resting circles remain pristine and undistorted,
            // while still merging smoothly during notch emergence (spacing: -14).
            GlassEffectContainer(spacing: 8) {
                VStack(spacing: 12) {
                    if let activeMode = state.activeMode {
                        expandedStack(for: activeMode)
                    } else {
                        dropletDock
                    }
                }
                .padding(.top, topAnchorInset)
            }
            .offset(y: isVisible ? 0 : -44)
            .scaleEffect(isVisible ? 1.0 : 0.58, anchor: .top)
            .opacity(isVisible ? 1.0 : 0.0)
            .animation(.spring(response: 0.44, dampingFraction: 0.76), value: state.phase)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: - 4 Liquid Glass Droplets (Unified Zero-Conflict Hover Tracking)

    private var dropletDock: some View {
        HStack(spacing: state.phase == .dock ? 12 : -14) {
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
                    proxy.frame(in: .named("lueur-dock"))
                } action: { newFrame in
                    dropletFrames[mode] = newFrame
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .coordinateSpace(name: "lueur-dock")
        .onContinuousHover(coordinateSpace: .named("lueur-dock")) { hoverPhase in
            guard state.phase == .dock else { return }
            switch hoverPhase {
            case .active(let location):
                updateHoveredMode(for: location)
            case .ended:
                if state.hoveredMode != nil {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                        state.hoveredMode = nil
                    }
                }
            }
        }
    }

    /// Deterministic hit-testing across all 4 droplet frames with sticky active lock & inter-droplet gap hysteresis.
    private func updateHoveredMode(for point: CGPoint) {
        let frames = LueurMode.allCases.compactMap { mode -> (LueurMode, CGRect)? in
            guard let frame = dropletFrames[mode], !frame.isEmpty else { return nil }
            return (mode, frame)
        }
        guard !frames.isEmpty else { return }

        // 1. Direct hit test first (switching immediately when pointer enters another droplet)
        if let directHit = frames.first(where: { $0.1.insetBy(dx: 0, dy: -4).contains(point) }) {
            if state.hoveredMode != directHit.0 {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.76)) {
                    state.hoveredMode = directHit.0
                    state.keyboardFocusedMode = nil
                }
            }
            return
        }

        // 2. If pointer is in the horizontal gap between droplets within the vertical band, keep current focus
        let minX = frames.map { $0.1.minX }.min() ?? 0
        let maxX = frames.map { $0.1.maxX }.max() ?? 0
        let minY = (frames.map { $0.1.minY }.min() ?? 0) - 4
        let maxY = (frames.map { $0.1.maxY }.max() ?? 0) + 4

        let inDockBand = point.x >= minX && point.x <= maxX && point.y >= minY && point.y <= maxY
        if inDockBand {
            if state.hoveredMode == nil,
               let nearest = frames.min(by: { abs($0.1.midX - point.x) < abs($1.1.midX - point.x) }) {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.76)) {
                    state.hoveredMode = nearest.0
                    state.keyboardFocusedMode = nil
                }
            }
            return
        }

        // 3. Pointer left the dock band
        if state.hoveredMode != nil {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                state.hoveredMode = nil
            }
        }
    }

    // MARK: - Expanded Liquid Glass Workspace

    private func expandedStack(for activeMode: LueurMode) -> some View {
        VStack(spacing: 10) {
            // Top whisper-quiet mode switcher & pin control
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    ForEach(LueurMode.allCases) { mode in
                        let selected = mode == activeMode
                        Button {
                            state.selectMode(mode)
                        } label: {
                            HStack(spacing: 5) {
                                ModeGlyph(mode: mode, size: 13, isActive: selected)
                                if selected {
                                    Text(mode.label)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(.primary)
                                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                                }
                            }
                            .padding(.horizontal, selected ? 11 : 8)
                            .frame(height: 28)
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .background {
                            if selected {
                                Capsule()
                                    .fill(.primary.opacity(0.10))
                            }
                        }
                        .animation(.spring(response: 0.32, dampingFraction: 0.78), value: activeMode)
                    }
                }
                .padding(3)
                .glassEffect(.regular.interactive(), in: Capsule())

                // Tear-off / Pin toggle bead
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                        state.isPinned.toggle()
                    }
                    state.onTogglePin?(state.isPinned)
                } label: {
                    Image(systemName: state.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(state.isPinned ? .primary : .secondary)
                        .frame(width: 32, height: 32)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .glassEffect(
                    state.isPinned
                        ? .regular.tint(activeMode.accentTint.opacity(0.22)).interactive()
                        : .regular.interactive(),
                    in: Circle()
                )
            }
            .gesture(tearOffDragGesture)

            // Main Liquid Glass Translation Surface (morphed from the active droplet)
            VStack(spacing: 0) {
                switch activeMode {
                case .word:
                    WordModeView(state: state)
                case .foreignToNative:
                    ForeignToNativeModeView(state: state)
                case .nativeToForeign:
                    NativeToForeignModeView(state: state)
                case .image:
                    ImageModeView(state: state)
                }
            }
            .frame(width: 446)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .glassEffectID(activeMode.id, in: glassNS)
            .overlay(alignment: .bottom) {
                if state.copiedLabel != nil {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                        Text(Copy.text(.feedbackCopied))
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .glassEffect(.regular, in: Capsule())
                    .offset(y: 38)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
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

// MARK: - Single Liquid Glass Droplet

private struct DropletPressButtonStyle: ButtonStyle {
    let isFocused: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : (isFocused ? 1.03 : 1.0))
            .animation(.spring(response: 0.24, dampingFraction: 0.72), value: configuration.isPressed)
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

                if isFocused {
                    Text(mode.label)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(.primary)
                        .fixedSize()
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .scale(scale: 0.88, anchor: .leading)),
                            removal: .opacity
                        ))
                }
            }
            .padding(.horizontal, isFocused ? 16 : 0)
            .frame(minWidth: 46, minHeight: 46, maxHeight: 46)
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
