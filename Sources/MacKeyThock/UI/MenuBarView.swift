import AppKit
import MacKeyThockCore
import SwiftUI

/// Native Control Center-style menu bar popover for MacKeyThock (290pt wide).
struct MenuBarView: View {
    @ObservedObject var coordinator: MacKeyThockCoordinator
    @ObservedObject var permissionService: InputMonitoringPermissionService
    @ObservedObject var updateChecker: GitHubUpdateChecker

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerSection

            if !permissionService.isGranted {
                permissionWarningCard
            } else if coordinator.needsRelaunchForPermission {
                relaunchWarningCard
            }

            if let errorMessage = coordinator.audioErrorMessage {
                Text(errorMessage)
                    .font(.caption2)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            packSelectorSection
            tonePresetSection
            volumeSection

            if updateChecker.state != .idle {
                updateBanner
            }

            Divider()
            footerActions
        }
        .padding(14)
        .frame(width: 290)
        .onAppear {
            coordinator.syncListenerState()
        }
    }

    private var headerSection: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("MacKeyThock")
                    .font(.headline)
                Text("v\(updateChecker.currentVersionString)")
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack(spacing: 5) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 7, height: 7)
                Text(statusLabel)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color.secondary.opacity(0.12)))
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Status: \(statusLabel)")

            Toggle("Enable MacKeyThock", isOn: $coordinator.settings.isEnabled)
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
                .accessibilityLabel("Enable MacKeyThock")
        }
    }

    private var statusColor: Color {
        if !permissionService.isGranted || coordinator.needsRelaunchForPermission {
            return .orange
        }
        if coordinator.settings.isEnabled && coordinator.isListening {
            return .green
        }
        return .secondary
    }

    private var statusLabel: String {
        if !permissionService.isGranted {
            return "Permission Needed"
        }
        if coordinator.needsRelaunchForPermission {
            return "Relaunch Needed"
        }
        if coordinator.settings.isEnabled && coordinator.isListening {
            return "Active"
        }
        return "Paused"
    }

    private var permissionWarningCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "hand.raised.fill")
                    .foregroundStyle(.orange)
                Text("Input Monitoring Required")
                    .font(.subheadline.weight(.semibold))
            }
            Text("Grant Input Monitoring so MacKeyThock can detect keystrokes locally. Audio stays muted in Secure Input fields.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Button("Grant Input Monitoring") {
                coordinator.onRequestPermissionOnboarding?()
            }
            .adaptivePrimaryButtonStyle()
            .tint(.orange)
            .controlSize(.small)
        }
        .padding(10)
        .adaptiveCardSurface(tint: .orange, fillOpacity: 0.12, strokeOpacity: 0.22)
    }

    private var relaunchWarningCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .foregroundStyle(.orange)
                Text("Relaunch to Activate")
                    .font(.subheadline.weight(.semibold))
            }
            Text("Input Monitoring was granted. Relaunch MacKeyThock to start the keystroke listener.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Button("Relaunch MacKeyThock") {
                    coordinator.relaunchApp()
                }
                .adaptivePrimaryButtonStyle()
                .tint(.orange)
                .controlSize(.small)

                Button("Open Settings") {
                    coordinator.openPermissionSettings()
                }
                .adaptiveSecondaryButtonStyle()
                .controlSize(.small)
            }
        }
        .padding(10)
        .adaptiveCardSurface(tint: .orange, fillOpacity: 0.12, strokeOpacity: 0.22)
    }

    private var packSelectorSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Sound Pack")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)

                Spacer()

                Button {
                    coordinator.openCustomPacksFolder()
                } label: {
                    Image(systemName: "folder.badge.plus")
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Open custom sound packs folder")
                .accessibilityLabel("Open custom sound packs folder")

                Button {
                    coordinator.reloadPacks()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Reload sound packs")
                .accessibilityLabel("Reload sound packs")
            }

            if coordinator.availablePacks.count > 5 {
                ScrollView {
                    packRows
                }
                .frame(maxHeight: 196)
            } else {
                packRows
            }
        }
    }

    private var packRows: some View {
        VStack(spacing: 4) {
            ForEach(coordinator.availablePacks) { pack in
                packRow(for: pack)
            }
        }
    }

    private func packRow(for pack: SoundPackMetadata) -> some View {
        let isSelected = (coordinator.settings.selectedPackID == pack.id)

        return HStack(spacing: 8) {
            Button {
                coordinator.selectAndPreview(pack)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isSelected ? MacSignatureStyle.accent : Color.secondary)
                        .font(.subheadline)

                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 5) {
                            Text(pack.name)
                                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                                .foregroundStyle(.primary)
                                .lineLimit(1)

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
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                coordinator.previewPack(pack)
            } label: {
                Image(systemName: "play.circle")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Preview \(pack.name)")
            .accessibilityLabel("Preview \(pack.name)")
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .adaptiveCardSurface(
            tint: isSelected ? MacSignatureStyle.accent : .clear,
            fillOpacity: isSelected ? 0.12 : 0.0,
            strokeOpacity: isSelected ? 0.24 : 0.0
        )
    }

    private var tonePresetSection: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Tone Character")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

            Picker("Tone Character", selection: $coordinator.settings.tonePreset) {
                ForEach(TonePreset.allCases) { preset in
                    Text(preset.displayName).tag(preset)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }

    private var volumeSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: volumeIconName)
                    .foregroundStyle(.secondary)
                    .frame(width: 16)
                Text("Volume")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(Int(round(coordinator.settings.volume * 100)))%")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Slider(value: $coordinator.settings.volume, in: 0...1)
                .controlSize(.small)
                .accessibilityLabel("Volume")
        }
    }

    private var volumeIconName: String {
        if coordinator.settings.volume <= 0.01 {
            return "speaker.slash.fill"
        } else if coordinator.settings.volume < 0.45 {
            return "speaker.wave.1.fill"
        } else {
            return "speaker.wave.2.fill"
        }
    }

    @ViewBuilder
    private var updateBanner: some View {
        HStack(spacing: 8) {
            switch updateChecker.state {
            case .idle:
                EmptyView()
            case .checking:
                ProgressView()
                    .controlSize(.small)
                Text("Checking GitHub Releases…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case let .upToDate(current):
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text("Up to date (v\(current))")
                    .font(.caption)
                    .monospacedDigit()
            case let .updateAvailable(latest, url):
                Image(systemName: "arrow.down.circle.fill")
                    .foregroundStyle(MacSignatureStyle.accent)
                Text("v\(latest) available")
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                Spacer()
                Button("Download") {
                    NSWorkspace.shared.open(url)
                }
                .adaptiveSecondaryButtonStyle()
                .controlSize(.mini)
            case let .failed(message):
                Image(systemName: "wifi.exclamationmark")
                    .foregroundStyle(.orange)
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Releases") {
                    NSWorkspace.shared.open(GitHubUpdateChecker.releasesPageURL)
                }
                .adaptiveSecondaryButtonStyle()
                .controlSize(.mini)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .adaptiveCardSurface(tint: .secondary, fillOpacity: 0.10, strokeOpacity: 0.16)
    }

    private var footerActions: some View {
        VStack(spacing: 6) {
            HStack {
                Button("Settings…") {
                    coordinator.onRequestSettingsWindow?()
                }
                .buttonStyle(.plain)
                .font(.subheadline)
                .keyboardShortcut(",", modifiers: .command)

                Spacer()

                Button("Check for Updates…") {
                    updateChecker.checkForUpdates()
                }
                .buttonStyle(.plain)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .disabled(updateChecker.state == .checking)
            }

            HStack {
                if let lastKey = coordinator.lastKeyPressedName, coordinator.settings.isEnabled && coordinator.isListening {
                    Text("Last key: \(lastKey)")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                Spacer()
                Button("Quit MacKeyThock") {
                    coordinator.cleanup()
                    NSApp.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(.secondary)
                .keyboardShortcut("q", modifiers: .command)
            }
        }
    }
}
