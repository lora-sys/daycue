import AVFoundation
import Foundation

public enum ReminderSoundCue: String, CaseIterable, Sendable {
    case start
    case prewrap
    case status
    case resume
    case confirmation
}

@MainActor
public protocol ReminderSoundPlaying: AnyObject {
    func play(_ cue: ReminderSoundCue)
    func stop()
}

public enum ReminderSoundSynth {
    struct Note: Equatable, Sendable {
        let frequency: Double
        let start: Double
        let duration: Double
        let gain: Double
    }

    public static let sampleRate: Double = 44_100

    static func notes(for cue: ReminderSoundCue) -> [Note] {
        let c6 = 1046.50
        let e6 = 1318.51
        let g6 = 1567.98
        let a5 = 880.00
        let g5 = 783.99
        let d6 = 1174.66
        let c7 = 2093.00
        switch cue {
        case .start:
            return [
                Note(frequency: c6, start: 0.00, duration: 1.05, gain: 0.90),
                Note(frequency: e6, start: 0.10, duration: 1.05, gain: 0.78),
                Note(frequency: g6, start: 0.20, duration: 1.25, gain: 0.88),
                Note(frequency: c7, start: 0.31, duration: 1.15, gain: 0.34)
            ]
        case .prewrap:
            return [
                Note(frequency: g5, start: 0.00, duration: 0.72, gain: 0.72),
                Note(frequency: d6, start: 0.11, duration: 0.88, gain: 0.60)
            ]
        case .status:
            return [
                Note(frequency: e6, start: 0.00, duration: 0.78, gain: 0.70),
                Note(frequency: c6, start: 0.13, duration: 0.95, gain: 0.66)
            ]
        case .resume:
            return [
                Note(frequency: a5, start: 0.00, duration: 0.88, gain: 0.68),
                Note(frequency: e6, start: 0.14, duration: 0.80, gain: 0.48)
            ]
        case .confirmation:
            return [
                Note(frequency: e6, start: 0.00, duration: 0.32, gain: 0.56),
                Note(frequency: g6, start: 0.07, duration: 0.42, gain: 0.50)
            ]
        }
    }

    private static func targetPeak(for cue: ReminderSoundCue) -> Double {
        switch cue {
        case .start: return 0.36
        case .prewrap: return 0.27
        case .status: return 0.30
        case .resume: return 0.26
        case .confirmation: return 0.22
        }
    }

    public static func duration(for cue: ReminderSoundCue) -> TimeInterval {
        let content = notes(for: cue).map { $0.start + $0.duration }.max() ?? 0
        return content + tailLength
    }

    private static let tailLength: TimeInterval = 0.06

    public static func wavData(for cue: ReminderSoundCue) -> Data {
        let cueNotes = notes(for: cue)
        let contentDuration = cueNotes.map { $0.start + $0.duration }.max() ?? 0
        let frameCount = max(1, Int(((contentDuration + tailLength) * sampleRate).rounded()))
        var buffer = [Double](repeating: 0, count: frameCount)

        let partials: [(ratio: Double, amplitude: Double, decayScale: Double)] = [
            (1.0, 1.0, 1.0),
            (2.0, 0.24, 0.62),
            (3.0, 0.10, 0.45),
            (4.16, 0.05, 0.34),
            (5.43, 0.025, 0.26)
        ]
        let twoPi = 2.0 * Double.pi

        for note in cueNotes {
            let startFrame = Int((note.start * sampleRate).rounded())
            let noteFrames = Int((note.duration * sampleRate).rounded())
            let decay = note.duration / 4.2
            for offset in 0..<noteFrames {
                let index = startFrame + offset
                guard index >= 0, index < frameCount else { continue }
                let t = Double(offset) / sampleRate
                let attack = min(1.0, t / 0.008)
                let release = min(1.0, (Double(noteFrames - offset) / sampleRate) / 0.09)
                var value = 0.0
                for partial in partials {
                    let envelope = exp(-t / (decay * partial.decayScale))
                    value += sin(twoPi * note.frequency * partial.ratio * t) * partial.amplitude * envelope
                }
                buffer[index] += value * attack * release * note.gain
            }
        }

        let peak = buffer.reduce(0.0) { max($0, abs($1)) }
        let scale = peak > 0 ? targetPeak(for: cue) / peak : 0
        let tailFrames = max(1, Int((tailLength * sampleRate).rounded()))
        let fadeFrames = min(tailFrames, frameCount)
        for index in 0..<frameCount {
            var sample = buffer[index] * scale
            if index >= frameCount - fadeFrames {
                let progress = Double(index - (frameCount - fadeFrames)) / Double(fadeFrames)
                sample *= max(0, 1 - progress * progress)
            }
            buffer[index] = sample
        }

        var pcm = Data(capacity: frameCount * 2)
        for sample in buffer {
            let clamped = max(-1.0, min(1.0, sample))
            let value = Int16((clamped * Double(Int16.max)).rounded())
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { pcm.append(contentsOf: $0) }
        }

        let dataSize = UInt32(pcm.count)
        var wav = Data(capacity: 44 + pcm.count)
        func appendASCII(_ text: String) {
            wav.append(contentsOf: text.utf8)
        }
        func appendUInt32(_ value: UInt32) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { wav.append(contentsOf: $0) }
        }
        func appendUInt16(_ value: UInt16) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { wav.append(contentsOf: $0) }
        }

        appendASCII("RIFF")
        appendUInt32(36 + dataSize)
        appendASCII("WAVE")
        appendASCII("fmt ")
        appendUInt32(16)
        appendUInt16(1)
        appendUInt16(1)
        appendUInt32(UInt32(sampleRate))
        appendUInt32(UInt32(sampleRate) * 2)
        appendUInt16(2)
        appendUInt16(16)
        appendASCII("data")
        appendUInt32(dataSize)
        wav.append(pcm)
        return wav
    }
}

@MainActor
public final class ReminderSoundPlayer: ReminderSoundPlaying {
    public var onPlayback: ((ReminderSoundCue, Bool) -> Void)?
    public private(set) var lastPlayedCue: ReminderSoundCue?

    private var player: AVAudioPlayer?
    private var cache: [ReminderSoundCue: Data] = [:]

    public init() {}

    public func play(_ cue: ReminderSoundCue) {
        player?.stop()
        player = nil
        let data: Data
        if let cached = cache[cue] {
            data = cached
        } else {
            let generated = ReminderSoundSynth.wavData(for: cue)
            cache[cue] = generated
            data = generated
        }
        do {
            let playback = try AVAudioPlayer(data: data)
            playback.prepareToPlay()
            let started = playback.play()
            player = playback
            lastPlayedCue = cue
            onPlayback?(cue, started)
        } catch {
            onPlayback?(cue, false)
        }
    }

    public func stop() {
        player?.stop()
        player = nil
    }
}
