import AVFoundation
import Foundation
import MacKeyThockCore
import os

/// Zero-latency polyphonic audio engine using studio-recorded Mechvibes packs
/// and a live 3-band `AVAudioUnitEQ` tone shaper.
final class SoundEngine: @unchecked Sendable {
    private struct FallbackKey: Hashable {
        let profile: SwitchProfile
        let keyClass: KeySoundClass
        let phase: StrokePhase
    }

    private static let logger = Logger(subsystem: "com.ygercan.mackeythock", category: "SoundEngine")

    private let lock = NSLock()
    private let engine = AVAudioEngine()
    private let eqNode = AVAudioUnitEQ(numberOfBands: 3)
    private let players: [AVAudioPlayerNode]
    private var nextVoiceIndex: Int = 0

    private var availablePacksCache: [SoundPackMetadata] = []
    private var loadedPacksCache: [String: LoadedSoundPack] = [:]
    private var fallbackBufferCache: [FallbackKey: [AVAudioPCMBuffer]] = [:]
    private var configObserver: NSObjectProtocol?

    private var _isEnabled: Bool = true
    private var _volume: Float = Float(AppSettings.defaultVolume)
    private var _activePackID: String = BuiltInSoundPackCatalog.defaultPackID
    private var _tonePreset: TonePreset = .natural
    private var _spatialAudioEnabled: Bool = true
    private var _upstrokeEnabled: Bool = true
    private var _lastError: String?

    var isEnabled: Bool {
        get { lock.withLock { _isEnabled } }
        set { lock.withLock { _isEnabled = newValue } }
    }

    var volume: Float {
        get { lock.withLock { _volume } }
        set { lock.withLock { _volume = min(1.0, max(0.0, newValue)) } }
    }

    var activePackID: String {
        get { lock.withLock { _activePackID } }
        set {
            lock.withLock { _activePackID = newValue }
            _ = ensurePackLoaded(id: newValue)
        }
    }

    var tonePreset: TonePreset {
        get { lock.withLock { _tonePreset } }
        set {
            lock.withLock { _tonePreset = newValue }
            applyTonePreset(newValue)
        }
    }

    var spatialAudioEnabled: Bool {
        get { lock.withLock { _spatialAudioEnabled } }
        set { lock.withLock { _spatialAudioEnabled = newValue } }
    }

    var upstrokeEnabled: Bool {
        get { lock.withLock { _upstrokeEnabled } }
        set { lock.withLock { _upstrokeEnabled = newValue } }
    }

    var lastError: String? {
        lock.withLock { _lastError }
    }

    init(voiceCount: Int = 12) {
        var createdPlayers: [AVAudioPlayerNode] = []
        createdPlayers.reserveCapacity(voiceCount)

        let monoFormat = SwitchSynthesizer.audioFormat
        engine.attach(eqNode)

        for _ in 0..<voiceCount {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            // Connect directly to mainMixerNode so player.pan pans accurately across stereo output.
            engine.connect(player, to: engine.mainMixerNode, format: monoFormat)
            createdPlayers.append(player)
        }
        self.players = createdPlayers

        let outFormat = engine.outputNode.outputFormat(forBus: 0)
        let stereoFormat: AVAudioFormat? = (outFormat.sampleRate > 0)
            ? AVAudioFormat(standardFormatWithSampleRate: outFormat.sampleRate, channels: 2)
            : nil

        engine.connect(engine.mainMixerNode, to: eqNode, format: stereoFormat)
        engine.connect(eqNode, to: engine.outputNode, format: stereoFormat)

        applyTonePreset(.natural)
        _ = reloadPacks()
        ensureEngineRunning()

        configObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: nil
        ) { [weak self] _ in
            self?.handleConfigurationChange()
        }
    }

    deinit {
        if let observer = configObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        engine.stop()
    }

    func stop() {
        lock.withLock {
            for player in players {
                player.stop()
            }
            if engine.isRunning {
                engine.stop()
            }
        }
    }

    func resumeIfNeeded() {
        let enabled = lock.withLock { _isEnabled }
        if enabled {
            ensureEngineRunning()
        }
    }

    @discardableResult
    func reloadPacks() -> [SoundPackMetadata] {
        let discovered = SoundPackLoader.discoverPacks()
        let currentID = lock.withLock {
            availablePacksCache = discovered
            loadedPacksCache.removeAll()
            return _activePackID
        }

        if let first = discovered.first, !discovered.contains(where: { $0.id == currentID }) {
            lock.withLock { _activePackID = first.id }
            _ = ensurePackLoaded(id: first.id)
        } else {
            _ = ensurePackLoaded(id: currentID)
        }

        return discovered
    }

    func play(keyCode: UInt16, isDown: Bool) {
        let state = lock.withLock {
            (_isEnabled, _volume, _activePackID, _spatialAudioEnabled, _upstrokeEnabled)
        }
        guard state.0 else { return }
        if !isDown && !state.4 { return }

        triggerSound(
            packID: state.2,
            keyCode: keyCode,
            isDown: isDown,
            volume: state.1,
            spatial: state.3
        )
    }

    /// Plays a short realistic typing burst using the exact pack slices.
    func playPreview(for packID: String) {
        _ = ensurePackLoaded(id: packID)

        let (vol, spatial, upEnabled) = lock.withLock {
            (_volume, _spatialAudioEnabled, _upstrokeEnabled)
        }
        let previewVolume = max(vol, 0.45)

        // Realistic rhythm: T - h - o - c - k - Space - Return
        let sequence: [(UInt16, UInt64)] = [
            (17, 0),            // T
            (4, 85_000_000),    // H
            (31, 165_000_000),  // O
            (8, 250_000_000),   // C
            (40, 330_000_000),  // K
            (49, 430_000_000),  // Space
            (36, 560_000_000)   // Return
        ]

        Task.detached(priority: .userInitiated) { [weak self] in
            var lastTime: UInt64 = 0
            for (keyCode, delayNs) in sequence {
                let delta = delayNs - lastTime
                lastTime = delayNs
                if delta > 0 {
                    try? await Task.sleep(nanoseconds: delta)
                }
                self?.triggerSound(
                    packID: packID,
                    keyCode: keyCode,
                    isDown: true,
                    volume: previewVolume,
                    spatial: spatial
                )
                if upEnabled {
                    try? await Task.sleep(nanoseconds: 38_000_000)
                    lastTime += 38_000_000
                    self?.triggerSound(
                        packID: packID,
                        keyCode: keyCode,
                        isDown: false,
                        volume: previewVolume,
                        spatial: spatial
                    )
                }
            }
        }
    }

    private func triggerSound(
        packID: String,
        keyCode: UInt16,
        isDown: Bool,
        volume: Float,
        spatial: Bool
    ) {
        let pack = ensurePackLoaded(id: packID)
        let w3cName = KeyboardLayoutMapper.w3cCode(for: keyCode)

        let picked: (AVAudioPlayerNode, AVAudioPCMBuffer)? = lock.withLock {
            guard !players.isEmpty else { return nil }

            let buffer: AVAudioPCMBuffer?
            if let pack {
                if isDown {
                    buffer = pack.downBuffers[w3cName] ?? pack.fallbackDown.randomElement()
                } else {
                    buffer = pack.upBuffers[w3cName] ?? pack.fallbackUp.randomElement()
                }
            } else {
                let keyClass = KeyboardLayoutMapper.soundClass(for: keyCode)
                let phase: StrokePhase = isDown ? .down : .up
                let fKey = FallbackKey(profile: .thockyCream, keyClass: keyClass, phase: phase)
                let variations = fallbackBufferCache[fKey] ?? {
                    let s = SwitchSynthesizer.synthesizeVariations(
                        profile: .thockyCream,
                        keyClass: keyClass,
                        phase: phase
                    )
                    fallbackBufferCache[fKey] = s
                    return s
                }()
                buffer = variations.randomElement()
            }

            guard let resolvedBuffer = buffer else { return nil }
            let pickedPlayer = players[nextVoiceIndex]
            nextVoiceIndex = (nextVoiceIndex + 1) % players.count
            return (pickedPlayer, resolvedBuffer)
        }

        guard let (player, buffer) = picked else { return }

        ensureEngineRunning()
        guard engine.isRunning else { return }

        player.pan = spatial ? KeyboardLayoutMapper.stereoPan(for: keyCode) : 0.0
        player.volume = volume * Float.random(in: 0.93...1.0)
        player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        player.play()
    }

    private func ensurePackLoaded(id: String) -> LoadedSoundPack? {
        if let existing = lock.withLock({ loadedPacksCache[id] }) {
            return existing
        }

        let metadata: SoundPackMetadata? = lock.withLock {
            if availablePacksCache.isEmpty {
                availablePacksCache = SoundPackLoader.discoverPacks()
            }
            return availablePacksCache.first(where: { $0.id == id }) ?? availablePacksCache.first
        }

        guard let metadata else { return nil }

        do {
            let loaded = try SoundPackLoader.loadPack(from: metadata)
            lock.withLock {
                loadedPacksCache[metadata.id] = loaded
                if id != metadata.id {
                    loadedPacksCache[id] = loaded
                }
                _lastError = nil
            }
            return loaded
        } catch {
            let message = "Failed to load pack (\(metadata.id)): \(error.localizedDescription)"
            Self.logger.error("\(message, privacy: .public)")
            lock.withLock { _lastError = message }
            return nil
        }
    }

    private func applyTonePreset(_ preset: TonePreset) {
        lock.withLock {
            let bands = eqNode.bands
            guard bands.count >= 3 else { return }

            let lowShelf = bands[0]
            let presence = bands[1]
            let highShelf = bands[2]

            lowShelf.filterType = .lowShelf
            presence.filterType = .parametric
            highShelf.filterType = .highShelf

            switch preset {
            case .natural:
                lowShelf.bypass = true
                presence.bypass = true
                highShelf.bypass = true
                lowShelf.gain = 0
                presence.gain = 0
                highShelf.gain = 0

            case .thocky:
                lowShelf.frequency = 180
                lowShelf.gain = 4.5
                lowShelf.bypass = false

                presence.frequency = 1800
                presence.bandwidth = 1.0
                presence.gain = -1.0
                presence.bypass = false

                highShelf.frequency = 4500
                highShelf.gain = -2.5
                highShelf.bypass = false

            case .crisp:
                lowShelf.frequency = 160
                lowShelf.gain = -1.5
                lowShelf.bypass = false

                presence.frequency = 3200
                presence.bandwidth = 1.0
                presence.gain = 4.0
                presence.bypass = false

                highShelf.frequency = 6000
                highShelf.gain = 2.5
                highShelf.bypass = false
            }
        }
    }

    private func ensureEngineRunning() {
        lock.withLock {
            guard !engine.isRunning else { return }
            engine.prepare()
            do {
                try engine.start()
                _lastError = nil
            } catch {
                let message = "Failed to start audio engine: \(error.localizedDescription)"
                Self.logger.error("\(message, privacy: .public)")
                _lastError = message
            }
        }
    }

    private func handleConfigurationChange() {
        let preset = lock.withLock {
            engine.stop()
            engine.prepare()
            do {
                try engine.start()
                _lastError = nil
            } catch {
                let message = "Failed to restart audio output: \(error.localizedDescription)"
                Self.logger.error("\(message, privacy: .public)")
                _lastError = message
            }
            return _tonePreset
        }
        applyTonePreset(preset)
    }
}
