import AppKit
import Foundation
import Observation
import Sparkle

enum UpdateChannel: String, CaseIterable, Identifiable, Sendable {
    case stable

    var id: String { rawValue }

    var title: String {
        switch self {
        case .stable:
            return Copy.text(.settingsUpdatesChannelStable)
        }
    }
}

enum UpdateStatus: Equatable {
    case upToDate
    case checking
    case updateAvailable(version: String, infoURL: URL?)
    case downloading(version: String, received: UInt64, expected: UInt64)
    case extracting(version: String, progress: Double)
    case readyToInstall(version: String)
    case installing
    case error(String)
}

@MainActor
@Observable
final class UpdateController {
    static let repositoryURL = URL(string: "https://github.com/imeelinew/Lueur")!
    static let releasesURL = URL(string: "https://github.com/imeelinew/Lueur/releases")!

    private static let infoShortVersionKey = "CFBundleShortVersionString"
    private static let fallbackShortVersion = "-"

    private(set) var status: UpdateStatus = .upToDate
    var updateChannel: UpdateChannel = .stable
    private(set) var canCheckForUpdates = false
    private(set) var lastUpdateCheckDate: Date?
    private var preferenceRevision: UInt64 = 0

    var onPresentUpdatesUI: (() -> Void)?

    @ObservationIgnored private let driverBridge = SparkleUserDriverBridge()
    @ObservationIgnored private var updater: SPUUpdater!
    @ObservationIgnored private var canCheckObservation: NSKeyValueObservation?
    @ObservationIgnored private var autoCheckObservation: NSKeyValueObservation?
    @ObservationIgnored private var autoDownloadObservation: NSKeyValueObservation?
    @ObservationIgnored private var activeCancellation: (() -> Void)?
    @ObservationIgnored private var pendingChoiceReply: ((SPUUserUpdateChoice) -> Void)?
    @ObservationIgnored private var pendingInfoOnlyURL: URL?
    @ObservationIgnored private var activeVersion: String = Copy.empty
    @ObservationIgnored private var isCancelling = false

    var currentVersionString: String {
        Bundle.main.object(forInfoDictionaryKey: Self.infoShortVersionKey) as? String
            ?? Self.fallbackShortVersion
    }

    var automaticallyChecksForUpdates: Bool {
        get {
            _ = preferenceRevision
            return updater.automaticallyChecksForUpdates
        }
        set {
            updater.automaticallyChecksForUpdates = newValue
            if !newValue && updater.automaticallyDownloadsUpdates {
                updater.automaticallyDownloadsUpdates = false
            }
            preferenceRevision &+= 1
        }
    }

    var automaticallyDownloadsUpdates: Bool {
        get {
            _ = preferenceRevision
            return updater.automaticallyDownloadsUpdates
        }
        set {
            updater.automaticallyDownloadsUpdates = newValue
            preferenceRevision &+= 1
        }
    }

    var allowsAutomaticUpdates: Bool {
        _ = preferenceRevision
        return updater.allowsAutomaticUpdates
    }

    init() {
        driverBridge.owner = self
        let bundle = Bundle.main
        let updater = SPUUpdater(
            hostBundle: bundle,
            applicationBundle: bundle,
            userDriver: driverBridge,
            delegate: driverBridge
        )
        self.updater = updater
        self.canCheckForUpdates = updater.canCheckForUpdates
        self.lastUpdateCheckDate = updater.lastUpdateCheckDate

        canCheckObservation = updater.observe(
            \.canCheckForUpdates,
            options: [.initial, .new]
        ) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.canCheckForUpdates = self.updater.canCheckForUpdates
            }
        }

        autoCheckObservation = updater.observe(
            \.automaticallyChecksForUpdates,
            options: [.new]
        ) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.preferenceRevision &+= 1
            }
        }

        autoDownloadObservation = updater.observe(
            \.automaticallyDownloadsUpdates,
            options: [.new]
        ) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.preferenceRevision &+= 1
            }
        }

        let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        if !isRunningTests {
            do {
                try updater.start()
            } catch {
                status = .error(error.localizedDescription)
            }
        }
    }

    func checkForUpdates() {
        guard canCheckForUpdates else { return }
        isCancelling = false
        updater.checkForUpdates()
    }

    func installAvailableUpdate() {
        if let infoURL = pendingInfoOnlyURL {
            NSWorkspace.shared.open(infoURL)
            dismissAvailableUpdate()
            return
        }
        guard let reply = pendingChoiceReply else { return }
        pendingChoiceReply = nil
        pendingInfoOnlyURL = nil
        reply(.install)
    }

    func cancelUpdateOperation() {
        guard let cancel = activeCancellation else {
            dismissAvailableUpdate()
            return
        }
        isCancelling = true
        activeCancellation = nil
        cancel()
        status = .upToDate
    }

    func dismissAvailableUpdate() {
        activeCancellation = nil
        pendingInfoOnlyURL = nil
        if let reply = pendingChoiceReply {
            pendingChoiceReply = nil
            reply(.dismiss)
        }
        status = .upToDate
    }

    // MARK: - Sparkle Driver Callbacks

    fileprivate func handlePermissionRequest(
        reply: @escaping (SUUpdatePermissionResponse) -> Void
    ) {
        let response = SUUpdatePermissionResponse(
            automaticUpdateChecks: true,
            automaticUpdateDownloading: NSNumber(value: false),
            sendSystemProfile: false
        )
        reply(response)
    }

    fileprivate func handleCheckInitiated(cancellation: @escaping () -> Void) {
        isCancelling = false
        pendingChoiceReply = nil
        pendingInfoOnlyURL = nil
        activeCancellation = cancellation
        status = .checking
    }

    fileprivate func handleUpdateFound(
        item: SUAppcastItem,
        state: SPUUserUpdateState,
        reply: @escaping (SPUUserUpdateChoice) -> Void
    ) {
        activeCancellation = nil
        lastUpdateCheckDate = updater.lastUpdateCheckDate ?? Date()
        let version = item.displayVersionString
        activeVersion = version
        pendingChoiceReply = reply

        if item.isInformationOnlyUpdate {
            pendingInfoOnlyURL = item.infoURL ?? Self.releasesURL
            status = .updateAvailable(version: version, infoURL: item.infoURL)
            return
        }

        pendingInfoOnlyURL = nil
        if state.stage == .installing {
            status = .readyToInstall(version: version)
        } else {
            status = .updateAvailable(version: version, infoURL: item.infoURL)
        }
    }

    fileprivate func handleUpdateNotFound(acknowledgement: @escaping () -> Void) {
        activeCancellation = nil
        pendingChoiceReply = nil
        pendingInfoOnlyURL = nil
        lastUpdateCheckDate = updater.lastUpdateCheckDate ?? Date()
        status = .upToDate
        acknowledgement()
    }

    fileprivate func handleUpdaterError(
        _ error: Error,
        acknowledgement: @escaping () -> Void
    ) {
        activeCancellation = nil
        pendingChoiceReply = nil
        pendingInfoOnlyURL = nil
        lastUpdateCheckDate = updater.lastUpdateCheckDate
        if isCancelling {
            isCancelling = false
            status = .upToDate
        } else {
            status = .error(error.localizedDescription)
        }
        acknowledgement()
    }

    fileprivate func handleDownloadInitiated(cancellation: @escaping () -> Void) {
        isCancelling = false
        activeCancellation = cancellation
        status = .downloading(version: activeVersion, received: 0, expected: 0)
    }

    fileprivate func handleExpectedContentLength(_ expected: UInt64) {
        if case .downloading(let version, let received, _) = status {
            status = .downloading(version: version, received: received, expected: expected)
        } else {
            status = .downloading(version: activeVersion, received: 0, expected: expected)
        }
    }

    fileprivate func handleReceivedData(length: UInt64) {
        if case .downloading(let version, let received, let expected) = status {
            status = .downloading(version: version, received: received + length, expected: expected)
        }
    }

    fileprivate func handleStartedExtracting() {
        activeCancellation = nil
        status = .extracting(version: activeVersion, progress: 0)
    }

    fileprivate func handleExtractionProgress(_ progress: Double) {
        status = .extracting(version: activeVersion, progress: min(max(progress, 0), 1))
    }

    fileprivate func handleReadyToInstall(reply: @escaping (SPUUserUpdateChoice) -> Void) {
        activeCancellation = nil
        pendingChoiceReply = reply
        status = .readyToInstall(version: activeVersion)
    }

    fileprivate func handleInstalling() {
        activeCancellation = nil
        pendingChoiceReply = nil
        status = .installing
    }

    fileprivate func handleInstalledAndRelaunched(acknowledgement: @escaping () -> Void) {
        activeCancellation = nil
        pendingChoiceReply = nil
        pendingInfoOnlyURL = nil
        lastUpdateCheckDate = updater.lastUpdateCheckDate ?? Date()
        status = .upToDate
        acknowledgement()
    }

    fileprivate func handleDismissInstallation() {
        activeCancellation = nil
        pendingChoiceReply = nil
        pendingInfoOnlyURL = nil
        isCancelling = false
        if case .error = status {
            return
        }
        status = .upToDate
    }

    fileprivate func handleFocus() {
        onPresentUpdatesUI?()
    }

    fileprivate func handleUpdateCycleFinished() {
        lastUpdateCheckDate = updater.lastUpdateCheckDate
    }
}

@MainActor
private final class SparkleUserDriverBridge: NSObject, SPUUserDriver, SPUUpdaterDelegate {
    weak var owner: UpdateController?

    func show(
        _ request: SPUUpdatePermissionRequest,
        reply: @escaping (SUUpdatePermissionResponse) -> Void
    ) {
        owner?.handlePermissionRequest(reply: reply)
    }

    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {
        owner?.handleCheckInitiated(cancellation: cancellation)
    }

    func showUpdateFound(
        with appcastItem: SUAppcastItem,
        state: SPUUserUpdateState,
        reply: @escaping (SPUUserUpdateChoice) -> Void
    ) {
        owner?.handleUpdateFound(item: appcastItem, state: state, reply: reply)
    }

    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}

    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: any Error) {}

    func showUpdateNotFoundWithError(
        _ error: any Error,
        acknowledgement: @escaping () -> Void
    ) {
        owner?.handleUpdateNotFound(acknowledgement: acknowledgement)
    }

    func showUpdaterError(
        _ error: any Error,
        acknowledgement: @escaping () -> Void
    ) {
        owner?.handleUpdaterError(error, acknowledgement: acknowledgement)
    }

    func showDownloadInitiated(cancellation: @escaping () -> Void) {
        owner?.handleDownloadInitiated(cancellation: cancellation)
    }

    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {
        owner?.handleExpectedContentLength(expectedContentLength)
    }

    func showDownloadDidReceiveData(ofLength length: UInt64) {
        owner?.handleReceivedData(length: length)
    }

    func showDownloadDidStartExtractingUpdate() {
        owner?.handleStartedExtracting()
    }

    func showExtractionReceivedProgress(_ progress: Double) {
        owner?.handleExtractionProgress(progress)
    }

    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        owner?.handleReadyToInstall(reply: reply)
    }

    func showInstallingUpdate(
        withApplicationTerminated applicationTerminated: Bool,
        retryTerminatingApplication: @escaping () -> Void
    ) {
        owner?.handleInstalling()
    }

    func showUpdateInstalledAndRelaunched(
        _ relaunched: Bool,
        acknowledgement: @escaping () -> Void
    ) {
        owner?.handleInstalledAndRelaunched(acknowledgement: acknowledgement)
    }

    func dismissUpdateInstallation() {
        owner?.handleDismissInstallation()
    }

    func showUpdateInFocus() {
        owner?.handleFocus()
    }

    func allowedChannels(for updater: SPUUpdater) -> Set<String> {
        switch owner?.updateChannel ?? .stable {
        case .stable:
            return Set()
        }
    }

    func updater(
        _ updater: SPUUpdater,
        didFinishUpdateCycleFor updateCheck: SPUUpdateCheck,
        error: (any Error)?
    ) {
        owner?.handleUpdateCycleFinished()
    }
}
