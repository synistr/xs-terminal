import AVFoundation

/// Keeps the app running behind other apps while a program is at work: iOS would freeze it, and the
/// program with it as soon as its output fills up. Playing silence is what iOS allows.
@MainActor
final class BackgroundKeeper {
    private var player: AVAudioPlayer?
    private var timer: Timer?

    func start(while isBusy: @escaping @MainActor () -> Bool) {
        guard player == nil, isBusy() else { return }
        let audio = AVAudioSession.sharedInstance()
        try? audio.setCategory(.playback, options: .mixWithOthers)
        try? audio.setActive(true)
        player = try? AVAudioPlayer(data: Self.silence)
        player?.numberOfLoops = -1
        player?.play()
        timer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { if !isBusy() { self?.stop() } }
        }
    }

    func stop() {
        guard player != nil else { return }
        timer?.invalidate()
        timer = nil
        player?.stop()
        player = nil
        try? AVAudioSession.sharedInstance().setActive(false)
    }

    /// One second of silence as a WAV file.
    private static let silence: Data = {
        func bytes<T: FixedWidthInteger>(_ value: T) -> Data { withUnsafeBytes(of: value.littleEndian) { Data($0) } }
        let size: UInt32 = 16000
        var wav = Data("RIFF".utf8) + bytes(36 + size) + Data("WAVEfmt ".utf8)
        wav += bytes(UInt32(16)) + bytes(UInt16(1)) + bytes(UInt16(1)) + bytes(UInt32(8000)) + bytes(UInt32(16000))
        wav += bytes(UInt16(2)) + bytes(UInt16(16)) + Data("data".utf8) + bytes(size)
        return wav + Data(count: Int(size))
    }()
}
