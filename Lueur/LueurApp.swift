import AppKit
import SwiftUI

@main
struct LueurApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let state = LueurState()
    lazy var controller = NotchPanelController(state: state)
    lazy var settingsWindowController = SettingsWindowController(state: state)

    private var statusItem: NSStatusItem?
    private var contextMenu: NSMenu?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        state.appearance.apply()

        state.onOpenSettings = { [weak self] tab in
            self?.openSettings(tab: tab)
        }

        setupStatusItem()
        GlobalHotkeyManager.shared.start(shortcut: AppShortcutSlot.togglePanel.shortcut) { [weak self] in
            self?.controller.toggle()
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
            action: #selector(handleOpenSettingsMenuItem),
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

    @objc private func handleOpenSettingsMenuItem() {
        openSettings(tab: nil)
    }

    func openSettings(tab: SettingsTab? = nil) {
        controller.dismiss()
        settingsWindowController.show(tab: tab)
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication, hasVisibleWindows flag: Bool
    ) -> Bool {
        if NSApp.activationPolicy() == .regular {
            settingsWindowController.show()
        } else {
            controller.presentDock()
        }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
