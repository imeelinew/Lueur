import AppKit
import SwiftUI

@main
struct LueurApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            SettingsView(state: appDelegate.state)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let state = LueurState()
    lazy var controller = NotchPanelController(state: state)
    private let hotKeyManager = HotKeyManager()

    private var statusItem: NSStatusItem?
    private var contextMenu: NSMenu?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        setupStatusItem()
        registerHotKey(state.hotKeyCombo)
        state.onHotKeyChanged = { [weak self] combo in
            self?.registerHotKey(combo)
        }

        // Present droplets once on launch so the user immediately sees the notch emergence style
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.controller.presentDock()
        }
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            let image = NSImage(
                systemSymbolName: "sparkles",
                accessibilityDescription: Copy.text(.appName)
            )
            image?.isTemplate = true
            button.image = image
            button.target = self
            button.action = #selector(handleStatusItemClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        let menu = NSMenu()
        menu.delegate = self

        let settingsItem = NSMenuItem(
            title: Copy.text(.menubarSettings),
            action: #selector(openSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: Copy.text(.menubarQuit),
            action: #selector(quitApp),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        self.contextMenu = menu
        self.statusItem = item
    }

    @objc private func handleStatusItemClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            controller.toggle()
            return
        }

        let isRightClick = event.type == .rightMouseUp
            || (event.type == .leftMouseUp && event.modifierFlags.contains(.control))

        if isRightClick {
            guard let statusItem, let contextMenu else { return }
            statusItem.menu = contextMenu
            statusItem.button?.performClick(nil)
        } else {
            controller.toggle()
        }
    }

    func menuDidClose(_ menu: NSMenu) {
        // Detach menu immediately after closing so subsequent left-clicks trigger toggle() directly
        statusItem?.menu = nil
    }

    @objc private func openSettings() {
        controller.dismiss()

        if settingsWindow == nil {
            let hostingController = NSHostingController(rootView: SettingsView(state: state))
            let window = NSWindow(contentViewController: hostingController)
            window.title = Copy.text(.appName)
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            self.settingsWindow = window
        }

        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    private func registerHotKey(_ combo: HotKeyCombo) {
        hotKeyManager.register(combo: combo) { [weak self] in
            self?.controller.toggle()
        }
    }
}
