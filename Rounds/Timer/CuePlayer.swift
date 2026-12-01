import AVFoundation

/// Short synthesized beeps (no audio assets). Category `.playback` so they play with the
/// silent switch on; `.mixWithOthers` so music keeps playing.
/// All audio work runs on a private serial queue: AVAudioSession calls can block, and on the
/// main thread they freeze the UI (Xcode's "AVAudioSession Hang Risk").
final class CuePlayer: @unchecked Sendable { // state is only touched on `queue`
    static let shared = CuePlayer()

    enum Cue {
        case tick, go, end

        var frequency: Double { self == .tick ? 660 : 880 }
        var duration: Double {
            switch self {
            case .tick: 0.15
            case .go: 0.4
            case .end: 1.2
            }
        }
    }

    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private let queue = DispatchQueue(label: "com.k0w4.Rounds.cues", qos: .userInteractive)

    private init() {
        engine.attach(node)
        try? engine.connectNode(node, to: engine.mainMixerNode, format: format) // beeps are best-effort
    }

    func activate() { queue.async { self.activateNow() } }

    func deactivate() { queue.async { self.deactivateNow() } }

    func play(_ cue: Cue) { queue.async { self.playNow(cue) } }

    private func activateNow() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, options: [.mixWithOthers])
        try? session.setActive(true)
        try? engine.start()
    }

    private func deactivateNow() {
        node.stop()
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func playNow(_ cue: Cue) {
        if !engine.isRunning { activateNow() } // restarts after interruptions (calls, Siri)
        let frameCount = AVAudioFrameCount(cue.duration * format.sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return }
        buffer.frameLength = frameCount
        let samples = buffer.floatChannelData![0]
        for i in 0..<Int(frameCount) {
            let t = Double(i) / format.sampleRate
            let fadeOut = min(1, (cue.duration - t) * 20) // 50 ms fade avoids a click at the end
            samples[i] = Float(sin(2 * .pi * cue.frequency * t) * 0.6 * fadeOut)
        }
        node.scheduleBuffer(buffer)
        try? node.playAudio()
    }
}
