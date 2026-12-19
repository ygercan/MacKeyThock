import Foundation

/// Pure-Swift deterministic mechanical keyboard switch waveform generator (48 kHz mono PCM floats).
/// Used as a procedural fallback when a sound pack cannot be loaded and 100% unit-testable without AVFoundation.
public struct SwitchWaveformGenerator: Sendable {
    public static let sampleRate: Double = 48_000.0

    private struct SeededGenerator: RandomNumberGenerator {
        private var state: UInt64

        init(seed: UInt64) {
            self.state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed
        }

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }

        mutating func nextFloat(in range: ClosedRange<Float>) -> Float {
            let unit = Float(next() >> 40) / Float(1 << 24)
            return range.lowerBound + unit * (range.upperBound - range.lowerBound)
        }
    }

    private struct ProfileSpec {
        let startFreq: Float
        let endFreq: Float
        let bodyDecayMs: Float
        let noiseGain: Float
        let noiseDecayMs: Float
        let noiseBrightAlpha: Float
        let clickJacketGain: Float
        let baseGain: Float
        let durationMs: Float
    }

    private static func spec(for profile: SwitchProfile) -> ProfileSpec {
        switch profile {
        case .thockyCream:
            return ProfileSpec(
                startFreq: 250.0,
                endFreq: 105.0,
                bodyDecayMs: 14.5,
                noiseGain: 0.42,
                noiseDecayMs: 3.0,
                noiseBrightAlpha: 0.25,
                clickJacketGain: 0.0,
                baseGain: 0.88,
                durationMs: 46.0
            )
        case .tactilePurple:
            return ProfileSpec(
                startFreq: 390.0,
                endFreq: 175.0,
                bodyDecayMs: 11.5,
                noiseGain: 0.56,
                noiseDecayMs: 2.6,
                noiseBrightAlpha: 0.48,
                clickJacketGain: 0.0,
                baseGain: 0.86,
                durationMs: 42.0
            )
        case .clickyBlue:
            return ProfileSpec(
                startFreq: 540.0,
                endFreq: 240.0,
                bodyDecayMs: 9.5,
                noiseGain: 0.65,
                noiseDecayMs: 2.2,
                noiseBrightAlpha: 0.72,
                clickJacketGain: 0.70,
                baseGain: 0.86,
                durationMs: 40.0
            )
        }
    }

    public static func synthesizeVariations(
        profile: SwitchProfile,
        keyClass: KeySoundClass,
        phase: StrokePhase,
        count: Int = 5
    ) -> [[Float]] {
        guard count > 0 else { return [] }
        return (0..<count).map { index in
            synthesizeSingle(profile: profile, keyClass: keyClass, phase: phase, variationIndex: index)
        }
    }

    public static func synthesizeSingle(
        profile: SwitchProfile,
        keyClass: KeySoundClass,
        phase: StrokePhase,
        variationIndex: Int
    ) -> [Float] {
        let seed = makeSeed(profile: profile, keyClass: keyClass, phase: phase, variationIndex: variationIndex)
        var rng = SeededGenerator(seed: seed)

        let base = spec(for: profile)
        let (freqScale, durationScale, classGain): (Float, Float, Float) = switch keyClass {
        case .alpha:
            (1.00, 1.00, 1.00)
        case .space:
            (0.72, 1.25, 1.05)
        case .returnKey:
            (0.82, 1.15, 1.02)
        case .backspace:
            (0.84, 1.12, 1.00)
        case .modifier:
            (0.90, 1.05, 0.92)
        }

        let isUp = (phase == .up)
        let phaseFreqScale: Float = isUp ? 1.35 : 1.0
        let phaseGainScale: Float = isUp ? 0.45 : 1.0
        let phaseDecayScale: Float = isUp ? 0.68 : 1.0
        let phaseBrightAlpha: Float = isUp ? min(0.90, base.noiseBrightAlpha + 0.18) : base.noiseBrightAlpha

        // Subtle per-variation micro-variation for organic realism
        let varFreqJitter = rng.nextFloat(in: 0.96...1.04)
        let varNoiseJitter = rng.nextFloat(in: 0.90...1.10)

        let startFreq = base.startFreq * freqScale * phaseFreqScale * varFreqJitter
        let endFreq = base.endFreq * freqScale * phaseFreqScale * varFreqJitter
        let totalDurationMs = base.durationMs * durationScale * (isUp ? 0.78 : 1.0)
        let frameCount = max(64, Int((Double(totalDurationMs) / 1000.0) * sampleRate))

        var samples = [Float](repeating: 0, count: frameCount)

        let sr = Float(sampleRate)
        let bodyTau = (base.bodyDecayMs * durationScale * phaseDecayScale) / 1000.0
        let noiseTau = (base.noiseDecayMs * (isUp ? 0.85 : 1.0)) / 1000.0
        let clickTau: Float = 0.0014
        let fadeOutSamples = max(1, Int(0.001 * sampleRate)) // 1 ms fade-out tail

        var bodyPhase: Float = 0.0
        var clickPhase: Float = 0.0
        var prevRawNoise: Float = 0.0
        var lpNoise: Float = 0.0

        let clickDelaySamples = Int(0.0025 * sampleRate) // ~2.5 ms second click-jacket impulse

        for i in 0..<frameCount {
            let t = Float(i) / sr

            // Pitch-sweeping housing/keycap resonance
            let sweepProgress = 1.0 - expf(-t / (bodyTau * 0.7))
            let instFreq = startFreq + (endFreq - startFreq) * sweepProgress
            bodyPhase += (2.0 * Float.pi * instFreq) / sr
            if bodyPhase > 2.0 * Float.pi {
                bodyPhase -= 2.0 * Float.pi
            }

            let sineComp = sinf(bodyPhase)
            // Triangle harmonic blended lightly for woody/plastic keycap body
            let triComp = (2.0 / Float.pi) * asinf(sineComp)
            let bodyEnv = expf(-t / bodyTau) * min(1.0, t / 0.0004)
            let bodySample = (0.78 * sineComp + 0.22 * triComp) * bodyEnv

            // Impact transient: filtered noise burst
            let rawNoise = rng.nextFloat(in: -1.0...1.0)
            let hpNoise = rawNoise - 0.85 * prevRawNoise
            prevRawNoise = rawNoise
            lpNoise = lpNoise + phaseBrightAlpha * (hpNoise - lpNoise)
            let noiseEnv = expf(-t / noiseTau)
            let noiseSample = lpNoise * noiseEnv * base.noiseGain * varNoiseJitter

            // Click jacket for Clicky Blue down-stroke: sharp dual high-frequency impulse at ~4.2 kHz
            var clickSample: Float = 0.0
            if profile == .clickyBlue && !isUp {
                let clickFreq: Float = 4200.0 * varFreqJitter
                clickPhase += (2.0 * Float.pi * clickFreq) / sr
                if clickPhase > 2.0 * Float.pi {
                    clickPhase -= 2.0 * Float.pi
                }
                let imp1 = expf(-t / clickTau)
                var imp2: Float = 0.0
                if i >= clickDelaySamples {
                    let t2 = Float(i - clickDelaySamples) / sr
                    imp2 = 0.72 * expf(-t2 / clickTau)
                }
                clickSample = sinf(clickPhase) * (imp1 + imp2) * base.clickJacketGain
            }

            var combined = (bodySample + noiseSample + clickSample) * base.baseGain * classGain * phaseGainScale

            // Soft-clip saturation
            combined = tanhf(combined * 1.15)

            // 1 ms fade-out tail to eliminate DC clicks
            let remaining = frameCount - 1 - i
            if remaining < fadeOutSamples {
                combined *= Float(remaining) / Float(fadeOutSamples)
            }

            samples[i] = combined
        }

        // Normalize safely below 0.95 peak
        var maxAbs: Float = 0.0
        for sample in samples {
            let a = fabsf(sample)
            if a > maxAbs { maxAbs = a }
        }
        let targetPeak: Float = isUp ? 0.42 : 0.90
        if maxAbs > targetPeak && maxAbs > 0.0001 {
            let scale = targetPeak / maxAbs
            for i in samples.indices {
                samples[i] *= scale
            }
        }

        return samples
    }

    private static func makeSeed(
        profile: SwitchProfile,
        keyClass: KeySoundClass,
        phase: StrokePhase,
        variationIndex: Int
    ) -> UInt64 {
        let pIdx: UInt64 = switch profile {
        case .thockyCream: 1
        case .tactilePurple: 2
        case .clickyBlue: 3
        }
        let kIdx: UInt64 = switch keyClass {
        case .alpha: 1
        case .space: 2
        case .returnKey: 3
        case .backspace: 4
        case .modifier: 5
        }
        let phIdx: UInt64 = (phase == .down) ? 1 : 2
        return (pIdx &* 1_000_003) ^ (kIdx &* 100_003) ^ (phIdx &* 10_007) ^ UInt64(variationIndex + 17)
    }
}
