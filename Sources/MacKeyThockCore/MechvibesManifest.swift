import Foundation

/// Pure-Foundation representation of a Mechvibes v2 `config.json` manifest.
public struct MechvibesManifest: Decodable, Sendable {
    public let name: String?
    public let author: String?
    public let audioFile: String?
    public let definitions: [String: MechvibesKeyDefinition?]?

    public init(
        name: String?,
        author: String?,
        audioFile: String?,
        definitions: [String: MechvibesKeyDefinition?]?
    ) {
        self.name = name
        self.author = author
        self.audioFile = audioFile
        self.definitions = definitions
    }

    enum CodingKeys: String, CodingKey {
        case name
        case author
        case audioFile = "audio_file"
        case definitions
    }

    public static func decode(from data: Data) throws -> MechvibesManifest {
        try JSONDecoder().decode(MechvibesManifest.self, from: data)
    }
}

/// Key timing ranges supporting both nested `[[startMs, endMs], ...]` and flat `[startMs, endMs]` entries.
public struct MechvibesKeyDefinition: Decodable, Equatable, Sendable {
    public let timing: [[Double]]

    public init(timing: [[Double]]) {
        self.timing = timing
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let nested = try? container.decode([[Double]].self, forKey: .timing) {
            self.timing = nested
        } else if let flat = try? container.decode([Double].self, forKey: .timing), flat.count >= 2 {
            self.timing = [flat]
        } else {
            self.timing = []
        }
    }

    enum CodingKeys: String, CodingKey {
        case timing
    }
}

/// Pure-Swift audio slicing and pack normalization math used by `SoundPackLoader`.
public enum AudioSliceMath {
    public static let defaultAudioCandidates: [String] = [
        "sound.flac",
        "sound.wav",
        "sound.ogg",
        "sound.caf",
        "sound.mp3"
    ]

    public static let minimumSliceFrames = 25

    /// Gentle pack-level gain preserving dynamic range across keys and down/up phases.
    public static func normalizationGain(maxAbs: Float) -> Float {
        if maxAbs > 0.0005 && maxAbs < 0.92 {
            return min(2.2, 0.92 / maxAbs)
        } else if maxAbs > 0.98 {
            return 0.95 / maxAbs
        }
        return 1.0
    }

    /// Computes a clamped sample range for `[startMs, endMs]` at `sampleRate`, or `nil` if too short/invalid.
    public static func frameRange(
        startMs: Double,
        endMs: Double,
        sampleRate: Double,
        totalFrames: Int
    ) -> Range<Int>? {
        guard sampleRate > 0, totalFrames > 0, endMs > startMs else {
            return nil
        }
        let startFrame = max(0, min(totalFrames, Int((startMs / 1000.0) * sampleRate)))
        let endFrame = max(0, min(totalFrames, Int((endMs / 1000.0) * sampleRate)))
        guard endFrame - startFrame >= minimumSliceFrames else {
            return nil
        }
        return startFrame..<endFrame
    }
}
