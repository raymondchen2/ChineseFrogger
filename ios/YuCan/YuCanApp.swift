import SwiftUI
import WebKit

@main
struct YuCanApp: App {
    var body: some Scene {
        WindowGroup {
            GameView().ignoresSafeArea().statusBarHidden()
        }
    }
}

/// Shows the web game that is copied into the app when it is built.
struct GameView: UIViewRepresentable {
    func makeCoordinator() -> Bridge { Bridge() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        // Stickers are saved under this address. Changing it would erase everyone's sticker book.
        config.setURLSchemeHandler(GameFiles(), forURLScheme: "frog")
        config.userContentController.add(context.coordinator, name: "yucan")
        config.userContentController.addUserScript(
            WKUserScript(source: Bridge.script(), injectionTime: .atDocumentStart, forMainFrameOnly: true))

        let view = WKWebView(frame: .zero, configuration: config)
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.scrollView.bounces = false
        view.isOpaque = false
        view.backgroundColor = UIColor(red: 0.05, green: 0.49, blue: 0.53, alpha: 1)
        #if DEBUG
        view.isInspectable = true
        #endif
        context.coordinator.webView = view
        view.load(URLRequest(url: URL(string: "frog://game/index.html")!))
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {}
}

/// Serves the game from inside the app at a steady address, so saved stickers stay put.
final class GameFiles: NSObject, WKURLSchemeHandler {
    private let types = ["html": "text/html", "js": "text/javascript", "png": "image/png", "woff2": "font/woff2"]

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url,
              let file = Bundle.main.resourceURL?.appendingPathComponent("game/" + url.lastPathComponent),
              let data = try? Data(contentsOf: file) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let type = types[url.pathExtension] ?? "application/octet-stream"
        task.didReceive(URLResponse(url: url, mimeType: type, expectedContentLength: data.count, textEncodingName: "utf-8"))
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}
