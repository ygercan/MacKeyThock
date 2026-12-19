import XCTest
@testable import MacKeyThockCore

final class SwitchWaveformGeneratorTests: XCTestCase {
    func testAllCombinationsProduceValidFiniteScaledWaveforms() {
        for profile in SwitchProfile.allCases {
            for keyClass in KeySoundClass.allCases {
                for phase in StrokePhase.allCases {
                    let variations = SwitchWaveformGenerator.synthesizeVariations(
                        profile: profile,
                        keyClass: keyClass,
                        phase: phase,
                        count: 5
                    )
                    XCTAssertEqual(variations.count, 5)

                    for samples in variations {
                        XCTAssertFalse(samples.isEmpty)
                        var peak: Float = 0.0
                        for sample in samples {
                            XCTAssertTrue(sample.isFinite)
                            peak = max(peak, abs(sample))
                        }
                        XCTAssertGreaterThan(peak, 0.01)
                        XCTAssertLessThanOrEqual(peak, 1.0)
                    }
                }
            }

            let down = SwitchWaveformGenerator.synthesizeSingle(
                profile: profile,
                keyClass: .alpha,
                phase: .down,
                variationIndex: 0
            )
            let up = SwitchWaveformGenerator.synthesizeSingle(
                profile: profile,
                keyClass: .alpha,
                phase: .up,
                variationIndex: 0
            )
            let downPeak = down.map { abs($0) }.max() ?? 0
            let upPeak = up.map { abs($0) }.max() ?? 0
            XCTAssertGreaterThan(downPeak, upPeak)
        }
    }

    func testDeterministicOutputForSameSeed() {
        let first = SwitchWaveformGenerator.synthesizeSingle(
            profile: .thockyCream,
            keyClass: .space,
            phase: .down,
            variationIndex: 2
        )
        let second = SwitchWaveformGenerator.synthesizeSingle(
            profile: .thockyCream,
            keyClass: .space,
            phase: .down,
            variationIndex: 2
        )
        XCTAssertEqual(first, second)
    }

    func testZeroCountReturnsEmptyArray() {
        let result = SwitchWaveformGenerator.synthesizeVariations(
            profile: .clickyBlue,
            keyClass: .alpha,
            phase: .down,
            count: 0
        )
        XCTAssertTrue(result.isEmpty)
    }
}
