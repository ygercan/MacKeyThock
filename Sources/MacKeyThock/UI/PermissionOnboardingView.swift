import SwiftUI

/// Step-by-step onboarding view guiding the user to grant Input Monitoring permission
/// and optionally enable Launch at Login (off by default).
struct PermissionOnboardingView: View {
    @ObservedObject var coordinator: MacKeyThockCoordinator
    @ObservedObject var permissionService: InputMonitoringPermissionService
    @ObservedObject var launchAtLogin: LaunchAtLoginService
    let onClose: () -> Void

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin.isEnabled },
            set: { launchAtLogin.setEnabled($0) }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: permissionService.isGranted ? "checkmark.shield.fill" : "hand.raised.shield.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(permissionService.isGranted ? Color.green : MacSignatureStyle.accent)

                VStack(alignment: .leading, spacing: 3) {
                    Text(permissionService.isGranted ? "Ready to Type" : "Input Monitoring Required")
                        .font(.title3.weight(.semibold))
                    Text("macOS requires Input Monitoring permission to play mechanical switch sounds as you type. Keystrokes are never recorded or sent anywhere, and Secure Input fields stay silent.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 12) {
                stepRow(
                    number: "1",
                    title: "Open Input Monitoring Settings",
                    detail: "Jump directly to System Settings → Privacy & Security → Input Monitoring."
                )
                stepRow(
                    number: "2",
                    title: "Enable MacKeyThock",
                    detail: "Toggle the switch next to MacKeyThock to allow local keystroke timing detection."
                )
                stepRow(
                    number: "3",
                    title: "Relaunch if Prompted",
                    detail: "macOS sometimes requires relaunching after granting Input Monitoring for the first time."
                )
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: coordinator.needsRelaunchForPermission ? "exclamationmark.triangle.fill" : "info.circle")
                        .foregroundStyle(coordinator.needsRelaunchForPermission ? Color.orange : Color.secondary)
                    Text("Just updated MacKeyThock?")
                        .font(.caption.weight(.semibold))
                }
                Text("Because builds are ad-hoc signed, macOS may keep an outdated Input Monitoring entry after an update. Toggle MacKeyThock off and back on (or remove it with − and re-add it) in Input Monitoring settings, then relaunch.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .adaptiveCardSurface(
                tint: coordinator.needsRelaunchForPermission ? .orange : .secondary,
                fillOpacity: 0.10,
                strokeOpacity: 0.18
            )

            VStack(alignment: .leading, spacing: 4) {
                Toggle("Launch MacKeyThock at Login (optional)", isOn: launchAtLoginBinding)
                    .font(.subheadline)
                if let error = launchAtLogin.lastError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Off by default. You can change this anytime in Settings.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .adaptiveCardSurface(tint: .secondary, fillOpacity: 0.08, strokeOpacity: 0.14)

            Spacer()

            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 8, height: 8)
                    Text(statusText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if permissionService.isGranted && !coordinator.needsRelaunchForPermission {
                    Button("Done") {
                        onClose()
                    }
                    .adaptivePrimaryButtonStyle()
                } else if coordinator.needsRelaunchForPermission {
                    Button("Done") {
                        onClose()
                    }
                    .adaptiveSecondaryButtonStyle()
                    Button("Relaunch MacKeyThock") {
                        coordinator.relaunchApp()
                    }
                    .adaptivePrimaryButtonStyle()
                } else {
                    Button("Request Prompt") {
                        coordinator.requestPermission()
                    }
                    .adaptiveSecondaryButtonStyle()
                    Button("Open Input Monitoring") {
                        coordinator.openPermissionSettings()
                    }
                    .adaptivePrimaryButtonStyle()
                }
            }
        }
        .padding(22)
        .frame(width: 460, height: 540)
        .onAppear {
            permissionService.startPolling()
            launchAtLogin.refresh()
            coordinator.syncListenerState()
        }
        .onDisappear {
            permissionService.stopPolling()
        }
    }

    private var statusColor: Color {
        if permissionService.isGranted && !coordinator.needsRelaunchForPermission {
            return .green
        }
        return .orange
    }

    private var statusText: String {
        if !permissionService.isGranted {
            return "Waiting for Permission…"
        }
        if coordinator.needsRelaunchForPermission {
            return "Relaunch Needed to Start Listening"
        }
        return "Permission Granted"
    }

    private func stepRow(number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Circle().fill(MacSignatureStyle.accent.opacity(0.85)))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
