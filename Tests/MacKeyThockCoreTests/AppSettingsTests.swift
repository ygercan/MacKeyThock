import Foundation
import XCTest
@testable import MacKeyThockCore

final class AppSettingsTests: XCTestCase {
    func testDefaultsMatchManifestoPrivacyRules() {
        let settings = AppSettings()
        XCTAssertTrue(settings.isEnabled)
        XCTAssertEqual(settings.volume, 0.75, accuracy: 0.0001)
        XCTAssertEqual(settings.selectedPackID, BuiltInSoundPackCatalog.defaultPackID)
        XCTAssertEqual(settings.tonePreset, .natural)
        XCTAssertTrue(settings.spatialAudioEnabled)
        XCTAssertTrue(settings.upstrokeEnabled)
        XCTAssertFalse(settings.automaticUpdateChecksEnabled)
    }

    func testSanitizeClampsVolumeAndEmptyPackID() {
        var high = AppSettings(volume: 2.5, selectedPackID: "   ")
        high.sanitize()
        XCTAssertEqual(high.volume, 1.0)
        XCTAssertEqual(high.selectedPackID, BuiltInSoundPackCatalog.defaultPackID)

        var low = AppSettings(volume: -0.5, selectedPackID: "custom:demo")
        low.sanitize()
        XCTAssertEqual(low.volume, 0.0)
        XCTAssertEqual(low.selectedPackID, "custom:demo")

        var nan = AppSettings(volume: .nan)
        nan.sanitize()
        XCTAssertEqual(nan.volume, AppSettings.defaultVolume)
    }

    func testStoreRoundTripPersistence() {
        let suiteName = "com.ygercan.mackeythock.tests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            return XCTFail("Could not create isolated UserDefaults suite")
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = AppSettingsStore(defaults: defaults)
        XCTAssertEqual(store.load(), AppSettings())

        let updated = AppSettings(
            isEnabled: false,
            volume: 0.42,
            selectedPackID: "cherrymx-blue-pbt",
            tonePreset: .crisp,
            spatialAudioEnabled: false,
            upstrokeEnabled: false,
            automaticUpdateChecksEnabled: true
        )
        store.save(updated)
        XCTAssertEqual(store.load(), updated)
    }
}
