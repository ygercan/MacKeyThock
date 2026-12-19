import AVFoundation
import Foundation
import MacKeyThockCore

/// Thin AVFoundation wrapper converting pure-Swift `SwitchWaveformGenerator` samples into `AVAudioPCMBuffer`.
enum SwitchSynthesizer {
    static let sampleRate: Double = SwitchWaveformGenerator.sampleRate
    static let audioFormat: AVAudioFormat = AVAudioFormat(
        standardFormatWithSampleRate: sampleRate,
        channels: 1
    )!

    static func synthesizeVariations(
        profile: SwitchProfile,
        keyClass: KeySoundClass,
        phase: StrokePhase,
        count: Int = 5
    ) -> [AVAudioPCMBuffer] {
        SwitchWaveformGenerator
            .synthesizeVariations(profile: profile, keyClass: keyClass, phase: phase, count: count)
            .compactMap { makeBuffer(from: $0) }
    }

    private static func makeBuffer(from samples: [Float]) -> AVAudioPCMBuffer? {
        guard !samples.isEmpty else { return nil }
        let frameCount = AVAudioFrameCount(samples.count)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: audioFormat, frameCapacity: frameCount),
              let dst = buffer.floatChannelData?[0] else {
            return nil
        }
        buffer.frameLength = frameCount
        samples.withUnsafeBufferPointer { src in
            guard let base = src.baseAddress else { return }
            dst.update(from: base, count: samples.count)
        }
        return buffer
    }
}
