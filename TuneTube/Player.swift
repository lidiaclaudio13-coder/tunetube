import SwiftUI
import WebKit

/// Player basato sull'IFrame Player ufficiale YouTube, sempre visibile.
/// Limiti noti e accettati: niente riproduzione in background o a schermo
/// spento su iPhone, niente download. E' il comportamento imposto da YouTube.
@MainActor
final class PlayerController: ObservableObject {
    @Published var current: Track?
    @Published var queue: [Track] = []
    @Published var isPlaying = false
    @Published var showNowPlaying = false

    private(set) var currentIndex = 0
    weak var webView: WKWebView?

    var hasNext: Bool { currentIndex + 1 < queue.count }
    var hasPrevious: Bool { currentIndex > 0 }

    func play(_ track: Track, in tracks: [Track], library: LibraryStore) {
        queue = tracks
        currentIndex = tracks.firstIndex { $0.videoId == track.videoId } ?? 0
        current = track
        isPlaying = true
        library.addRecent(track)
        loadCurrent(autoplay: true)
    }

    func enqueue(_ track: Track) {
        if current == nil {
            queue = [track]
            currentIndex = 0
            current = track
            loadCurrent(autoplay: false)
        } else if !queue.contains(where: { $0.videoId == track.videoId }) {
            queue.append(track)
        }
    }

    func next(library: LibraryStore) {
        guard hasNext else { isPlaying = false; return }
        currentIndex += 1
        current = queue[currentIndex]
        isPlaying = true
        if let current { library.addRecent(current) }
        loadCurrent(autoplay: true)
    }

    func previous(library: LibraryStore) {
        guard hasPrevious else { return }
        currentIndex -= 1
        current = queue[currentIndex]
        isPlaying = true
        if let current { library.addRecent(current) }
        loadCurrent(autoplay: true)
    }

    func togglePlayPause() {
        let js = isPlaying ? "player.pauseVideo();" : "player.playVideo();"
        webView?.evaluateJavaScript(js)
        isPlaying.toggle()
    }

    func handleStateChange(_ state: Int, library: LibraryStore) {
        // Stati IFrame API: -1 non iniziato, 0 finito, 1 in riproduzione,
        // 2 in pausa, 3 buffering, 5 in coda.
        switch state {
        case 0: next(library: library)
        case 1: isPlaying = true
        case 2: isPlaying = false
        default: break
        }
    }

    private func loadCurrent(autoplay: Bool) {
        guard let current, let webView else { return }
        webView.loadHTMLString(
            Self.html(videoId: current.videoId, autoplay: autoplay),
            baseURL: URL(string: "https://www.youtube.com")
        )
    }

    /// Chiamata dalla view quando la WKWebView e' pronta e c'e' gia' un brano.
    func attach(_ webView: WKWebView) {
        self.webView = webView
        if current != nil { loadCurrent(autoplay: isPlaying) }
    }

    static func html(videoId: String, autoplay: Bool) -> String {
        """
        <!DOCTYPE html>
        <html>
        <head>
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>
          html, body { margin:0; padding:0; background:#000; height:100%; }
          #player { width:100%; height:100%; }
        </style>
        </head>
        <body>
        <div id="player"></div>
        <script src="https://www.youtube.com/iframe_api"></script>
        <script>
          var player;
          function onYouTubeIframeAPIReady() {
            player = new YT.Player('player', {
              videoId: '\(videoId)',
              playerVars: { autoplay: \(autoplay ? 1 : 0), playsinline: 1, rel: 0, origin: 'https://www.youtube.com', widget_referrer: 'https://www.youtube.com' },
              events: {
                onStateChange: function(e) {
                  window.webkit.messageHandlers.state.postMessage(e.data);
                }
              }
            });
          }
        </script>
        </body>
        </html>
        """
    }
}

struct YouTubePlayerView: View {
    @EnvironmentObject var player: PlayerController
    @EnvironmentObject var library: LibraryStore

    var body: some View {
        WebViewRepresentable(player: player, library: library)
            .background(Color.black)
    }
}

private struct WebViewRepresentable {
    let player: PlayerController
    let library: LibraryStore

    final class Coordinator: NSObject, WKScriptMessageHandler {
        let player: PlayerController
        let library: LibraryStore

        init(player: PlayerController, library: LibraryStore) {
            self.player = player
            self.library = library
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard let state = message.body as? Int else { return }
            Task { @MainActor in
                player.handleStateChange(state, library: library)
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(player: player, library: library)
    }

    func makeWebView(coordinator: Coordinator) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(coordinator, name: "state")
        #if os(iOS)
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        #endif
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Safari/605.1.15"
        #if os(iOS)
        webView.scrollView.isScrollEnabled = false
        #endif
        Task { @MainActor in player.attach(webView) }
        return webView
    }
}

#if os(iOS)
extension WebViewRepresentable: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView {
        makeWebView(coordinator: context.coordinator)
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
#else
extension WebViewRepresentable: NSViewRepresentable {
    func makeNSView(context: Context) -> WKWebView {
        makeWebView(coordinator: context.coordinator)
    }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
#endif
