import AVFoundation

/// Soft toy-keyboard sounds while Bluey types: a little pitched "bip" per letter (notes from a pentatonic scale,
/// so any run of letters sounds pleasant), a lower "tock" for spaces, and a two-note "ding" for Return. All
/// synthesized here, quiet, and silent when Typing Sounds is turned off in the menu.
@MainActor
final class TypingSounds {
    static let shared = TypingSounds()

    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayer = 0

    private lazy var letters: [AVAudioPCMBuffer] =
        [1046.5, 1174.7, 1318.5, 1568.0, 1760.0].map { blip($0, length: 0.075, bend: 0.93) }
    private lazy var space = blip(587.3, length: 0.06, bend: 0.85, volume: 0.55)
    private lazy var enter = chime([1318.5, 1975.5])

    /// Plays the sound for one typed character.
    func key(_ character: String) {
        guard Settings.shared.typingSounds, ready() else { return }
        let buffer: AVAudioPCMBuffer
        switch character {
        case " ", "\t": buffer = space
        case "\n", "\r": buffer = enter
        default: buffer = letters.randomElement()!
        }
        // A few players take turns, so quick keystrokes overlap instead of cutting each other off.
        let player = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
    }

    /// Starts the audio engine on first use (and again if the output device changed and stopped it).
    private func ready() -> Bool {
        if players.isEmpty {
            for _ in 0..<4 {
                let player = AVAudioPlayerNode()
                engine.attach(player)
                engine.connect(player, to: engine.mainMixerNode, format: format)
                players.append(player)
            }
            engine.mainMixerNode.outputVolume = 0.35
        }
        if !engine.isRunning {
            do { try engine.start() } catch { return false }
            players.forEach { $0.play() }
        }
        return true
    }

    /// A short "bip": quick attack, soft decay, a slight downward pitch bend and a gentle overtone (toy-like).
    private func blip(_ frequency: Double, length: Double, bend: Double, volume: Float = 1) -> AVAudioPCMBuffer {
        let rate = format.sampleRate
        let count = AVAudioFrameCount(rate * length)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count)!
        buffer.frameLength = count
        let samples = buffer.floatChannelData![0]
        var phase = 0.0
        for i in 0..<Int(count) {
            let t = Double(i) / Double(count)
            phase += 2 * .pi * frequency * (1 - (1 - bend) * t) / rate
            let attack = min(1, Double(i) / (rate * 0.004))
            let envelope = attack * pow(1 - t, 3)
            samples[i] = Float((sin(phase) + 0.25 * sin(2 * phase)) * envelope * 0.45) * volume
        }
        return buffer
    }

    /// Notes played one after another, for the Return "ding".
    private func chime(_ notes: [Double]) -> AVAudioPCMBuffer {
        let parts = notes.map { blip($0, length: 0.11, bend: 0.98) }
        let total = parts.reduce(0) { $0 + $1.frameLength }
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: total)!
        buffer.frameLength = total
        var offset = 0
        for part in parts {
            let n = Int(part.frameLength)
            buffer.floatChannelData![0].advanced(by: offset).update(from: part.floatChannelData![0], count: n)
            offset += n
        }
        return buffer
    }
}
