import AppKit
import MacKeyThockCore
import SwiftUI

enum SettingsCategory: String, CaseIterable, Identifiable, Hashable {
    case general
    case soundAndPacks
    case permissions
    case updatesAndPrivacy

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general:
            return "General"
        case .soundAndPacks:
            return "Sound & Packs"
        case .permissions:
            return "Permissions"
        case .updatesAndPrivacy:
            return "Updates & Privacy"
        }
    }

    var systemImage: String {
        switch self {
        case .general:
            return "gearshape"
        case .soundAndPacks:
            return "speaker.wave.2"
        case .permissions:
            return "hand.raised"
        case .updatesAndPrivacy:
            return "checkmark.shield"
        }
    }
}

/// Manifesto v1.1 sidebar Settings window using `NavigationSplitView` (Liquid Glass sidebar on macOS 26+)
/// paired with a plain `.formStyle(.grouped)` detail pane (no glass-on-glass).
struct SettingsView: View {
    @ObservedObject var coordinator: MacKeyThockCoordinator
    @ObservedObject var permissionService: InputMonitoringPermissionService
    @ObservedObject var updateChecker: GitHubUpdateChecker
    @ObservedObject var launchAtLogin: LaunchAtLoginService

    @State private var selectedCategory: SettingsCategory? = .general

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin.isEnabled },
            set: { launchAtLogin.setEnabled($0) }
        )
    }

    var body: some View {
        NavigationSplitView {
            List(SettingsCategory.allCases, selection: $selectedCategory) { category in
                Label(category.title, systemImage: category.systemImage)
                    .tag(category)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 185, ideal: 195, max: 215)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            detailPane(for: selectedCategory ?? .general)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 620, idealWidth: 660, minHeight: 440, idealHeight: 480)
        .onAppear {
            permissionService.startPolling()
            launchAtLogin.refresh()
            coordinator.syncListenerState()
        }
        .onDisappear {
            permissionService.stopPolling()
        }
    }

    @ViewBuilder
    private func detailPane(for category: SettingsCategory) -> some View {
        switch category {
        case .general:
            generalForm
        case .soundAndPacks:
            soundAndPacksForm
        case .permissions:
            permissionsForm
        case .updatesAndPrivacy:
            updatesAndPrivacyForm
        }
    }

    private var generalForm: some View {
        Form {
            Section("Playback") {
                Toggle("Enable MacKeyThock", isOn: $coordinator.settings.isEnabled)

                LabeledContent("Engine Status") {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(engineStatusColor)
                            .frame(width: 8, height: 8)
                        Text(engineStatusText)
                            .foregroundStyle(.secondary)
                    }
                }

                LabeledContent("Last Key Detected") {
                    Text(coordinator.lastKeyPressedName ?? "—")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }

            Section("Startup") {
                Toggle("Launch at Login", isOn: launchAtLoginBinding)

                if let error = launchAtLogin.lastError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.orange)
                } else {
                    Text("Off by default. Uses macOS SMAppService when running from /Applications.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("General")
    }

    private var soundAndPacksForm: some View {
        Form {
            Section("Sound Packs") {
                ForEach(coordinator.availablePacks) { pack in
                    let isSelected = (coordinator.settings.selectedPackID == pack.id)
                    HStack(spacing: 10) {
                        Button {
                            coordinator.selectAndPreview(pack)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(isSelected ? MacSignatureStyle.accent : Color.secondary)

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(pack.name)
                                            .font(.subheadline.weight(isSelected ? .semibold : .regular))
                                            .foregroundStyle(.primary)

                                        if pack.isCustom {
                                            Text("Custom")
                                                .font(.caption2.weight(.medium))
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(Capsule().fill(MacSignatureStyle.accent.opacity(0.16)))
                                                .foregroundStyle(MacSignatureStyle.accent)
                                        }
                                    }
                                    Text(pack.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Button("Preview") {
                            coordinator.previewPack(pack)
                        }
                        .controlSize(.small)
                    }
                }

                HStack {
                    Button("Open Custom Packs Folder") {
                        coordinator.openCustomPacksFolder()
                    }
                    Button("Reload Packs") {
                        coordinator.reloadPacks()
                    }
                    Spacer()
                }
                .controlSize(.small)

                if let errorMessage = coordinator.audioErrorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            Section("Audio Tuning") {
                LabeledContent("Volume") {
                    HStack(spacing: 10) {
                        Slider(value: $coordinator.settings.volume, in: 0...1)
                            .frame(width: 190)
                        Text("\(Int(round(coordinator.settings.volume * 100)))%")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 36, alignment: .trailing)
                    }
                }

                Picker("Tone Character (EQ)", selection: $coordinator.settings.tonePreset) {
                    ForEach(TonePreset.allCases) { preset in
                        Text(preset.displayName).tag(preset)
                    }
                }
                .pickerStyle(.segmented)

                Toggle("Key Release Sound (Up-stroke)", isOn: $coordinator.settings.upstrokeEnabled)
                Toggle("Spatial Stereo Panning", isOn: $coordinator.settings.spatialAudioEnabled)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Sound & Packs")
    }

    private var permissionsForm: some View {
        Form {
            Section("Input Monitoring") {
                LabeledContent("Permission Status") {
                    HStack(spacing: 8) {
                        Text(permissionService.isGranted ? "Granted" : "Not Granted")
                            .foregroundStyle(permissionService.isGranted ? Color.green : Color.orange)

                        if !permissionService.isGranted {
                            Button("Request Permission") {
                                coordinator.requestPermission()
                            }
                            .controlSize(.small)
                        }
                    }
                }

                LabeledContent("Keystroke Listener") {
                    Text(listenerStatusLabel)
                        .foregroundStyle(listenerStatusColor)
                }

                Text("MacKeyThock uses a listen-only event tap to trigger sounds locally. It never logs or transmits keystrokes, and stays silent in Secure Input (password) fields.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    Button("Open Input Monitoring Settings") {
                        coordinator.openPermissionSettings()
                    }

                    if coordinator.needsRelaunchForPermission {
                        Button("Relaunch MacKeyThock") {
                            coordinator.relaunchApp()
                        }
                        .adaptivePrimaryButtonStyle()
                    }

                    Button("Open Setup Guide…") {
                        coordinator.onRequestPermissionOnboarding?()
                    }
                }
                .controlSize(.small)
            }

            Section("Just Updated?") {
                Text("Because builds are ad-hoc signed, macOS may keep an outdated Input Monitoring entry after an update. Toggle MacKeyThock off and back on (or remove it with − and re-add it) in System Settings → Privacy & Security → Input Monitoring, then relaunch.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Permissions")
    }

    private var updatesAndPrivacyForm: some View {
        Form {
            Section("Updates") {
                LabeledContent("Version") {
                    Text("v\(updateChecker.currentVersionString)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }

                Toggle(
                    "Check for updates automatically (weekly)",
                    isOn: $coordinator.settings.automaticUpdateChecksEnabled
                )

                HStack(spacing: 10) {
                    Button("Check for Updates…") {
                        updateChecker.checkForUpdates()
                    }
                    .disabled(updateChecker.state == .checking)

                    Button("Open Releases Page") {
                        NSWorkspace.shared.open(GitHubUpdateChecker.releasesPageURL)
                    }
                    .controlSize(.small)
                }

                updateStatusText
            }

            Section("Privacy") {
                Text("Zero telemetry, zero analytics, zero crash reporting, and zero background network activity by default. The only optional request is a weekly HEAD redirect check to GitHub Releases.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Credits & Links") {
                Text("Built-in mechanical keyboard sound packs are derived from Mechvibes and licensed under Creative Commons Attribution 4.0 (CC BY 4.0).")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 14) {
                    Link("GitHub Repository", destination: GitHubUpdateChecker.repositoryURL)
                    Link("Mechvibes", destination: URL(string: "https://mechvibes.com")!)
                    Link("CC BY 4.0", destination: URL(string: "https://creativecommons.org/licenses/by/4.0/")!)
                }
                .font(.caption)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Updates & Privacy")
    }

    @ViewBuilder
    private var updateStatusText: some View {
        switch updateChecker.state {
        case .idle:
            Text("Manual checks use a rate-limit-free HEAD redirect to GitHub Releases.")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .checking:
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Checking GitHub Releases…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case let .upToDate(current):
            Text("You are up to date (v\(current)).")
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.green)
        case let .updateAvailable(latest, url):
            HStack(spacing: 8) {
                Text("Version v\(latest) is available.")
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(MacSignatureStyle.accent)
                Button("Download") {
                    NSWorkspace.shared.open(url)
                }
                .controlSize(.small)
            }
        case let .failed(message):
            Text(message)
                .font(.caption)
                .foregroundStyle(.orange)
        }
    }

    private var engineStatusColor: Color {
        if !permissionService.isGranted || coordinator.needsRelaunchForPermission {
            return .orange
        }
        if coordinator.settings.isEnabled && coordinator.isListening {
            return .green
        }
        return .secondary
    }

    private var engineStatusText: String {
        if !permissionService.isGranted {
            return "Waiting for Input Monitoring"
        }
        if coordinator.needsRelaunchForPermission {
            return "Relaunch required"
        }
        if coordinator.settings.isEnabled && coordinator.isListening {
            return "Active"
        }
        return "Paused"
    }

    private var listenerStatusLabel: String {
        if coordinator.isListening {
            return "Listening"
        }
        if !coordinator.settings.isEnabled {
            return "Paused"
        }
        return permissionService.isGranted ? "Relaunch Required" : "Stopped"
    }

    private var listenerStatusColor: Color {
        if coordinator.isListening { return .green }
        if !coordinator.settings.isEnabled { return .secondary }
        return .orange
    }
}
