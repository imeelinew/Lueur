import SwiftUI

struct LueurRootView: View {
    @Bindable var state: LueurState
    let topAnchorInset: CGFloat
    let onDragDelta: (CGSize) -> Void

    @Namespace private var glassNS
    @State private var lastDragTranslation: CGSize = .zero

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

            GlassEffectContainer(spacing: 16) {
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

    // MARK: - 4 Liquid Glass Droplets (Spotlight-inspired Notch Emergence)

    private var dropletDock: some View {
        HStack(spacing: state.phase == .dock ? 10 : -14) {
            ForEach(LueurMode.allCases) { mode in
                let isFocused = state.focusedDockMode == mode
                DropletButton(
                    mode: mode,
                    isFocused: isFocused,
                    isMerged: state.phase != .dock,
                    namespace: glassNS,
                    onHoverChanged: { hovering in
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.74)) {
                            if hovering {
                                if state.hoveredMode != mode {
                                    state.hoveredMode = mode
                                    state.keyboardFocusedMode = nil
                                    state.performHaptic(.alignment)
                                }
                            } else if state.hoveredMode == mode {
                                state.hoveredMode = nil
                            }
                        }
                    },
                    onTap: {
                        state.selectMode(mode)
                    }
                )
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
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
                    state.performHaptic(.alignment)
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
                        Text(LueurCopy.Feedback.copied)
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

private struct DropletButton: View {
    let mode: LueurMode
    let isFocused: Bool
    let isMerged: Bool
    let namespace: Namespace.ID
    let onHoverChanged: (Bool) -> Void
    let onTap: () -> Void

    @State private var isPressed = false

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: isFocused ? 8 : 0) {
                ModeGlyph(mode: mode, size: 16, isActive: isFocused)
                    .frame(width: 24, height: 24)

                if isFocused {
                    Text(mode.label)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(.primary)
                        .fixedSize()
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .scale(scale: 0.86, anchor: .leading)),
                            removal: .opacity
                        ))

                    Text(mode.keyHint)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                        .frame(width: 17, height: 17)
                        .background(Circle().fill(.primary.opacity(0.08)))
                        .transition(.opacity.combined(with: .scale(scale: 0.7)))
                }
            }
            .padding(.horizontal, isFocused ? 14 : 10)
            .frame(height: 44)
            .frame(minWidth: 44)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .scaleEffect(isPressed ? 0.94 : (isFocused ? 1.03 : 1.0))
        .glassEffect(
            isFocused
                ? .regular.tint(mode.accentTint.opacity(0.14)).interactive()
                : .regular.interactive(),
            in: Capsule()
        )
        .glassEffectID(mode.id, in: namespace)
        .glassEffectUnion(id: isMerged ? "notch-origin" : mode.id, namespace: namespace)
        .onHover { hovering in
            onHoverChanged(hovering)
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressed {
                        withAnimation(.easeOut(duration: 0.1)) { isPressed = true }
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { isPressed = false }
                }
        )
    }
}
