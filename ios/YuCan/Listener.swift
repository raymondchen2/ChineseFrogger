import AVFoundation
import Speech

/// Listens for one short phrase at a time, and reports it with the same event names a browser uses.
final class Listener {
    var emit: (Int, String, [String: Any]) -> Void = { _, _, _ in }

    private var id = 0
    private var recognizer: SFSpeechRecognizer?
    /// Languages where recognition on the device failed, so Apple's servers are used until the app restarts.
    private var needsServer: Set<String> = []
    private var onDevice = false
    private var language = ""
    private var engine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var quietTimer: Timer?
    private var heardSound = false
    private var heardWords = false

    /// One audio setup for both talking and listening, so the two never fight over the speaker.
    static func prepareAudio() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try? session.setActive(true)
    }

    func start(id: Int, language: String, hints: [String]) {
        finish(error: "aborted")
        self.id = id
        SFSpeechRecognizer.requestAuthorization { status in
            DispatchQueue.main.async {
                guard self.id == id else { return }
                guard status == .authorized else { return self.finish(error: "service-not-allowed") }
                AVAudioApplication.requestRecordPermission { allowed in
                    DispatchQueue.main.async {
                        guard self.id == id else { return }
                        if allowed { self.open(language: language, hints: hints) } else { self.finish(error: "not-allowed") }
                    }
                }
            }
        }
    }

    func abort(id: Int) {
        if id == self.id { finish(error: "aborted") }
    }

    private func open(language: String, hints: [String]) {
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language)) else {
            return finish(error: "language-not-supported")
        }
        guard recognizer.isAvailable else { return finish(error: "network") }
        self.recognizer = recognizer
        Listener.prepareAudio()

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.contextualStrings = hints
        // Keep voices on the device whenever it can recognise this language by itself.
        self.language = language
        onDevice = recognizer.supportsOnDeviceRecognition && !needsServer.contains(language)
        request.requiresOnDeviceRecognition = onDevice
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { return finish(error: "audio-capture") }

        let session = id
        heardSound = false
        heardWords = false
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            request.append(buffer)
            if Listener.level(of: buffer) > 0.015 {
                DispatchQueue.main.async { self?.noticeSound(session) }
            }
        }
        engine.prepare()
        do { try engine.start() } catch {
            input.removeTap(onBus: 0)
            return finish(error: "audio-capture")
        }
        self.engine = engine
        self.request = request
        emit(session, "start", ["where": onDevice ? "device" : "server"])
        emit(session, "audiostart", [:])
        waitForQuiet(seconds: 10)

        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            DispatchQueue.main.async { self?.received(result, error, session) }
        }
    }

    private func received(_ result: SFSpeechRecognitionResult?, _ error: Error?, _ session: Int) {
        guard session == id else { return }
        if let result {
            let texts = result.transcriptions.map(\.formattedString).filter { !$0.isEmpty }
            if !texts.isEmpty {
                heardWords = true
                noticeSound(session)
                emit(session, "result", ["texts": texts, "final": result.isFinal])
                guard session == id else { return }
            }
            if result.isFinal { return finish(error: heardWords ? nil : "no-speech") }
            if !texts.isEmpty { waitForQuiet(seconds: 1.1) }
        }
        if let error {
            // Silence is reported as an error too; only a lost connection is worth telling the player about.
            let code = (error as NSError).code
            let offline = (error as NSError).domain == NSURLErrorDomain
            // 1110 and 203 mean nothing was said. Anything else means the device can't do it alone after all.
            if onDevice, !heardWords, code != 1110, code != 203 { needsServer.insert(language) }
            finish(error: heardWords ? nil : offline ? "network" : "no-speech")
        }
    }

    private func noticeSound(_ session: Int) {
        guard session == id, !heardSound else { return }
        heardSound = true
        emit(session, "soundstart", [:])
    }

    /// Ends the phrase once nothing new has been heard for a moment.
    private func waitForQuiet(seconds: TimeInterval) {
        quietTimer?.invalidate()
        let session = id
        quietTimer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            guard let self, self.id == session else { return }
            self.stopEngine()
            self.request?.endAudio()
            // The final answer normally follows at once. Don't wait forever for it.
            self.quietTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: false) { [weak self] _ in
                guard let self, self.id == session else { return }
                self.finish(error: self.heardWords ? nil : "no-speech")
            }
        }
    }

    private func stopEngine() {
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
    }

    private func finish(error: String?) {
        guard id != 0 else { return }
        let session = id
        id = 0
        quietTimer?.invalidate()
        stopEngine()
        task?.cancel()
        task = nil
        request = nil
        if let error { emit(session, "error", ["error": error]) }
        emit(session, "end", [:])
    }

    private static func level(of buffer: AVAudioPCMBuffer) -> Float {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return 0 }
        var sum: Float = 0
        for i in 0..<Int(buffer.frameLength) { sum += samples[i] * samples[i] }
        return (sum / Float(buffer.frameLength)).squareRoot()
    }
}
