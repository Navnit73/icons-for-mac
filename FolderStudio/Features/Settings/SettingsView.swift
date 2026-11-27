import AppKit
import SwiftUI

public struct SettingsView: View {
    @Environment(\.colorScheme) private var scheme
    @Bindable var appState: AppState

    @State private var licenseKeyInput: String = ""
    @State private var licenseFeedback: String? = nil
    @State private var cacheBytes: Int64 = 0

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Settings")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                    Text("Configure appearance, emoji providers, backup behavior, licensing, updates, and open-source notices.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                }

                // 1. Appearance & Rendering
                StudioCard(padding: 18, elevated: true) {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Appearance & Rendering")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(StudioTheme.inkPrimary(scheme))

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Theme")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Pure Apple White with Deep Indigo, Rich Black, and Warm Amber accents (or Obsidian Dark).")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                            }
                            Spacer()
                            Picker("", selection: $appState.appearance) {
                                ForEach(AppAppearancePreference.allCases) { mode in
                                    Text(mode.rawValue).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 280)
                        }

                        Divider()

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Default Emoji Artwork Provider")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Prefer Apple's native macOS system emoji font or open-source Twemoji SVG artwork.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                            }
                            Spacer()
                            Picker("", selection: $appState.preferredEmojiProvider) {
                                ForEach(EmojiProviderID.allCases) { p in
                                    Text(p.displayName).tag(p)
                                }
                            }
                            .pickerStyle(.menu)
                            .frame(width: 220)
                        }
                    }
                }

                // 2. Safety, Storage & Cache
                StudioCard(padding: 18, elevated: true) {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Safety, Storage & Cache")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(StudioTheme.inkPrimary(scheme))

                        Toggle(isOn: $appState.autoBackupEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Automatic Backup Before Modifying Any Folder")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Captures the existing custom or default macOS folder icon before applying a new icon.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                            }
                        }
                        .toggleStyle(.switch)
                        .tint(StudioTheme.deepIndigo)

                        Divider()

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Generated Preview Cache")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Disk cache size: \(ByteCountFormatter.string(fromByteCount: cacheBytes, countStyle: .file))")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                            }
                            Spacer()
                            Button("Clear Preview Cache") {
                                appState.imageService.clearPreviewCaches()
                                appState.svgService.clearCache()
                                appState.emojiService.clearCache()
                                refreshCacheSize()
                                appState.showBanner(.info, title: "Cleared generated preview cache")
                            }
                            .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                        }

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Local Application Support Folder")
                                    .font(.system(size: 13, weight: .medium))
                                Text(appState.database.baseDirectory.path)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(StudioTheme.inkTertiary(scheme))
                            }
                            Spacer()
                            Button("Reveal in Finder") {
                                NSWorkspace.shared.activateFileViewerSelecting([appState.database.baseDirectory])
                            }
                            .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                        }
                    }
                }

                // 3. Licensing (Freemium — 100% Offline Capable)
                StudioCard(padding: 18, elevated: true) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 8) {
                                    Text("Folder Studio License")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(StudioTheme.inkPrimary(scheme))
                                    if appState.licenseManager.isPro {
                                        AmberProBadge(text: "PRO ACTIVE")
                                    } else {
                                        Text("FREE TIER")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundStyle(StudioTheme.deepIndigo)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(StudioTheme.indigoWash(scheme)))
                                    }
                                }
                                Text("Core features work completely offline with no account required.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                            }
                            Spacer()
                            if appState.licenseManager.isPro {
                                Button("Switch to Free Tier") {
                                    appState.licenseManager.revertToFreeTier()
                                    licenseFeedback = "Switched back to Free tier."
                                }
                                .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                            } else {
                                Button("Unlock Pro Preview (Offline)") {
                                    appState.licenseManager.enableLocalProPreview()
                                    licenseFeedback = "Pro features unlocked locally for evaluation."
                                }
                                .buttonStyle(PrimaryIndigoButtonStyle(compact: true))
                            }
                        }

                        HStack(spacing: 8) {
                            TextField("Enter license key (FSPRO-XXXX-XXXX-XXXX)", text: $licenseKeyInput)
                                .textFieldStyle(.roundedBorder)
                            Button("Activate Key") {
                                if appState.licenseManager.activateOfflineLicenseKey(licenseKeyInput) {
                                    licenseFeedback = "Pro license activated successfully."
                                    licenseKeyInput = ""
                                } else {
                                    licenseFeedback = "Invalid format. Expected FSPRO-XXXX-XXXX-XXXX."
                                }
                            }
                            .buttonStyle(BlackPillButtonStyle(compact: true))
                        }

                        if let feedback = licenseFeedback {
                            Text(feedback)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(appState.licenseManager.isPro ? StudioTheme.liveGreen : StudioTheme.amberDeep)
                        }
                    }
                }

                // 4. Software Updates (Sparkle) & Open Source Licenses
                StudioCard(padding: 18, elevated: true) {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Updates & About")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(StudioTheme.inkPrimary(scheme))

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Automatic Updates (Sparkle)")
                                    .font(.system(size: 13, weight: .medium))
                                Text(appState.updaterService.statusMessage)
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                                Text("Appcast feed: \(appState.updaterService.feedURLString)")
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(StudioTheme.inkTertiary(scheme))
                            }
                            Spacer()
                            Toggle("Auto Check", isOn: Binding(
                                get: { appState.updaterService.automaticallyChecksForUpdates },
                                set: { appState.updaterService.automaticallyChecksForUpdates = $0 }
                            ))
                                .toggleStyle(.checkbox)
                            Button("Check for Updates…") {
                                appState.updaterService.checkForUpdates()
                            }
                            .buttonStyle(SubtleOutlineButtonStyle(compact: true))
                        }

                        Divider()

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Open Source Licenses & Attributions")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Bundled Lucide (ISC), Tabler (MIT), Phosphor (MIT), Twemoji (CC BY 4.0 / MIT), and Sparkle (MIT).")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(StudioTheme.inkSecondary(scheme))
                            }
                            Spacer()
                            Button("View Open Source Licenses") {
                                appState.isOpenSourceLicensesPresented = true
                            }
                            .buttonStyle(PrimaryIndigoButtonStyle(compact: true))
                        }
                    }
                }
            }
            .padding(24)
        }
        .background(StudioTheme.canvas(scheme))
        .onAppear { refreshCacheSize() }
    }

    private func refreshCacheSize() {
        cacheBytes = appState.database.cacheDirectorySizeBytes()
    }
}

public struct OpenSourceLicensesSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    let svgService: SVGRenderingService

    @State private var selectedTab: String = "THIRD_PARTY_NOTICES.md"

    private let licenseFiles: [(label: String, file: String)] = [
        ("Summary Notices", "THIRD_PARTY_NOTICES.md"),
        ("Lucide (ISC)", "LUCIDE-LICENSE.txt"),
        ("Tabler (MIT)", "TABLER-LICENSE.txt"),
        ("Phosphor (MIT)", "PHOSPHOR-LICENSE.txt"),
        ("Twemoji Graphics (CC BY 4.0)", "TWEMOJI-LICENSE-GRAPHICS.txt"),
        ("Twemoji Code (MIT)", "TWEMOJI-LICENSE.txt")
    ]

    public init(svgService: SVGRenderingService) {
        self.svgService = svgService
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("About Folder Studio — Open Source Licenses")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                    Text("Version 1.0.0 · Native Swift 6 / SwiftUI / AppKit · 100% Offline Asset Bundles")
                        .font(.system(size: 12))
                        .foregroundStyle(StudioTheme.inkSecondary(scheme))
                }
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(PrimaryIndigoButtonStyle(compact: true))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(licenseFiles, id: \.file) { item in
                        Button {
                            selectedTab = item.file
                        } label: {
                            Text(item.label)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(selectedTab == item.file ? .white : StudioTheme.inkPrimary(scheme))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(selectedTab == item.file ? StudioTheme.deepIndigo : StudioTheme.card(scheme)))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            ScrollView {
                Text(svgService.loadLicenseText(filename: selectedTab) ?? "License file bundled in Resources/Licenses/\(selectedTab).")
                    .font(.system(size: 11.5, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
            }
            .background(RoundedRectangle(cornerRadius: 12).fill(StudioTheme.card(scheme)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(StudioTheme.hairline(scheme), lineWidth: 1))
        }
        .padding(22)
        .frame(width: 680, height: 520)
    }
}

public struct ProUpgradeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Bindable var appState: AppState
    @State private var keyInput: String = ""
    @State private var errorMsg: String? = nil

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                AmberProBadge(text: "FOLDER STUDIO PRO")
                Spacer()
                Button("Close") { dismiss() }
                    .buttonStyle(SubtleOutlineButtonStyle(compact: true))
            }

            Text("Unlock the Full Folder Studio Suite")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(StudioTheme.inkPrimary(scheme))

            if let feature = appState.proPromptFeature {
                Text("You selected a Pro feature: \(feature.rawValue).")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(StudioTheme.deepIndigo)
            }

            VStack(alignment: .leading, spacing: 8) {
                ForEach(ProFeature.allCases) { f in
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(StudioTheme.deepIndigo)
                        Text(f.rawValue)
                            .font(.system(size: 13))
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(StudioTheme.card(scheme)))

            HStack(spacing: 8) {
                TextField("Offline License Key (FSPRO-XXXX-XXXX-XXXX)", text: $keyInput)
                    .textFieldStyle(.roundedBorder)
                Button("Activate") {
                    if appState.licenseManager.activateOfflineLicenseKey(keyInput) {
                        appState.showBanner(.success, title: "Folder Studio Pro Activated")
                        dismiss()
                    } else {
                        errorMsg = "Please enter a key formatted as FSPRO-XXXX-XXXX-XXXX."
                    }
                }
                .buttonStyle(BlackPillButtonStyle(compact: true))
            }

            if let errorMsg {
                Text(errorMsg)
                    .font(.system(size: 11.5))
                    .foregroundStyle(StudioTheme.dangerRed)
            }

            HStack {
                Text("No account or internet required.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(StudioTheme.inkTertiary(scheme))
                Spacer()
                Button("Enable Local Pro Preview") {
                    appState.licenseManager.enableLocalProPreview()
                    appState.showBanner(.success, title: "Pro Preview Unlocked Locally")
                    dismiss()
                }
                .buttonStyle(PrimaryIndigoButtonStyle())
            }
        }
        .padding(24)
        .frame(width: 500)
    }
}
