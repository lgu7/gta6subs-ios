import AVFoundation

final class AudioCapture {
    private let engine = AVAudioEngine()
    private var running = false

    var onFrames: (([Float], Int) -> Void)?
    var onReady: ((Double, Int) -> Void)?
    var onError: ((String) -> Void)?

    func start() {
        guard !running else { return }
        let session = AVAudioSession.sharedInstance()
        session.requestRecordPermission { [weak self] granted in
            guard let self else { return }
            if !granted {
                self.onError?("麦克风权限被拒绝，请到 设置 → 隐私与安全性 → 麦克风 里打开")
                return
            }
            DispatchQueue.main.async { self.startEngine() }
        }
    }

    private func startEngine() {
        guard !running else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord,
                                    mode: .measurement,
                                    options: [.duckOthers, .defaultToSpeaker, .allowBluetooth])
            try session.setActive(true)

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                onError?("麦克风不可用（格式无效）")
                return
            }
            let channels = Int(format.channelCount)
            if onReady != nil {
                onReady?(format.sampleRate, channels)
            }

            input.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in
                guard let self, let data = buffer.floatChannelData else { return }
                let frames = Int(buffer.frameLength)
                if frames <= 0 { return }
                var interleaved = [Float](repeating: 0, count: frames * channels)
                for c in 0..<channels {
                    let src = data[c]
                    for i in 0..<frames {
                        interleaved[i * channels + c] = src[i]
                    }
                }
                self.onFrames?(interleaved, frames)
            }

            engine.prepare()
            try engine.start()
            running = true
        } catch {
            onError?("音频启动失败：\(error.localizedDescription)")
        }
    }

    func stop() {
        guard running else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        running = false
        try? AVAudioSession.sharedInstance().setActive(false,
                                                       options: [.notifyOthersOnDeactivation])
    }
}
