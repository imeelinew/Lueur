import AppKit
import ScreenCaptureKit
import SwiftUI

final class LueurPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
final class NotchPanelController {
    let state: LueurState
    private var panel: LueurPanel?
    private var capturePanel: LueurPanel?
    private var globalMouseMonitor: Any?
    private var localKeyMonitor: Any?
    private var previousApp: NSRunningApplication?
    private var activeScreen: NSScreen?

    private let panelWidth: CGFloat = 560
    private let panelHeight: CGFloat = 560

    init(state: LueurState) {
        self.state = state
        wireCallbacks()
    }

    private func wireCallbacks() {
        state.onRequestCapture = { [weak self] in
            self?.beginScreenCapture()
        }
        state.onRequestDismiss = { [weak self] in
            self?.dismiss()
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
            presentDock()
        case .dock, .expanded:
            dismiss()
        case .capturing:
            cancelCapture(returnToDock: false)
        }
    }

    func presentDock() {
        previousApp = NSWorkspace.shared.frontmostApplication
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
            withAnimation(.spring(response: 0.42, dampingFraction: 0.74)) {
                self.state.phase = .dock
            }
        }
    }

    func presentModeDirectly(_ mode: LueurMode) {
        if state.phase == .hidden {
            presentDock()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { [weak self] in
                self?.state.selectMode(mode)
            }
        } else {
            state.selectMode(mode)
        }
    }

    func dismiss() {
        guard state.phase != .hidden else { return }
        removeMonitors()
        closeCaptureOverlay()

        state.hoveredMode = nil
        state.keyboardFocusedMode = nil
        state.isPinned = false

        withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
            state.phase = .hidden
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [weak self] in
            guard let self, self.state.phase == .hidden else { return }
            self.panel?.orderOut(nil)
            // Reusing the hidden hosting view can leave stale hover regions after the notch animation.
            self.panel = nil
            if let previousApp = self.previousApp,
               previousApp.bundleIdentifier != Bundle.main.bundleIdentifier {
                previousApp.activate()
            }
        }
    }

    func beginScreenCapture() {
        let screen = activeScreen ?? screenForMouseLocation()
        activeScreen = screen

        withAnimation(.spring(response: 0.26, dampingFraction: 0.88)) {
            state.hoveredMode = nil
            state.keyboardFocusedMode = nil
            state.phase = .capturing
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self] in
            guard let self, self.state.phase == .capturing else { return }
            self.panel?.orderOut(nil)
            self.showCaptureOverlay(on: screen)
        }
    }

    func cancelCapture(returnToDock: Bool) {
        closeCaptureOverlay()
        if returnToDock {
            guard let screen = activeScreen ?? NSScreen.main else { return }
            ensurePanelExists(on: screen)
            positionPanel(on: screen, animated: false)
            NSApp.activate(ignoringOtherApps: true)
            panel?.makeKeyAndOrderFront(nil)
            installMonitors()
            withAnimation(.spring(response: 0.40, dampingFraction: 0.76)) {
                state.phase = .dock
            }
        } else {
            state.phase = .hidden
            removeMonitors()
        }
    }

    private func completeCapture(rectInScreenView: CGRect, on screen: NSScreen) {
        closeCaptureOverlay()
        state.capturePixelSize = CGSize(
            width: max(80, rectInScreenView.width.rounded()),
            height: max(48, rectInScreenView.height.rounded())
        )

        Task { @MainActor [weak self] in
            guard let self else { return }
            let image = await self.tryCaptureRegion(rectInScreenView: rectInScreenView, on: screen)
            self.state.capturedImage = image

            self.ensurePanelExists(on: screen)
            self.positionPanel(on: screen, animated: false)
            NSApp.activate(ignoringOtherApps: true)
            self.panel?.makeKeyAndOrderFront(nil)
            self.installMonitors()

            withAnimation(.spring(response: 0.44, dampingFraction: 0.78)) {
                self.state.phase = .expanded(.image)
            }
        }
    }

    private func tryCaptureRegion(rectInScreenView: CGRect, on screen: NSScreen) async -> NSImage? {
        // Only invoke ScreenCaptureKit if permission is already granted, so UI prototype never stalls on a system prompt
        guard CGPreflightScreenCaptureAccess() else { return nil }
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            let screenNumber = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
            guard let display = content.displays.first(where: { $0.displayID == screenNumber }) ?? content.displays.first else {
                return nil
            }
            let filter = SCContentFilter(display: display, excludingWindows: [])
            let config = SCStreamConfiguration()
            let scale = screen.backingScaleFactor
            config.sourceRect = rectInScreenView
            config.width = max(2, Int(rectInScreenView.width * scale))
            config.height = max(2, Int(rectInScreenView.height * scale))
            config.showsCursor = false

            let cgImage = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
            return NSImage(cgImage: cgImage, size: rectInScreenView.size)
        } catch {
            return nil
        }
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
                withAnimation(.spring(response: 0.30, dampingFraction: 0.80)) {
                    state.isPinned = true
                }
            }
        }
    }

    private func showCaptureOverlay(on screen: NSScreen) {
        closeCaptureOverlay()
        let overlayView = CaptureOverlayView(
            onComplete: { [weak self] rect in
                self?.completeCapture(rectInScreenView: rect, on: screen)
            },
            onCancel: { [weak self] in
                self?.cancelCapture(returnToDock: true)
            }
        )
        let hostingView = NSHostingView(rootView: overlayView)
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor

        let overlay = LueurPanel(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        overlay.isOpaque = false
        overlay.backgroundColor = .clear
        overlay.hasShadow = false
        overlay.level = .screenSaver
        overlay.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        overlay.contentView = hostingView
        overlay.makeKeyAndOrderFront(nil)
        self.capturePanel = overlay
    }

    private func closeCaptureOverlay() {
        capturePanel?.orderOut(nil)
        capturePanel = nil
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
        // Standard menu bar height fallback on non-notch displays
        let menuBarHeight = max(24, screen.frame.maxY - screen.visibleFrame.maxY)
        return menuBarHeight + 8
    }

    private func screenForMouseLocation() -> NSScreen {
        let mouseLoc = NSEvent.mouseLocation
        return NSScreen.screens.first(where: { NSMouseInRect(mouseLoc, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens[0]
    }

    // MARK: - Event Monitors (Keyboard Navigation & Outside Click Dismissal)

    private func installMonitors() {
        removeMonitors()

        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.state.isPinned, self.state.phase != .capturing else { return }
                self.dismiss()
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
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
    }

    private func handleLocalKeyDown(_ event: NSEvent) -> Bool {
        // Ignore shortcuts when Settings window is key
        if let keyWindow = NSApp.keyWindow, keyWindow !== panel, keyWindow !== capturePanel {
            return false
        }

        switch state.phase {
        case .hidden:
            return false

        case .capturing:
            if event.keyCode == 53 { // Esc
                cancelCapture(returnToDock: true)
                return true
            }
            if event.keyCode == 36 || event.keyCode == 49 { // Return / Space quick demo capture
                if let screen = activeScreen ?? NSScreen.main {
                    let demoRect = CGRect(
                        x: screen.frame.width * 0.35,
                        y: screen.frame.height * 0.30,
                        width: 420,
                        height: 210
                    )
                    completeCapture(rectInScreenView: demoRect, on: screen)
                }
                return true
            }
            return false

        case .dock:
            switch event.keyCode {
            case 53: // Esc
                dismiss()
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
                state.selectMode(.foreignToNative)
                return true
            case 20: // 3
                state.selectMode(.nativeToForeign)
                return true
            case 21: // 4
                state.selectMode(.image)
                return true
            default:
                return false
            }

        case .expanded:
            if event.keyCode == 53 { // Esc returns to dock first
                state.returnToDock()
                return true
            }
            // Cmd + 1..4 switches mode seamlessly while typing
            if event.modifierFlags.contains(.command) {
                switch event.keyCode {
                case 18: state.selectMode(.word); return true
                case 19: state.selectMode(.foreignToNative); return true
                case 20: state.selectMode(.nativeToForeign); return true
                case 21: state.selectMode(.image); return true
                default: break
                }
            }
            return false
        }
    }
}
