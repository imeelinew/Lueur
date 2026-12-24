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

    // MARK: - Liquid Glass Droplets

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
                .padding(.vertical, 4)
                .contentShape(Rectangle())
                .onHover { inside in
                    if inside {
                        setDockHover(mode)
                    }
                }
            }
        }
        // Keep the current label open across gaps. Only leaving the row clears it.
        .contentShape(Rectangle())
        .onHover { inside in
            if !inside { setDockHover(nil) }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
    }

    private func setDockHover(_ mode: LueurMode?) {
        guard state.phase == .dock, state.hoveredMode != mode else { return }
        withAnimation(.smooth(duration: 0.22)) {
            state.hoveredMode = mode
            if mode != nil { state.keyboardFocusedMode = nil }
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

                Text(mode.label)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(.primary)
                    .fixedSize()
                    .opacity(isFocused ? 1 : 0)
                    .frame(width: isFocused ? nil : 0, alignment: .leading)
                    .clipped()
                    .accessibilityHidden(!isFocused)
            }
            .padding(.horizontal, isFocused ? 16 : 0)
            .frame(minWidth: 46, minHeight: 46, maxHeight: 46)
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
