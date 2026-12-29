import AppKit
import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var state: LueurState
    @Bindable var updateController: UpdateController
    @State private var showUpdateOptionsSheet = false
    @State private var statusNow = Date()

    var body: some View {
        PreferencesForm {
            Section {
                VStack(spacing: 0) {
                    // Row 1: App icon with gradient status badge + status + capsule action button
                    HStack(spacing: 10) {
                        ZStack(alignment: .bottomTrailing) {
                            Image(nsImage: NSApp.applicationIconImage)
                                .resizable()
                                .interpolation(.high)
                                .frame(width: 40, height: 40)

                            updateStatusBadge
                                .frame(width: 17.5, height: 17.5)
                                .shadow(color: .black.opacity(0.26), radius: 2, y: 1)
                                .offset(x: -1.5, y: -3.0)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(updateStatusTitle)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(.primary)
                            updateStatusSubtitle
                        }

                        Spacer(minLength: 10)

                        updateActionControls
                    }
                    .padding(.top, -2)
                    .padding(.bottom, 8)

                    Divider()

                    // Row 2: Automatic updates summary + info button opening modal options sheet
                    HStack(spacing: 8) {
                        Text(Copy.text(.settingsUpdatesAutoUpdates))
                            .font(.system(size: 13))
                            .foregroundStyle(.primary)

                        Spacer(minLength: 10)

                        Text(automaticUpdatesSummary)
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)

                        Button {
                            showUpdateOptionsSheet = true
                        } label: {
                            Image(systemName: "info.circle")
                                .font(.system(size: 15, weight: .regular))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(Copy.text(.settingsUpdatesOptionsAccessibility)))
                    }
                    .padding(.top, 8)
                    .padding(.bottom, -2)
                }
            }

            Section(Copy.text(.settingsSectionLanguage)) {
                PreferencesRow(label: Copy.text(.settingsDefaultTargetLanguage)) {
                    Picker(Copy.text(.settingsDefaultTargetLanguage), selection: $state.defaultTargetLanguage) {
                        ForEach(LueurLanguage.allCases) { language in
                            Text(language.displayName).tag(language)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .fixedSize()
                }
            }
        }
        .onAppear {
            statusNow = Date()
        }
        .onChange(of: updateController.lastUpdateCheckDate) {
            statusNow = Date()
        }
        .sheet(isPresented: $showUpdateOptionsSheet) {
            UpdateOptionsSheet(updateController: updateController)
        }
    }

    private var automaticUpdatesSummary: String {
        if !updateController.automaticallyChecksForUpdates {
            return Copy.text(.settingsUpdatesAutoSummaryOff)
        }
        if updateController.automaticallyDownloadsUpdates {
            return Copy.text(.settingsUpdatesAutoSummaryDownload)
        }
        return Copy.text(.settingsUpdatesAutoSummaryCheckOnly)
    }

    @ViewBuilder
    private var updateStatusBadge: some View {
        switch updateController.status {
        case .upToDate:
            statusBadgeCircle(
                colors: [
                    Color(red: 0.56, green: 0.89, blue: 0.30),
                    Color(red: 0.09, green: 0.65, blue: 0.05),
                ],
                symbol: "checkmark.circle",
                symbolSize: 13.5,
                weight: .semibold
            )
        case .checking, .installing:
            statusBadgeCircle(
                colors: [
                    Color(red: 0.35, green: 0.68, blue: 1.0),
                    Color(red: 0.08, green: 0.44, blue: 0.96),
                ],
                symbol: "arrow.trianglehead.2.clockwise",
                symbolSize: 10.5,
                weight: .bold
            )
        case .updateAvailable, .downloading, .extracting:
            statusBadgeCircle(
                colors: [
                    Color(red: 0.35, green: 0.68, blue: 1.0),
                    Color(red: 0.08, green: 0.44, blue: 0.96),
                ],
                symbol: "arrow.down.circle",
                symbolSize: 13.5,
                weight: .semibold
            )
        case .readyToInstall:
            statusBadgeCircle(
                colors: [
                    Color(red: 0.56, green: 0.89, blue: 0.30),
                    Color(red: 0.09, green: 0.65, blue: 0.05),
                ],
                symbol: "arrow.clockwise.circle",
                symbolSize: 13.5,
                weight: .semibold
            )
        case .error:
            statusBadgeCircle(
                colors: [
                    Color(red: 1.0, green: 0.56, blue: 0.24),
                    Color(red: 0.90, green: 0.24, blue: 0.18),
                ],
                symbol: "exclamationmark.circle",
                symbolSize: 13.5,
                weight: .semibold
            )
        }
    }

    private func statusBadgeCircle(
        colors: [Color],
        symbol: String,
        symbolSize: CGFloat,
        weight: Font.Weight
    ) -> some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
            Image(systemName: symbol)
                .font(.system(size: symbolSize, weight: weight))
                .foregroundStyle(.white)
        }
    }

    private var updateStatusTitle: String {
        switch updateController.status {
        case .upToDate:
            return Copy.text(.settingsUpdatesStatusUpToDate)
        case .checking:
            return Copy.text(.settingsUpdatesStatusChecking)
        case .updateAvailable(let version, _):
            return Copy.format(.settingsUpdatesStatusAvailableFormat, version)
        case .downloading(let version, _, _):
            return Copy.format(.settingsUpdatesStatusDownloadingFormat, version)
        case .extracting:
            return Copy.text(.settingsUpdatesStatusExtracting)
        case .readyToInstall(let version):
            return Copy.format(.settingsUpdatesStatusReadyFormat, version)
        case .installing:
            return Copy.text(.settingsUpdatesStatusInstalling)
        case .error:
            return Copy.text(.settingsUpdatesStatusError)
        }
    }

    @ViewBuilder
    private var updateStatusSubtitle: some View {
        switch updateController.status {
        case .upToDate:
            Text(lastCheckedSubtitle)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        case .checking:
            Text(Copy.text(.settingsUpdatesSubtitleChecking))
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        case .updateAvailable(_, let infoURL):
            HStack(spacing: 6) {
                Text(Copy.format(.settingsUpdatesSubtitleCurrentVersionFormat, updateController.currentVersionString))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)

                Text(Copy.text(.formatDotSeparator))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.tertiary)

                Link(destination: infoURL ?? UpdateController.releasesURL) {
                    HStack(spacing: 2) {
                        Text(Copy.text(.settingsUpdatesSubtitleReleaseNotes))
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 9.5, weight: .medium))
                    }
                    .font(.system(size: 11.5))
                }
            }
        case .downloading(_, let received, let expected):
            VStack(alignment: .leading, spacing: 3) {
                if expected > 0 {
                    ProgressView(value: Double(min(received, expected)), total: Double(expected))
                        .progressViewStyle(.linear)
                        .controlSize(.small)
                        .frame(maxWidth: 200)
                    Text(Copy.format(.formatByteProgress, Self.formatBytes(received), Self.formatBytes(expected)))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                } else {
                    ProgressView()
                        .progressViewStyle(.linear)
                        .controlSize(.small)
                        .frame(maxWidth: 200)
                }
            }
        case .extracting(_, let progress):
            ProgressView(value: progress, total: 1)
                .progressViewStyle(.linear)
                .controlSize(.small)
                .frame(maxWidth: 200)
        case .readyToInstall:
            Text(Copy.text(.settingsUpdatesSubtitleReady))
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        case .installing:
            Text(Copy.text(.settingsUpdatesSubtitleInstalling))
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        case .error(let message):
            Text(message)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
    }

    @ViewBuilder
    private var updateActionControls: some View {
        switch updateController.status {
        case .upToDate:
            Button(Copy.text(.settingsUpdatesActionCheckNow)) {
                updateController.checkForUpdates()
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.regular)
            .disabled(!updateController.canCheckForUpdates)
        case .checking, .downloading:
            Button(Copy.text(.settingsUpdatesActionCancel)) {
                updateController.cancelUpdateOperation()
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.regular)
        case .updateAvailable:
            Button(Copy.text(.settingsUpdatesActionUpdateNow)) {
                updateController.installAvailableUpdate()
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.regular)
        case .extracting, .installing:
            EmptyView()
        case .readyToInstall:
            HStack(spacing: 6) {
                Button(Copy.text(.settingsUpdatesActionLater)) {
                    updateController.dismissAvailableUpdate()
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.regular)

                Button(Copy.text(.settingsUpdatesActionRelaunchNow)) {
                    updateController.installAvailableUpdate()
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.regular)
            }
        case .error:
            Button(Copy.text(.settingsUpdatesActionTryAgain)) {
                updateController.checkForUpdates()
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.regular)
            .disabled(!updateController.canCheckForUpdates)
        }
    }

    private static func formatBytes(_ bytes: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(min(bytes, UInt64(Int64.max))), countStyle: .file)
    }

    private var lastCheckedSubtitle: String {
        guard let date = updateController.lastUpdateCheckDate else {
            return Copy.text(.settingsUpdatesSubtitleNeverChecked)
        }
        let elapsed = max(0, statusNow.timeIntervalSince(date))
        if elapsed < 60 {
            return Copy.text(.settingsUpdatesSubtitleJustNow)
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        let relative = formatter.localizedString(for: date, relativeTo: statusNow)
        return Copy.format(.settingsUpdatesSubtitleLastCheckedFormat, relative)
    }
}

private struct UpdateOptionsSheet: View {
    @Bindable var updateController: UpdateController
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let canAutoDownload = updateController.automaticallyChecksForUpdates && updateController.allowsAutomaticUpdates

        VStack(spacing: 0) {
            VStack(spacing: 0) {
                HStack(alignment: .center, spacing: 14) {
                    SettingsRowTitle(title: Copy.text(.settingsUpdatesAutoCheck))
                    Spacer(minLength: 12)
                    Toggle(
                        Copy.text(.settingsUpdatesAutoCheck),
                        isOn: $updateController.automaticallyChecksForUpdates
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)

                Rectangle()
                    .fill(Color.primary.opacity(0.08))
                    .frame(height: 0.5)
                    .padding(.horizontal, 14)

                HStack(alignment: .center, spacing: 14) {
                    SettingsRowTitle(
                        title: Copy.text(.settingsUpdatesAutoDownload),
                        description: Copy.text(.settingsUpdatesAutoDownloadDescription)
                    )
                    Spacer(minLength: 12)
                    Toggle(
                        Copy.text(.settingsUpdatesAutoDownload),
                        isOn: $updateController.automaticallyDownloadsUpdates
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(!canAutoDownload)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .opacity(canAutoDownload ? 1 : 0.5)
            }
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(colorScheme == .dark ? Color.white.opacity(0.055) : Color.black.opacity(0.032))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.055),
                        lineWidth: 0.5
                    )
            )
            .padding(18)

            Divider()

            HStack {
                Spacer()
                Button(Copy.text(.settingsUpdatesOptionsDone)) {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .frame(width: 436)
    }
}
