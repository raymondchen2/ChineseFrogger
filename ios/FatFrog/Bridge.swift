import AVFoundation
import WebKit

/// Connects the game's JavaScript to the iPhone's own mic, speech recognition and voices.
/// The page sees the standard SpeechRecognition and speechSynthesis names, so the game code is the same as on the web.
final class Bridge: NSObject, WKScriptMessageHandler, AVSpeechSynthesizerDelegate {
    weak var webView: WKWebView?
    private let listener = Listener()
    private let synthesizer = AVSpeechSynthesizer()
    private var speaking: [ObjectIdentifier: Int] = [:]

    override init() {
        super.init()
        synthesizer.delegate = self
        listener.emit = { [weak self] id, name, detail in self?.send(id, name, detail) }
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let command = body["cmd"] as? String else { return }
        let id = body["id"] as? Int ?? 0
        switch command {
        case "listen":
            synthesizer.stopSpeaking(at: .immediate)
            listener.start(id: id, language: body["lang"] as? String ?? "zh-HK", hints: body["hints"] as? [String] ?? [])
        case "abort":
            listener.abort(id: id)
        case "speak":
            speak(id: id, text: body["text"] as? String ?? "", voice: body["voice"] as? String ?? "", rate: body["rate"] as? Double ?? 1)
        case "hush":
            synthesizer.stopSpeaking(at: .immediate)
        default:
            break
        }
    }

    private func speak(id: Int, text: String, voice: String, rate: Double) {
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return send(id, "end", [:]) }
        Listener.prepareAudio()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(identifier: voice)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * Float(rate)
        speaking[ObjectIdentifier(utterance)] = id
        synthesizer.speak(utterance)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) { finished(utterance) }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) { finished(utterance) }

    private func finished(_ utterance: AVSpeechUtterance) {
        let key = ObjectIdentifier(utterance)
        DispatchQueue.main.async {
            if let id = self.speaking.removeValue(forKey: key) { self.send(id, "end", [:]) }
        }
    }

    private func send(_ id: Int, _ name: String, _ detail: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: [id, name, detail]),
              let json = String(data: data, encoding: .utf8) else { return }
        webView?.evaluateJavaScript("FrogNative.emit(...\(json))")
    }

    static func script() -> String {
        let voices = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("zh") || $0.language.hasPrefix("yue") }
            .sorted { $0.quality.rawValue > $1.quality.rawValue }
            .map { ["name": $0.name, "lang": $0.language, "id": $0.identifier] }
        let data = (try? JSONSerialization.data(withJSONObject: voices)) ?? Data("[]".utf8)
        let list = String(data: data, encoding: .utf8) ?? "[]"
        guard let url = Bundle.main.url(forResource: "shim", withExtension: "js"),
              let shim = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        return "window.FROG_VOICES=\(list);\n" + shim
    }
}
