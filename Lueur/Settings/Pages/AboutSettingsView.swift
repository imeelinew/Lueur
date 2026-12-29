import AppKit
import SwiftUI

struct AboutSettingsView: View {
    private static let infoShortVersionKey = "CFBundleShortVersionString"
    private static let infoBuildVersionKey = "CFBundleVersion"
    private static let fallbackShortVersion = "-"
    private static let fallbackBuildVersion = "0"

    private var versionString: String {
        let short = Bundle.main.object(forInfoDictionaryKey: Self.infoShortVersionKey) as? String
            ?? Self.fallbackShortVersion
        let build = Bundle.main.object(forInfoDictionaryKey: Self.infoBuildVersionKey) as? String
            ?? Self.fallbackBuildVersion
        return Copy.format(.formatVersionBuild, short, build)
    }

    var body: some View {
        PreferencesForm {
            Section {
                HStack(alignment: .center, spacing: 14) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 56, height: 56)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(Copy.text(.appName))
                            .font(.title2.weight(.semibold))
                        Text(Copy.format(.settingsVersionFormat, versionString))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Text(Copy.text(.settingsAboutTagline))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .padding(.top, 2)
                    }

                    Spacer(minLength: 0)
                }
                .padding(.vertical, 4)
            }

            Section(Copy.text(.settingsAboutSectionLinks)) {
                HStack {
                    Text(Copy.text(.settingsAboutSourceCode))
                    Spacer()
                    Link(destination: UpdateController.repositoryURL) {
                        HStack(spacing: 4) {
                            Text(Copy.text(.settingsAboutRepositoryDisplay))
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 11, weight: .medium))
                        }
                    }
                }
            }
        }
    }
}
