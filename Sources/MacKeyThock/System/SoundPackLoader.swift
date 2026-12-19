import AVFoundation
import Foundation
import MacKeyThockCore

/// A studio or community sound pack loaded into memory as slice-exact PCM buffers.
struct LoadedSoundPack: @unchecked Sendable {
    let metadata: SoundPackMetadata
    let downBuffers: [String: AVAudioPCMBuffer]
    let upBuffers: [String: AVAudioPCMBuffer]
    let fallbackDown: [AVAudioPCMBuffer]
    let fallbackUp: [AVAudioPCMBuffer]
}

enum SoundPackError: Error, LocalizedError {
    case missingConfig(URL)
    case missingAudioFile(URL)
    case invalidAudioFormat
    case emptyAudioData
    case converterCreationFailed

    var errorDescription: String? {
        switch self {
        case .missingConfig(let url):
            return "Missing config.json at \(url.path)"
        case .missingAudioFile(let url):
            return "Missing audio file at \(url.path)"
        case .invalidAudioFormat:
            return "Unsupported audio format."
        case .emptyAudioData:
            return "Audio file is empty."
        case .converterCreationFailed:
            return "Could not initialize audio converter."
        }
    }
}

/// Discovers and decodes Mechvibes v2 sound packs (built-in FLAC sprites and user custom folders).
enum SoundPackLoader {
    static var customPacksDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return appSupport.appendingPathComponent("MacKeyThock/Packs", isDirectory: true)
    }

    static func ensureCustomPacksDirectoryExists() {
        try? FileManager.default.createDirectory(at: customPacksDirectory, withIntermediateDirectories: true)
    }

    static func builtInPacksDirectory() -> URL? {
        if let mainPacks = Bundle.main.resourceURL?.appendingPathComponent("SoundPacks", isDirectory: true),
           FileManager.default.fileExists(atPath: mainPacks.path) {
            return mainPacks
        }
        let devPacks = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Resources/SoundPacks", isDirectory: true)
        if FileManager.default.fileExists(atPath: devPacks.path) {
            return devPacks
        }
        return nil
    }

    static func discoverPacks() -> [SoundPackMetadata] {
        var discovered: [SoundPackMetadata] = []
        var seenIDs: Set<String> = []

        if let builtInRoot = builtInPacksDirectory() {
            for entry in BuiltInSoundPackCatalog.entries {
                let dir = builtInRoot.appendingPathComponent(entry.id, isDirectory: true)
                let configURL = dir.appendingPathComponent("config.json")
                guard FileManager.default.fileExists(atPath: configURL.path) else { continue }
                let manifest = try? decodeManifest(at: configURL)
                discovered.append(
                    SoundPackMetadata(
                        id: entry.id,
                        name: manifest?.name ?? entry.defaultName,
                        subtitle: entry.subtitle,
                        author: manifest?.author ?? "Mechvibes",
                        isCustom: false,
                        directoryURL: dir
                    )
                )
                seenIDs.insert(entry.id)
            }
        }

        let customRoot = customPacksDirectory
        if let subdirs = try? FileManager.default.contentsOfDirectory(
            at: customRoot,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            let sorted = subdirs.sorted {
                $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending
            }
            for dir in sorted {
                let isDir = (try? dir.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                guard isDir else { continue }
                let configURL = dir.appendingPathComponent("config.json")
                guard FileManager.default.fileExists(atPath: configURL.path) else { continue }

                let folderID = "custom:\(dir.lastPathComponent)"
                guard !seenIDs.contains(folderID) else { continue }
                let manifest = try? decodeManifest(at: configURL)
                let displayName = manifest?.name?.trimmingCharacters(in: .whitespacesAndNewlines)
                let finalName = (displayName?.isEmpty == false) ? displayName! : dir.lastPathComponent
                let authorName = manifest?.author?.trimmingCharacters(in: .whitespacesAndNewlines)
                let resolvedAuthor = (authorName?.isEmpty == false) ? authorName! : "Custom"

                discovered.append(
                    SoundPackMetadata(
                        id: folderID,
                        name: finalName,
                        subtitle: "Custom pack (\(resolvedAuthor))",
                        author: resolvedAuthor,
                        isCustom: true,
                        directoryURL: dir
                    )
                )
                seenIDs.insert(folderID)
            }
        }

        return discovered
    }

    static func loadPack(from metadata: SoundPackMetadata) throws -> LoadedSoundPack {
        let configURL = metadata.directoryURL.appendingPathComponent("config.json")
        guard FileManager.default.fileExists(atPath: configURL.path) else {
            throw SoundPackError.missingConfig(configURL)
        }

        let manifest = try decodeManifest(at: configURL)
        let audioURL = try resolveAudioFileURL(in: metadata.directoryURL, preferredName: manifest.audioFile)
        let spriteBuffer = try readMono48kBuffer(from: audioURL)

        let totalFrames = Int(spriteBuffer.frameLength)
        guard totalFrames > 0, let spriteData = spriteBuffer.floatChannelData?[0] else {
            throw SoundPackError.emptyAudioData
        }

        var maxAbs: Float = 0.0
        for i in 0..<totalFrames {
            let a = fabsf(spriteData[i])
            if a > maxAbs { maxAbs = a }
        }
        let normGain = AudioSliceMath.normalizationGain(maxAbs: maxAbs)

        let sampleRate = SwitchSynthesizer.sampleRate
        var downBuffers: [String: AVAudioPCMBuffer] = [:]
        var upBuffers: [String: AVAudioPCMBuffer] = [:]

        for (keyName, maybeDef) in manifest.definitions ?? [:] {
            guard let def = maybeDef, !def.timing.isEmpty else { continue }

            let downRange = def.timing[0]
            if downRange.count >= 2,
               let buf = sliceBuffer(
                   from: spriteData,
                   totalFrames: totalFrames,
                   startMs: downRange[0],
                   endMs: downRange[1],
                   sampleRate: sampleRate,
                   gain: normGain
               ) {
                downBuffers[keyName] = buf
            }

            if def.timing.count >= 2 {
                let upRange = def.timing[1]
                if upRange.count >= 2,
                   let buf = sliceBuffer(
                       from: spriteData,
                       totalFrames: totalFrames,
                       startMs: upRange[0],
                       endMs: upRange[1],
                       sampleRate: sampleRate,
                       gain: normGain
                   ) {
                    upBuffers[keyName] = buf
                }
            }
        }

        let alphaKeys = (65...90).compactMap { UnicodeScalar($0).map { "Key\($0)" } }
        var fallbackDown = alphaKeys.compactMap { downBuffers[$0] }
        var fallbackUp = alphaKeys.compactMap { upBuffers[$0] }
        if fallbackDown.isEmpty {
            fallbackDown = Array(downBuffers.values.prefix(12))
        }
        if fallbackUp.isEmpty {
            fallbackUp = Array(upBuffers.values.prefix(12))
        }

        return LoadedSoundPack(
            metadata: metadata,
            downBuffers: downBuffers,
            upBuffers: upBuffers,
            fallbackDown: fallbackDown,
            fallbackUp: fallbackUp
        )
    }

    private static func decodeManifest(at url: URL) throws -> MechvibesManifest {
        let data = try Data(contentsOf: url)
        return try MechvibesManifest.decode(from: data)
    }

    private static func resolveAudioFileURL(in dir: URL, preferredName: String?) throws -> URL {
        if let preferredName, !preferredName.isEmpty {
            let preferredURL = dir.appendingPathComponent(preferredName)
            if FileManager.default.fileExists(atPath: preferredURL.path) {
                return preferredURL
            }
        }
        for candidate in AudioSliceMath.defaultAudioCandidates {
            let candidateURL = dir.appendingPathComponent(candidate)
            if FileManager.default.fileExists(atPath: candidateURL.path) {
                return candidateURL
            }
        }
        let target = dir.appendingPathComponent(preferredName ?? "sound.flac")
        throw SoundPackError.missingAudioFile(target)
    }

    private static func readMono48kBuffer(from url: URL) throws -> AVAudioPCMBuffer {
        let file = try AVAudioFile(forReading: url)
        let srcFormat = file.processingFormat
        let srcFrameCount = AVAudioFrameCount(file.length)
        guard srcFrameCount > 0 else {
            throw SoundPackError.emptyAudioData
        }

        guard let srcBuffer = AVAudioPCMBuffer(pcmFormat: srcFormat, frameCapacity: srcFrameCount) else {
            throw SoundPackError.invalidAudioFormat
        }
        try file.read(into: srcBuffer)

        let targetFormat = SwitchSynthesizer.audioFormat
        if srcFormat.sampleRate == targetFormat.sampleRate &&
            srcFormat.channelCount == targetFormat.channelCount &&
            srcFormat.commonFormat == targetFormat.commonFormat {
            return srcBuffer
        }

        guard let converter = AVAudioConverter(from: srcFormat, to: targetFormat) else {
            throw SoundPackError.converterCreationFailed
        }

        let ratio = targetFormat.sampleRate / srcFormat.sampleRate
        let dstCapacity = AVAudioFrameCount(ceil(Double(srcBuffer.frameLength) * ratio)) + 128
        guard let dstBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: dstCapacity) else {
            throw SoundPackError.invalidAudioFormat
        }

        final class InputState: @unchecked Sendable {
            var consumed = false
        }
        let inputState = InputState()
        var conversionError: NSError?

        let status = converter.convert(to: dstBuffer, error: &conversionError) { _, outStatus in
            if inputState.consumed {
                outStatus.pointee = .endOfStream
                return nil
            }
            inputState.consumed = true
            outStatus.pointee = .haveData
            return srcBuffer
        }

        if status == .error || conversionError != nil {
            throw conversionError ?? SoundPackError.converterCreationFailed
        }
        return dstBuffer
    }

    private static func sliceBuffer(
        from source: UnsafePointer<Float>,
        totalFrames: Int,
        startMs: Double,
        endMs: Double,
        sampleRate: Double,
        gain: Float
    ) -> AVAudioPCMBuffer? {
        guard let range = AudioSliceMath.frameRange(
            startMs: startMs,
            endMs: endMs,
            sampleRate: sampleRate,
            totalFrames: totalFrames
        ) else {
            return nil
        }

        let count = range.count
        let frameCount = AVAudioFrameCount(count)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: SwitchSynthesizer.audioFormat, frameCapacity: frameCount),
              let dst = buffer.floatChannelData?[0] else {
            return nil
        }
        buffer.frameLength = frameCount

        let fadeInFrames = min(count / 4, max(1, Int(0.0004 * sampleRate)))  // 0.4 ms attack preserve
        let fadeOutFrames = min(count / 3, max(1, Int(0.004 * sampleRate)))  // 4 ms smooth cosine release

        for i in 0..<count {
            var sample = source[range.lowerBound + i] * gain

            if i < fadeInFrames {
                sample *= Float(i) / Float(fadeInFrames)
            }
            let remaining = count - 1 - i
            if remaining < fadeOutFrames {
                let phase = Float(remaining) / Float(fadeOutFrames)
                let cosine = 0.5 * (1.0 - cosf(Float.pi * phase))
                sample *= cosine
            }

            dst[i] = sample
        }
        return buffer
    }
}
