import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let coordinator = MacKeyThockCoordinator()
    let windowController = AppWindowController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        coordinator.onRequestSettingsWindow = { [weak self] in
            guard let self else { return }
            self.windowController.showSettings(coordinator: self.coordinator)
        }
        coordinator.onRequestPermissionOnboarding = { [weak self] in
            guard let self else { return }
            self.windowController.showOnboarding(coordinator: self.coordinator)
        }

        if !coordinator.permissionService.refresh() {
            windowController.showOnboarding(coordinator: coordinator)
        }
        coordinator.runAutomaticUpdateCheckIfNeeded()
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator.cleanup()
    }
}

private struct MenuBarIconLabel: View {
    @ObservedObject var coordinator: MacKeyThockCoordinator

    var body: some View {
        Image(systemName: (coordinator.settings.isEnabled && coordinator.isListening) ? "keyboard.fill" : "keyboard")
            .accessibilityLabel("MacKeyThock")
    }
}

@main
struct MacKeyThockApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarView(
                coordinator: appDelegate.coordinator,
                permissionService: appDelegate.coordinator.permissionService,
                updateChecker: appDelegate.coordinator.updateChecker
            )
        } label: {
            MenuBarIconLabel(coordinator: appDelegate.coordinator)
        }
        .menuBarExtraStyle(.window)
    }
}
