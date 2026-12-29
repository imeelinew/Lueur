import AppKit
import Foundation
import Observation
import Sparkle

@MainActor
@Observable
final class UpdateController {
    private(set) var canCheckForUpdates = false
    private var autoCheckRevision: UInt64 = 0

    @ObservationIgnored private let updaterController: SPUStandardUpdaterController
    @ObservationIgnored private var canCheckObservation: NSKeyValueObservation?
    @ObservationIgnored private var autoCheckObservation: NSKeyValueObservation?

    var automaticallyChecksForUpdates: Bool {
        get {
            _ = autoCheckRevision
            return updaterController.updater.automaticallyChecksForUpdates
        }
        set {
            updaterController.updater.automaticallyChecksForUpdates = newValue
            autoCheckRevision &+= 1
        }
    }

    init() {
        let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        let controller = SPUStandardUpdaterController(
            startingUpdater: !isRunningTests,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
        self.updaterController = controller
        self.canCheckForUpdates = controller.updater.canCheckForUpdates

        canCheckObservation = controller.updater.observe(
            \.canCheckForUpdates,
            options: [.initial, .new]
        ) { [weak self] updater, _ in
            let available = updater.canCheckForUpdates
            Task { @MainActor [weak self] in
                self?.canCheckForUpdates = available
            }
        }

        autoCheckObservation = controller.updater.observe(
            \.automaticallyChecksForUpdates,
            options: [.new]
        ) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.autoCheckRevision &+= 1
            }
        }
    }

    func checkForUpdates() {
        guard canCheckForUpdates else { return }
        NSApp.activate(ignoringOtherApps: true)
        updaterController.checkForUpdates(nil)
    }
}
