import AppKit
import Darwin
import Foundation

/// Observes system sleep/wake and termination signals so the event tap and audio engine shut down cleanly.
final class SystemLifecycleObserver {
    private var workspaceObservers: [NSObjectProtocol] = []
    private var signalSources: [DispatchSourceSignal] = []

    var onSystemSleep: (() -> Void)?
    var onSystemWake: (() -> Void)?
    var onTerminateSignal: (() -> Void)?

    deinit {
        stop()
    }

    func start() {
        stop()

        let wsCenter = NSWorkspace.shared.notificationCenter
        let willSleep = wsCenter.addObserver(
            forName: NSWorkspace.willSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.onSystemSleep?()
        }
        let didWake = wsCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.onSystemWake?()
        }
        workspaceObservers = [willSleep, didWake]

        installSignalSource(SIGINT)
        installSignalSource(SIGTERM)
    }

    func stop() {
        let wsCenter = NSWorkspace.shared.notificationCenter
        for observer in workspaceObservers {
            wsCenter.removeObserver(observer)
        }
        workspaceObservers.removeAll()

        for source in signalSources {
            source.cancel()
        }
        signalSources.removeAll()
    }

    private func installSignalSource(_ sig: Int32) {
        signal(sig, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
        source.setEventHandler { [weak self] in
            self?.onTerminateSignal?()
        }
        source.resume()
        signalSources.append(source)
    }
}
