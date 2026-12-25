import AppKit
import SwiftUI

final class LueurPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
final class NotchPanelController {
    let state: LueurState
    weak var statusItemButton: NSStatusBarButton?

    private var panel: LueurPanel?
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var localKeyMonitor: Any?
    private var resignActiveObserver: NSObjectProtocol?
    private var previousApp: NSRunningApplication?
    private var activeScreen: NSScreen?
    private var dismissGeneration: UInt64 = 0
    private var captureProcess: Process?
    private var captureCancelledExternally = false

    private let panelWidth: CGFloat = 580
    private let panelHeight: CGFloat = 620

    init(state: LueurState) {
        self.state = state
        wireCallbacks()
    }

    private func wireCallbacks() {
        state.onRequestCapture = { [weak self] in
            self?.beginScreenCapture()
        }
        state.onRequestDismiss = { [weak self] in
            self?.dismiss(restorePreviousApp: true)
        }
        state.onTogglePin = { [weak self] pinned in
            self?.panel?.isMovableByWindowBackground = pinned
            if !pinned {
                self?.recenterPanelUnderNotch(animated: true)
            }
        }
    }

    func toggle() {
        switch state.phase {
        case .hidden:
            present()
        case .dock, .expanded:
            dismiss(restorePreviousApp: true)
        case .capturing:
            cancelCapture()
        }
    }

    func present(phase targetOverride: LueurState.Phase? = nil) {
        let targetPhase = targetOverride ?? state.restorablePhase
        dismissGeneration &+= 1

        let frontApp = NSWorkspace.shared.frontmostApplication
        if frontApp?.bundleIdentifier != Bundle.main.bundleIdentifier {
            previousApp = frontApp
        }

        let screen = screenForMouseLocation()
        activeScreen = screen

        ensurePanelExists(on: screen)
        positionPanel(on: screen, animated: false)

        state.isPinned = false
        state.hoveredMode = nil
        state.keyboardFocusedMode = nil
        panel?.isMovableByWindowBackground = false

        NSApp.activate(ignoringOtherApps: true)
        panel?.makeKeyAndOrderFront(nil)
        installMonitors()

        // Allow one frame at hidden/notch origin before springing out
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            withAnimation(.spring(response: 0.40, dampingFraction: 0.78)) {
                self.state.phase = targetPhase
            }
        }
    }

    func dismiss(restorePreviousApp: Bool = false) {
        guard state.phase != .hidden else { return }
        removeMonitors()

        dismissGeneration &+= 1
        let generation = dismissGeneration

        state.hoveredMode = nil
        state.keyboardFocusedMode = nil
        state.isPinned = false

        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            state.phase = .hidden
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [weak self] in
            guard let self, self.dismissGeneration == generation, self.state.phase == .hidden else { return }
            self.panel?.orderOut(nil)
            // Reusing the hidden hosting view can leave stale hover regions after the notch animation.
            self.panel = nil
            if restorePreviousApp,
               NSApp.activationPolicy() != .regular,
               let previousApp = self.previousApp,
               previousApp.bundleIdentifier != Bundle.main.bundleIdentifier {
                previousApp.activate()
            }
        }
    }

    // MARK: - Native macOS Interactive Screenshot (/usr/sbin/screencapture)

    func beginScreenCapture() {
        guard state.phase != .capturing, captureProcess == nil else { return }

        let previousPhase: LueurState.Phase = state.activeMode.map { .expanded($0) } ?? .dock
        let screen = activeScreen ?? screenForMouseLocation()
        activeScreen = screen
        captureCancelledExternally = false

        removeMonitors()
        dismissGeneration &+= 1

        withAnimation(.spring(response: 0.22, dampingFraction: 0.88)) {
            state.hoveredMode = nil
            state.keyboardFocusedMode = nil
            state.phase = .capturing
        }

        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(160))
            guard let self, self.state.phase == .capturing, !self.captureCancelledExternally else { return }

            self.panel?.orderOut(nil)

            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("lueur-capture-\(UUID().uuidString).png")
            defer { try? FileManager.default.removeItem(at: tempURL) }

            let status = await self.runNativeScreenCapture(to: tempURL)

            guard !self.captureCancelledExternally else {
                self.state.phase = .hidden
                return
            }

            if status == 0,
               FileManager.default.fileExists(atPath: tempURL.path),
               let imageData = try? Data(contentsOf: tempURL),
               let image = NSImage(data: imageData) {
                self.state.capturedImage = image
                self.state.capturePixelSize = Self.pixelDimensions(of: image)
                self.state.imageResult = nil
                self.state.imageError = nil
                self.state.lastExpandedMode = .image

                self.restorePanelAfterCapture(on: screen, targetPhase: .expanded(.image))
                self.state.submitImageTranslation()
            } else {
                // Cancelled via Esc: restore the exact previous phase cleanly
                self.restorePanelAfterCapture(on: screen, targetPhase: previousPhase)
            }
        }
    }

    func cancelCapture() {
        captureCancelledExternally = true
        captureProcess?.terminate()
        captureProcess = nil
        removeMonitors()
        state.phase = .hidden
        panel?.orderOut(nil)
        panel = nil
    }

    private func runNativeScreenCapture(to outputURL: URL) async -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-i", "-x", outputURL.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice

        captureProcess = process
        defer {
            if captureProcess === process {
                captureProcess = nil
            }
        }

        return await withCheckedContinuation { continuation in
            process.terminationHandler = { terminatedProcess in
                continuation.resume(returning: terminatedProcess.terminationStatus)
            }
            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                continuation.resume(returning: -1)
            }
        }
    }

    private func restorePanelAfterCapture(on screen: NSScreen, targetPhase: LueurState.Phase) {
        ensurePanelExists(on: screen)
        positionPanel(on: screen, animated: false)
        NSApp.activate(ignoringOtherApps: true)
        panel?.makeKeyAndOrderFront(nil)
        installMonitors()

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                self.state.phase = targetPhase
            }
        }
    }

    private static func pixelDimensions(of image: NSImage) -> CGSize {
        if let rep = image.representations.first(where: { $0.pixelsWide > 0 && $0.pixelsHigh > 0 }) {
            return CGSize(width: rep.pixelsWide, height: rep.pixelsHigh)
        }
        if let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            return CGSize(width: cgImage.width, height: cgImage.height)
        }
        return CGSize(width: image.size.width.rounded(), height: image.size.height.rounded())
    }

    // MARK: - Panel Setup & Notch Geometry

    private func ensurePanelExists(on screen: NSScreen) {
        if panel != nil { return }

        let topInset = topNotchOffset(for: screen)
        let rootView = LueurRootView(
            state: state,
            topAnchorInset: topInset,
            onDragDelta: { [weak self] delta in
                self?.handleCardDrag(delta: delta)
            }
        )
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor

        let panel = LueurPanel(
            contentRect: NSRect(x: 0, y: 0, width: panelWidth, height: panelHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.acceptsMouseMovedEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.contentView = hostingView
        self.panel = panel
    }

    private func positionPanel(on screen: NSScreen, animated: Bool) {
        guard let panel else { return }
        let notchCenterX = notchHorizontalCenter(on: screen)
        let originX = notchCenterX - panelWidth / 2
        let originY = screen.frame.maxY - panelHeight
        let targetFrame = NSRect(x: originX, y: originY, width: panelWidth, height: panelHeight)
        panel.setFrame(targetFrame, display: true, animate: animated)
    }

    private func recenterPanelUnderNotch(animated: Bool) {
        guard let screen = activeScreen ?? NSScreen.main else { return }
        positionPanel(on: screen, animated: animated)
    }

    private func handleCardDrag(delta: CGSize) {
        guard let panel else { return }
        var origin = panel.frame.origin
        origin.x += delta.width
        origin.y -= delta.height
        panel.setFrameOrigin(origin)

        if !state.isPinned, let screen = activeScreen ?? NSScreen.main {
            let homeY = screen.frame.maxY - panelHeight
            let homeX = notchHorizontalCenter(on: screen) - panelWidth / 2
            let dist = hypot(origin.x - homeX, origin.y - homeY)
            if dist > 32 {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                    state.isPinned = true
                }
            }
        }
    }

    private func notchHorizontalCenter(on screen: NSScreen) -> CGFloat {
        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            return (left.maxX + right.minX) / 2
        }
        return screen.frame.midX
    }

    private func topNotchOffset(for screen: NSScreen) -> CGFloat {
        if screen.safeAreaInsets.top > 0 {
            return screen.safeAreaInsets.top + 8
        }
        let menuBarHeight = max(24, screen.frame.maxY - screen.visibleFrame.maxY)
        return menuBarHeight + 8
    }

    private func screenForMouseLocation() -> NSScreen {
        let mouseLoc = NSEvent.mouseLocation
        return NSScreen.screens.first(where: { NSMouseInRect(mouseLoc, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens[0]
    }

    private func isMouseInsideStatusItem() -> Bool {
        guard let buttonWindow = statusItemButton?.window else { return false }
        return buttonWindow.frame.insetBy(dx: -2, dy: -2).contains(NSEvent.mouseLocation)
    }

    // MARK: - Event Monitors (Keyboard Navigation & Outside Click Dismissal)

    private func installMonitors() {
        removeMonitors()

        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                guard let self,
                      !self.state.isPinned,
                      self.state.phase != .capturing,
                      !self.isMouseInsideStatusItem()
                else { return }
                self.dismiss(restorePreviousApp: false)
            }
        }

        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self else { return event }
            if !self.state.isPinned,
               self.state.phase != .capturing,
               let eventWindow = event.window,
               eventWindow !== self.panel,
               eventWindow !== self.statusItemButton?.window,
               eventWindow.level != .popUpMenu
            {
                self.dismiss(restorePreviousApp: false)
            }
            return event
        }

        resignActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self,
                      !self.state.isPinned,
                      self.state.phase != .capturing,
                      !self.isMouseInsideStatusItem()
                else { return }
                self.dismiss(restorePreviousApp: false)
            }
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            return self.handleLocalKeyDown(event) ? nil : event
        }
    }

    private func removeMonitors() {
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }
        if let localMouseMonitor {
            NSEvent.removeMonitor(localMouseMonitor)
            self.localMouseMonitor = nil
        }
        if let resignActiveObserver {
            NotificationCenter.default.removeObserver(resignActiveObserver)
            self.resignActiveObserver = nil
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
    }

    private func handleLocalKeyDown(_ event: NSEvent) -> Bool {
        // Ignore shortcuts when Settings window is key
        if let keyWindow = NSApp.keyWindow, keyWindow !== panel {
            return false
        }

        switch state.phase {
        case .hidden, .capturing:
            return false

        case .dock:
            switch event.keyCode {
            case 53: // Esc
                dismiss(restorePreviousApp: true)
                return true
            case 123: // Left arrow
                state.moveDockFocus(delta: -1)
                return true
            case 124: // Right arrow
                state.moveDockFocus(delta: 1)
                return true
            case 36: // Return
                if let focused = state.focusedDockMode {
                    state.selectMode(focused)
                    return true
                }
                return false
            case 18: // 1
                state.selectMode(.word)
                return true
            case 19: // 2
                state.selectMode(.translate)
                return true
            case 20: // 3
                state.selectMode(.image)
                return true
            case 21: // 4
                state.selectMode(.liveCaption)
                return true
            default:
                return false
            }

        case .expanded:
            if event.keyCode == 53 { // Esc returns to dock
                state.returnToDock()
                return true
            }
            // Local shortcut to swap language direction
            if let swapBinding = AppShortcutSlot.swapDirection.shortcut, swapBinding.matches(event: event) {
                state.swapActiveDirection()
                return true
            }
            // Cmd + 1..3 switches workspace tabs seamlessly while typing
            if event.modifierFlags.contains(.command) {
                switch event.keyCode {
                case 18: state.selectMode(.word, fromExpandedBar: true); return true
                case 19: state.selectMode(.translate, fromExpandedBar: true); return true
                case 20: state.selectMode(.image, fromExpandedBar: true); return true
                case 43: // Cmd + , opens Settings
                    state.onOpenSettings?(nil)
                    return true
                default: break
                }
            }
            return false
        }
    }
}
