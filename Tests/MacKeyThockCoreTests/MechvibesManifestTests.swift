import Foundation
import XCTest
@testable import MacKeyThockCore

final class MechvibesManifestTests: XCTestCase {
    func testDecodesNestedAndFlatTimingFormats() throws {
        let json = """
        {
          "name": "Test Pack",
          "author": "Tester",
          "audio_file": "sound.flac",
          "definitions": {
            "KeyA": { "timing": [[10, 90], [100, 170]] },
            "Space": { "timing": [200, 320] },
            "NullKey": null
          }
        }
        """
        let manifest = try MechvibesManifest.decode(from: Data(json.utf8))
        XCTAssertEqual(manifest.name, "Test Pack")
        XCTAssertEqual(manifest.author, "Tester")
        XCTAssertEqual(manifest.audioFile, "sound.flac")
        XCTAssertEqual(manifest.definitions?["KeyA"]??.timing, [[10, 90], [100, 170]])
        XCTAssertEqual(manifest.definitions?["Space"]??.timing, [[200, 320]])
    }

    func testAudioSliceMathNormalizationAndRange() {
        XCTAssertEqual(AudioSliceMath.normalizationGain(maxAbs: 0.46), 2.0, accuracy: 0.001)
        XCTAssertEqual(AudioSliceMath.normalizationGain(maxAbs: 0.10), 2.2, accuracy: 0.001)
        XCTAssertEqual(AudioSliceMath.normalizationGain(maxAbs: 0.95), 1.0, accuracy: 0.001)
        XCTAssertEqual(AudioSliceMath.normalizationGain(maxAbs: 1.90), 0.5, accuracy: 0.001)
        XCTAssertEqual(AudioSliceMath.normalizationGain(maxAbs: 0.0), 1.0, accuracy: 0.001)

        let range = AudioSliceMath.frameRange(
            startMs: 100,
            endMs: 200,
            sampleRate: 48_000,
            totalFrames: 48_000
        )
        XCTAssertEqual(range, 4_800..<9_600)

        // Clamps endMs beyond totalFrames safely.
        let clamped = AudioSliceMath.frameRange(
            startMs: 900,
            endMs: 1500,
            sampleRate: 48_000,
            totalFrames: 48_000
        )
        XCTAssertEqual(clamped, 43_200..<48_000)

        XCTAssertNil(AudioSliceMath.frameRange(startMs: 200, endMs: 100, sampleRate: 48_000, totalFrames: 48_000))
        XCTAssertNil(AudioSliceMath.frameRange(startMs: 100, endMs: 100.1, sampleRate: 48_000, totalFrames: 48_000))
    }

    func testAllFiveBundledSoundPacksHaveValidManifestsAndRequiredKeys() throws {
        let packsRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Resources/SoundPacks", isDirectory: true)

        XCTAssertEqual(BuiltInSoundPackCatalog.entries.count, 5)

        for entry in BuiltInSoundPackCatalog.entries {
            let dir = packsRoot.appendingPathComponent(entry.id, isDirectory: true)
            let configURL = dir.appendingPathComponent("config.json")
            let audioURL = dir.appendingPathComponent("sound.flac")

            XCTAssertTrue(FileManager.default.fileExists(atPath: configURL.path), "Missing config.json for \(entry.id)")
            XCTAssertTrue(FileManager.default.fileExists(atPath: audioURL.path), "Missing sound.flac for \(entry.id)")

            let data = try Data(contentsOf: configURL)
            let manifest = try MechvibesManifest.decode(from: data)
            let definitions = try XCTUnwrap(manifest.definitions)

            let validDownCount = definitions.values.compactMap { $0 }.filter { ($0.timing.first?.count ?? 0) >= 2 }.count
            let validUpCount = definitions.values.compactMap { $0 }.filter { $0.timing.count >= 2 && $0.timing[1].count >= 2 }.count

            XCTAssertGreaterThan(validDownCount, 80, "Too few down definitions in \(entry.id)")
            XCTAssertGreaterThan(validUpCount, 80, "Too few up definitions in \(entry.id)")

            for requiredKey in ["KeyA", "Space", "Enter", "Backspace"] {
                let def = try XCTUnwrap(definitions[requiredKey] ?? nil, "Missing \(requiredKey) in \(entry.id)")
                XCTAssertGreaterThanOrEqual(def.timing.count, 2)
                XCTAssertGreaterThan(def.timing[0][1], def.timing[0][0])
                XCTAssertGreaterThan(def.timing[1][1], def.timing[1][0])
            }
        }
    }
}
