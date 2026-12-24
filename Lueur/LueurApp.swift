import AppKit
import SwiftUI

@main
struct LueurApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            Button(Copy.text(.menubarSummon)) {
                appDelegate.controller.toggle()
            }
            .keyboardShortcut(" ", modifiers: [.option])

            Divider()

            ForEach(LueurMode.allCases) { mode in
                Button(mode.label) {
                    appDelegate.controller.presentModeDirectly(mode)
                }
            }

            Divider()

            SettingsLink {
                Text(Copy.text(.menubarSettings))
            }
            .keyboardShortcut(",", modifiers: [.command])

            Button(Copy.text(.menubarQuit)) {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: [.command])
        } label: {
            Image(systemName: "sparkles")
                .symbolRenderingMode(.hierarchical)
        }

        Settings {
            SettingsView(state: appDelegate.state)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let state = LueurState()
    lazy var controller = NotchPanelController(state: state)
    private let hotKeyManager = HotKeyManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        registerHotKey(state.hotKeyCombo)
        state.onHotKeyChanged = { [weak self] combo in
            self?.registerHotKey(combo)
        }

        // Present droplets once on launch so the user immediately sees the notch emergence style
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.controller.presentDock()
        }
    }

    private func registerHotKey(_ combo: HotKeyCombo) {
        hotKeyManager.register(combo: combo) { [weak self] in
            self?.controller.toggle()
        }
    }
}
