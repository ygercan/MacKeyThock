import AppKit
import Combine
import Foundation
import MacKeyThockCore

/// Central `@MainActor` coordinator connecting settings, sound engine, Input Monitoring listener,
/// permissions, Launch at Login, update checks, and system lifecycle hooks.
@MainActor
final class MacKeyThockCoordinator: ObservableObject {
    @Published var settings: AppSettings {
        didSet {
            var sanitized = settings
            sanitized.sanitize()
            if sanitized != settings {
                settings = sanitized
                return
            }
            settingsStore.save(sanitized)
            applySettingsToEngine()
            syncListenerState()
            startListenerMonitorIfNeeded()
        }
    }

    @Published private(set) var availablePacks: [SoundPackMetadata]
    @Published private(set) var isListening: Bool = false
    @Published private(set) var lastKeyPressedName: String?
    @Published private(set) var audioErrorMessage: String?

    let permissionService = InputMonitoringPermissionService()
    let updateChecker = GitHubUpdateChecker()
    let launchAtLogin = LaunchAtLoginService()

    var onRequestSettingsWindow: (() -> Void)?
    var onRequestPermissionOnboarding: (() -> Void)?

    var needsRelaunchForPermission: Bool {
        permissionService.isGranted && settings.isEnabled && !isListening
    }

    private let settingsStore: AppSettingsStore
    private let soundEngine = SoundEngine()
    private let keyListener = KeyEventListener()
    private let lifecycleObserver = SystemLifecycleObserver()
    private var listenerPollTask: Task<Void, Never>?
    private var isSleeping = false

    init(settingsStore: AppSettingsStore = AppSettingsStore()) {
        self.settingsStore = settingsStore

        let discovered = soundEngine.reloadPacks()
        var loaded = settingsStore.load()
        if !discovered.isEmpty, !discovered.contains(where: { $0.id == loaded.selectedPackID }) {
            loaded.selectedPackID = discovered[0].id
            settingsStore.save(loaded)
        }

        self.availablePacks = discovered
        self.settings = loaded

        applySettingsToEngine()
        self.audioErrorMessage = soundEngine.lastError

        lifecycleObserver.onSystemSleep = { [weak self] in
            Task { @MainActor in
                self?.handleSystemSleep()
            }
        }
        lifecycleObserver.onSystemWake = { [weak self] in
            Task { @MainActor in
                self?.handleSystemWake()
            }
        }
        lifecycleObserver.onTerminateSignal = { [weak self] in
            Task { @MainActor in
                self?.cleanup()
                NSApp.terminate(nil)
            }
        }
        lifecycleObserver.start()

        syncListenerState()
        startListenerMonitorIfNeeded()
    }

    func selectAndPreview(_ pack: SoundPackMetadata) {
        settings.selectedPackID = pack.id
        soundEngine.playPreview(for: pack.id)
        audioErrorMessage = soundEngine.lastError
    }

    func previewPack(_ pack: SoundPackMetadata) {
        soundEngine.playPreview(for: pack.id)
        audioErrorMessage = soundEngine.lastError
    }

    func reloadPacks() {
        let discovered = soundEngine.reloadPacks()
        availablePacks = discovered
        if !discovered.isEmpty, !discovered.contains(where: { $0.id == settings.selectedPackID }) {
            settings.selectedPackID = discovered[0].id
        } else {
            soundEngine.activePackID = settings.selectedPackID
        }
        audioErrorMessage = soundEngine.lastError
    }

    func openCustomPacksFolder() {
        SoundPackLoader.ensureCustomPacksDirectoryExists()
        NSWorkspace.shared.open(SoundPackLoader.customPacksDirectory)
    }

    func requestPermission() {
        _ = permissionService.requestPermissionPrompt()
        syncListenerState()
        startListenerMonitorIfNeeded()
    }

    func openPermissionSettings() {
        permissionService.openSystemSettings()
        startListenerMonitorIfNeeded()
    }

    func relaunchApp() {
        cleanup()

        let bundlePath = Bundle.main.bundlePath
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = ["-n", bundlePath]
        try? process.run()

        NSApp.terminate(nil)
    }

    func runAutomaticUpdateCheckIfNeeded() {
        updateChecker.performAutomaticCheckIfNeeded(isEnabled: settings.automaticUpdateChecksEnabled)
    }

    func syncListenerState() {
        let granted = permissionService.refresh()

        if !isSleeping && settings.isEnabled && granted {
            if !isListening {
                let engine = soundEngine
                isListening = keyListener.start { [weak self] keyCode, isDown in
                    engine.play(keyCode: keyCode, isDown: isDown)
                    if isDown {
                        let label = KeyboardLayoutMapper.displayKeyName(for: keyCode)
                        Task { @MainActor [weak self] in
                            self?.lastKeyPressedName = label
                        }
                    }
                }
            }
        } else if isListening {
            keyListener.stop()
            isListening = false
        }

        audioErrorMessage = soundEngine.lastError
    }

    func cleanup() {
        listenerPollTask?.cancel()
        listenerPollTask = nil
        permissionService.stopPolling()
        lifecycleObserver.stop()
        keyListener.stop()
        isListening = false
        soundEngine.stop()
    }

    private func applySettingsToEngine() {
        soundEngine.isEnabled = settings.isEnabled
        soundEngine.volume = Float(settings.volume)
        soundEngine.activePackID = settings.selectedPackID
        soundEngine.tonePreset = settings.tonePreset
        soundEngine.spatialAudioEnabled = settings.spatialAudioEnabled
        soundEngine.upstrokeEnabled = settings.upstrokeEnabled
        audioErrorMessage = soundEngine.lastError
    }

    private func startListenerMonitorIfNeeded() {
        guard !isSleeping && settings.isEnabled && !isListening, listenerPollTask == nil else {
            return
        }

        listenerPollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                guard let self else { break }
                self.syncListenerState()
                if self.isSleeping || !self.settings.isEnabled || self.isListening {
                    self.listenerPollTask = nil
                    break
                }
            }
        }
    }

    private func handleSystemSleep() {
        isSleeping = true
        listenerPollTask?.cancel()
        listenerPollTask = nil
        keyListener.stop()
        isListening = false
        soundEngine.stop()
    }

    private func handleSystemWake() {
        isSleeping = false
        soundEngine.resumeIfNeeded()
        syncListenerState()
        startListenerMonitorIfNeeded()
    }
}
