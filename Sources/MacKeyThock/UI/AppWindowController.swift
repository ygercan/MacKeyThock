import AppKit
import SwiftUI

/// Manages singleton Settings (Manifesto v1.1 sidebar layout) and Permission Onboarding windows.
@MainActor
final class AppWindowController {
    private var settingsWindow: NSWindow?
    private var onboardingWindow: NSWindow?

    func showSettings(coordinator: MacKeyThockCoordinator) {
        if let window = settingsWindow {
            NSApp.activate()
            window.makeKeyAndOrderFront(nil)
            return
        }

        let rootView = SettingsView(
            coordinator: coordinator,
            permissionService: coordinator.permissionService,
            updateChecker: coordinator.updateChecker,
            launchAtLogin: coordinator.launchAtLogin
        )
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 660, height: 480),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "MacKeyThock Settings"
        window.minSize = NSSize(width: 620, height: 440)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: rootView)
        window.center()

        settingsWindow = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func showOnboarding(coordinator: MacKeyThockCoordinator) {
        if let window = onboardingWindow {
            NSApp.activate()
            window.makeKeyAndOrderFront(nil)
            return
        }

        let rootView = PermissionOnboardingView(
            coordinator: coordinator,
            permissionService: coordinator.permissionService,
            launchAtLogin: coordinator.launchAtLogin
        ) { [weak self] in
            self?.onboardingWindow?.close()
        }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 540),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Input Monitoring Permission"
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: rootView)
        window.center()

        onboardingWindow = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }
}
