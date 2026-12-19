import Foundation

/// User-configurable preferences for MacKeyThock.
public struct AppSettings: Equatable, Sendable {
    public static let defaultVolume: Double = 0.75

    public var isEnabled: Bool
    public var volume: Double
    public var selectedPackID: String
    public var tonePreset: TonePreset
    public var spatialAudioEnabled: Bool
    public var upstrokeEnabled: Bool
    /// Opt-in weekly update check (always off by default per Manifesto v1.1 privacy rule).
    public var automaticUpdateChecksEnabled: Bool

    public init(
        isEnabled: Bool = true,
        volume: Double = AppSettings.defaultVolume,
        selectedPackID: String = BuiltInSoundPackCatalog.defaultPackID,
        tonePreset: TonePreset = .natural,
        spatialAudioEnabled: Bool = true,
        upstrokeEnabled: Bool = true,
        automaticUpdateChecksEnabled: Bool = false
    ) {
        self.isEnabled = isEnabled
        self.volume = volume
        self.selectedPackID = selectedPackID
        self.tonePreset = tonePreset
        self.spatialAudioEnabled = spatialAudioEnabled
        self.upstrokeEnabled = upstrokeEnabled
        self.automaticUpdateChecksEnabled = automaticUpdateChecksEnabled
        self.sanitize()
    }

    public mutating func sanitize() {
        if !volume.isFinite {
            volume = Self.defaultVolume
        }
        volume = min(1.0, max(0.0, volume))

        let trimmedPack = selectedPackID.trimmingCharacters(in: .whitespacesAndNewlines)
        selectedPackID = trimmedPack.isEmpty ? BuiltInSoundPackCatalog.defaultPackID : trimmedPack
    }
}

/// Persists `AppSettings` strictly in standard `UserDefaults`.
public final class AppSettingsStore {
    public enum Key {
        public static let isEnabled = "com.ygercan.mackeythock.isEnabled"
        public static let volume = "com.ygercan.mackeythock.volume"
        public static let selectedPackID = "com.ygercan.mackeythock.selectedPackID"
        public static let tonePreset = "com.ygercan.mackeythock.tonePreset"
        public static let spatialAudioEnabled = "com.ygercan.mackeythock.spatialAudioEnabled"
        public static let upstrokeEnabled = "com.ygercan.mackeythock.upstrokeEnabled"
        public static let automaticUpdateChecksEnabled = "com.ygercan.mackeythock.automaticUpdateChecksEnabled"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> AppSettings {
        let isEnabled = defaults.object(forKey: Key.isEnabled) as? Bool ?? true
        let volume = defaults.object(forKey: Key.volume) as? Double ?? AppSettings.defaultVolume
        let selectedPackID = defaults.string(forKey: Key.selectedPackID) ?? BuiltInSoundPackCatalog.defaultPackID
        let rawTone = defaults.string(forKey: Key.tonePreset) ?? TonePreset.natural.rawValue
        let tonePreset = TonePreset(rawValue: rawTone) ?? .natural
        let spatialAudioEnabled = defaults.object(forKey: Key.spatialAudioEnabled) as? Bool ?? true
        let upstrokeEnabled = defaults.object(forKey: Key.upstrokeEnabled) as? Bool ?? true
        let automaticUpdateChecksEnabled = defaults.object(forKey: Key.automaticUpdateChecksEnabled) as? Bool ?? false

        var settings = AppSettings(
            isEnabled: isEnabled,
            volume: volume,
            selectedPackID: selectedPackID,
            tonePreset: tonePreset,
            spatialAudioEnabled: spatialAudioEnabled,
            upstrokeEnabled: upstrokeEnabled,
            automaticUpdateChecksEnabled: automaticUpdateChecksEnabled
        )
        settings.sanitize()
        return settings
    }

    public func save(_ settings: AppSettings) {
        var sanitized = settings
        sanitized.sanitize()

        defaults.set(sanitized.isEnabled, forKey: Key.isEnabled)
        defaults.set(sanitized.volume, forKey: Key.volume)
        defaults.set(sanitized.selectedPackID, forKey: Key.selectedPackID)
        defaults.set(sanitized.tonePreset.rawValue, forKey: Key.tonePreset)
        defaults.set(sanitized.spatialAudioEnabled, forKey: Key.spatialAudioEnabled)
        defaults.set(sanitized.upstrokeEnabled, forKey: Key.upstrokeEnabled)
        defaults.set(sanitized.automaticUpdateChecksEnabled, forKey: Key.automaticUpdateChecksEnabled)
    }
}
