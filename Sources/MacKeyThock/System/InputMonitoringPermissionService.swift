import Combine
import Foundation

/// Monitors macOS Input Monitoring (`ListenEvent`) TCC permission with live polling.
@MainActor
final class InputMonitoringPermissionService: ObservableObject {
    @Published private(set) var isGranted: Bool = false

    private var pollTimer: Timer?
    private var pollCount = 0

    init() {
        refresh()
    }

    @discardableResult
    func refresh() -> Bool {
        let granted = KeyEventListener.hasInputMonitoringPermission()
        if isGranted != granted {
            isGranted = granted
        }
        return granted
    }

    @discardableResult
    func requestPermissionPrompt() -> Bool {
        let granted = KeyEventListener.requestInputMonitoringPermission()
        let resolved = granted || KeyEventListener.hasInputMonitoringPermission()
        if isGranted != resolved {
            isGranted = resolved
        }
        return resolved
    }

    func openSystemSettings() {
        KeyEventListener.openInputMonitoringSettings()
    }

    func startPolling() {
        pollCount += 1
        refresh()
        guard pollTimer == nil else { return }
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refresh()
            }
        }
    }

    func stopPolling() {
        pollCount = max(0, pollCount - 1)
        if pollCount == 0 {
            pollTimer?.invalidate()
            pollTimer = nil
        }
    }
}
