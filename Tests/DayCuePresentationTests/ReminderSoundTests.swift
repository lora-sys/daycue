import Foundation
import Testing
@testable import DayCuePresentation

@Suite("Reminder sound synthesis")
struct ReminderSoundTests {
    private struct WAVHeader {
        let format: Int
        let channels: Int
        let sampleRate: Int
        let byteRate: Int
        let blockAlign: Int
        let bitsPerSample: Int
        let dataSize: Int
        let totalSize: Int
    }

    private func parse(_ data: Data) -> WAVHeader? {
        guard data.count >= 44 else { return nil }
        func ascii(_ range: Range<Int>) -> String {
            String(bytes: data[range], encoding: .ascii) ?? ""
        }
        func u16(_ offset: Int) -> Int {
            Int(UInt16(data[offset])) | (Int(UInt16(data[offset + 1])) << 8)
        }
        func u32(_ offset: Int) -> Int {
            Int(UInt32(data[offset]))
                | (Int(UInt32(data[offset + 1])) << 8)
                | (Int(UInt32(data[offset + 2])) << 16)
                | (Int(UInt32(data[offset + 3])) << 24)
        }
        guard ascii(0..<4) == "RIFF",
              ascii(8..<12) == "WAVE",
              ascii(12..<16) == "fmt ",
              ascii(36..<40) == "data",
              u32(4) == data.count - 8,
              u32(16) == 16,
              u32(40) == data.count - 44 else {
            return nil
        }
        return WAVHeader(
            format: u16(20),
            channels: u16(22),
            sampleRate: u32(24),
            byteRate: u32(28),
            blockAlign: u16(32),
            bitsPerSample: u16(34),
            dataSize: u32(40),
            totalSize: data.count
        )
    }

    private func samples(_ data: Data) -> [Int16] {
        let pcm = data.dropFirst(44)
        var result: [Int16] = []
        result.reserveCapacity(pcm.count / 2)
        var index = pcm.startIndex
        while index + 1 < pcm.endIndex {
            let low = UInt16(pcm[index])
            let high = UInt16(pcm[index + 1]) << 8
            result.append(Int16(bitPattern: low | high))
            index += 2
        }
        return result
    }

    @Test("every cue produces a valid mono 16-bit 44.1kHz WAV")
    func cuesProduceValidWAV() throws {
        for cue in ReminderSoundCue.allCases {
            let data = ReminderSoundSynth.wavData(for: cue)
            let header = try #require(parse(data), "invalid WAV header for \(cue.rawValue)")
            #expect(header.format == 1)
            #expect(header.channels == 1)
            #expect(header.sampleRate == Int(ReminderSoundSynth.sampleRate))
            #expect(header.byteRate == Int(ReminderSoundSynth.sampleRate) * 2)
            #expect(header.blockAlign == 2)
            #expect(header.bitsPerSample == 16)

            let expectedFrames = Int((ReminderSoundSynth.duration(for: cue) * ReminderSoundSynth.sampleRate).rounded())
            #expect(header.dataSize == expectedFrames * 2)
            #expect(header.totalSize == 44 + header.dataSize)
            #expect(samples(data).count == expectedFrames)
        }
    }

    @Test("cues are audible, unclipped, and deterministic")
    func cuesAreAudibleAndStable() {
        for cue in ReminderSoundCue.allCases {
            let first = ReminderSoundSynth.wavData(for: cue)
            let second = ReminderSoundSynth.wavData(for: cue)
            #expect(first == second)

            let pcm = samples(first)
            let peak = pcm.reduce(0) { max($0, abs(Int($1))) }
            #expect(peak > 4_000, "cue \(cue.rawValue) is too quiet")
            #expect(peak < Int(Int16.max), "cue \(cue.rawValue) clips")

            let tailPeak = pcm.suffix(64).reduce(0) { max($0, abs(Int($1))) }
            #expect(tailPeak < peak / 8, "cue \(cue.rawValue) should fade out")
        }
    }

    @Test("cue durations match their musical phrases and differ from each other")
    func cueDurationsAndDistinctness() {
        let durations = Dictionary(uniqueKeysWithValues: ReminderSoundCue.allCases.map {
            ($0, ReminderSoundSynth.duration(for: $0))
        })
        let start = durations[.start] ?? 0
        let confirmation = durations[.confirmation] ?? 0
        let prewrap = durations[.prewrap] ?? 0
        let status = durations[.status] ?? 0
        let resume = durations[.resume] ?? 0

        #expect(start > 1.3 && start < 1.8)
        #expect(confirmation > 0.4 && confirmation < 0.7)
        #expect(prewrap > 0.9 && prewrap < 1.2)
        #expect(status > 1.0 && status < 1.3)
        #expect(resume > 0.85 && resume < 1.15)
        #expect(Set(ReminderSoundCue.allCases.map { ReminderSoundSynth.wavData(for: $0) }).count == ReminderSoundCue.allCases.count)

        #expect(ReminderSoundSynth.notes(for: .start).count == 4)
        #expect(ReminderSoundSynth.notes(for: .start).map(\.start) == [0.00, 0.10, 0.20, 0.31])
        #expect(ReminderSoundSynth.notes(for: .start).last?.frequency == 2093.00)
        #expect(ReminderSoundSynth.notes(for: .confirmation).count == 2)
    }

    @Test @MainActor func playerTracksLastCueAndReportsStart() {
        let player = ReminderSoundPlayer()
        var reported: [(ReminderSoundCue, Bool)] = []
        player.onPlayback = { cue, started in
            reported.append((cue, started))
        }
        #expect(player.lastPlayedCue == nil)

        player.play(.confirmation)
        #expect(player.lastPlayedCue == .confirmation)
        #expect(reported.count == 1)
        #expect(reported.first?.0 == .confirmation)

        player.stop()
        #expect(player.lastPlayedCue == .confirmation)
    }
}
