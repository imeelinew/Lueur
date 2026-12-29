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
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSMenuItemValidation {
    let state = LueurState()
    let updateController = UpdateController()
    lazy var controller = NotchPanelController(state: state)
    lazy var settingsWindowController = SettingsWindowController(
        state: state,
        updateController: updateController
    )

    private var statusItem: NSStatusItem?
    private var contextMenu: NSMenu?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        state.appearance.apply()
        setupMainMenu()

        // Ensure SwiftUI scene bootstrap does not overwrite the standard Edit/Window responder menu.
        DispatchQueue.main.async { [weak self] in
            self?.setupMainMenu()
        }

        state.onOpenSettings = { [weak self] tab in
            self?.openSettings(tab: tab)
        }
        updateController.onPresentUpdatesUI = { [weak self] in
            self?.openSettings(tab: .general)
        }

        setupStatusItem()
        GlobalHotkeyManager.shared.start(shortcut: AppShortcutSlot.togglePanel.shortcut) { [weak self] in
            self?.controller.toggle()
        }

        // Present droplets once on launch so the user immediately sees the notch emergence style
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.controller.present(phase: .dock)
        }
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // Application menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        let settingsItem = NSMenuItem(
            title: Copy.text(.menubarSettings),
            action: #selector(handleOpenSettingsMenuItem),
            keyEquivalent: ","
        )
        settingsItem.target = self
        appMenu.addItem(settingsItem)
        let checkForUpdatesItem = NSMenuItem(
            title: Copy.text(.menubarCheckForUpdates),
            action: #selector(handleCheckForUpdatesMenuItem),
            keyEquivalent: Copy.empty
        )
        checkForUpdatesItem.target = self
        appMenu.addItem(checkForUpdatesItem)
        appMenu.addItem(.separator())
        let quitItem = NSMenuItem(
            title: Copy.text(.menubarQuit),
            action: #selector(quitApp),
            keyEquivalent: "q"
        )
        quitItem.target = self
        appMenu.addItem(quitItem)
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // Standard Edit menu so Cmd+Z/Shift+Cmd+Z/X/C/V/A work in NSTextField & NSSecureTextField
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: Copy.text(.menuEdit))
        editMenu.addItem(withTitle: Copy.text(.menuUndo), action: Selector(("undo:")), keyEquivalent: "z")
        let redoItem = NSMenuItem(title: Copy.text(.menuRedo), action: Selector(("redo:")), keyEquivalent: "z")
        redoItem.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(redoItem)
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: Copy.text(.menuCut), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: Copy.text(.menuCopy), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: Copy.text(.menuPaste), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: Copy.text(.menuSelectAll), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        // Window menu
        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: Copy.text(.menuWindow))
        windowMenu.addItem(
            withTitle: Copy.text(.menuCloseWindow),
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w"
        )
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        NSApp.mainMenu = mainMenu
        NSApp.windowsMenu = windowMenu
    }

    private static func dawnIcon() -> NSImage {
        // Dawn at menu-bar scale. Shift down 0.5 pt to balance the solid sun.
        let image = NSImage(size: NSSize(width: 18, height: 16), flipped: true) { _ in
            NSColor.black.setFill()
            let sun = NSBezierPath()
            sun.appendArc(withCenter: NSPoint(x: 9, y: 8), radius: 6.5,
                          startAngle: 180, endAngle: 360)
            sun.close()
            sun.fill()

            for bar in [
                NSRect(x: 0, y: 9, width: 18, height: 2),
                NSRect(x: 3, y: 12, width: 12, height: 1.5),
                NSRect(x: 6.5, y: 14.5, width: 5, height: 1)
            ] {
                let radius = bar.height / 2
                NSBezierPath(roundedRect: bar, xRadius: radius, yRadius: radius).fill()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = Copy.text(.appName)
        return image
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = Self.dawnIcon()
            button.target = self
            button.action = #selector(handleStatusItemClick(_:))
            button.sendAction(on: [.leftMouseDown, .rightMouseDown])
            controller.statusItemButton = button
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

        let checkForUpdatesItem = NSMenuItem(
            title: Copy.text(.menubarCheckForUpdates),
            action: #selector(handleCheckForUpdatesMenuItem),
            keyEquivalent: Copy.empty
        )
        checkForUpdatesItem.target = self
        menu.addItem(checkForUpdatesItem)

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

        let isRightClick = event.type == .rightMouseDown
            || (event.type == .leftMouseDown && event.modifierFlags.contains(.control))

        if isRightClick {
            guard let statusItem, let contextMenu else { return }
            statusItem.menu = contextMenu
            defer { statusItem.menu = nil }
            sender.performClick(nil)
        } else {
            controller.toggle()
        }
    }

    func menuDidClose(_ menu: NSMenu) {
        statusItem?.menu = nil
    }

    @objc private func handleOpenSettingsMenuItem() {
        openSettings(tab: nil)
    }

    @objc private func handleCheckForUpdatesMenuItem() {
        openSettings(tab: .general)
        updateController.checkForUpdates()
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(handleCheckForUpdatesMenuItem) {
            return updateController.canCheckForUpdates
        }
        return true
    }

    func openSettings(tab: SettingsTab? = nil) {
        controller.dismiss(restorePreviousApp: false)
        settingsWindowController.show(tab: tab)
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication, hasVisibleWindows flag: Bool
    ) -> Bool {
        if NSApp.activationPolicy() == .regular {
            settingsWindowController.show()
        } else {
            controller.present()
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
