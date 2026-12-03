import SwiftUI
import WebKit
import BoopCore

/// Builds the player for one link. The real one is a web view; tests and the DEBUG review put a stub here, so nothing
/// in a test ever reaches YouTube or Instagram.
struct TechniquePlayerFactory {
    let make: @MainActor (TechniqueVideoLink, @escaping (TechniquePlayerEvent) -> Void) -> AnyView

    static let live = TechniquePlayerFactory { link, onEvent in AnyView(TechniqueWebPlayer(link: link, onEvent: onEvent)) }
}

extension EnvironmentValues {
    @Entry var techniquePlayer: TechniquePlayerFactory = .live
}

/// The embedded player (spec 2026-11-30 §5.4): YouTube's official IFrame player, muted and inline, or Instagram's
/// post embed. A fresh, empty data store each time, so no login is carried in or kept. Every navigation goes through
/// `TechniqueWebPolicy`.
struct TechniqueWebPlayer: UIViewRepresentable {
    let link: TechniqueVideoLink
    let onEvent: (TechniquePlayerEvent) -> Void

    /// How the page names the app to YouTube: an https origin built from the bundle id (no such site is contacted).
    static var origin: String { "https://" + (Bundle.main.bundleIdentifier ?? "io.mrkuhne.boop").lowercased() }

    func makeCoordinator() -> Coordinator { Coordinator(onEvent) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []    // the tap was on our own card; YouTube starts muted
        config.websiteDataStore = .nonPersistent()
        config.userContentController.add(context.coordinator, name: "boop")
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.backgroundColor = .black
        web.scrollView.isScrollEnabled = link.provider == .instagram
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        web.loadHTMLString(link.provider == .youtube ? youtube : instagram, baseURL: URL(string: Self.origin))
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) { context.coordinator.onEvent = onEvent }

    /// Closing, replacing or removing: the sound stops and the page is let go.
    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        web.stopLoading()
        web.navigationDelegate = nil
        web.uiDelegate = nil
        web.configuration.userContentController.removeScriptMessageHandler(forName: "boop")
        web.loadHTMLString("", baseURL: nil)
    }

    private static let head = """
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="referrer" content="strict-origin-when-cross-origin">
    <style>html,body{margin:0;background:#000;height:100%}iframe{border:0;width:100%;height:100%;display:block}</style>
    <script>function say(o){window.webkit.messageHandlers.boop.postMessage(o)}</script>
    """

    private var youtube: String { """
    <!doctype html><html><head>\(Self.head)</head><body><div id="p"></div>
    <script>
    function onYouTubeIframeAPIReady(){ new YT.Player('p',{width:'100%',height:'100%',videoId:'\(link.id)',
      playerVars:{playsinline:1,mute:1,autoplay:1,rel:0,start:\(link.start ?? 0),origin:'\(Self.origin)'},
      events:{onReady:function(e){e.target.mute();e.target.playVideo();say({ready:1})},
              onError:function(e){say({error:e.data})}}}) }
    </script>
    <script src="https://www.youtube.com/iframe_api" onerror="say({offline:1})"></script></body></html>
    """ }

    private var instagram: String { """
    <!doctype html><html><head>\(Self.head)</head><body>
    <iframe src="https://www.instagram.com/\(link.kind.rawValue)/\(link.id)/embed/" allowfullscreen
      allow="autoplay; encrypted-media; fullscreen" onload="say({ready:1})"></iframe>
    <script>window.addEventListener('message',function(e){
      if(e.origin!=='https://www.instagram.com')return;
      try{var d=typeof e.data==='string'?JSON.parse(e.data):e.data;
          if(d&&d.type==='MEASURE'&&d.details&&d.details.height)say({height:d.details.height})}catch(x){} })</script>
    </body></html>
    """ }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
        var onEvent: (TechniquePlayerEvent) -> Void
        private var loadedOwnPage = false
        init(_ onEvent: @escaping (TechniquePlayerEvent) -> Void) { self.onEvent = onEvent }

        func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
            // Only our own page talks to us; the sites' frames may not.
            guard message.frameInfo.isMainFrame, let d = message.body as? [String: Any] else { return }
            if d["ready"] != nil { onEvent(.ready) }
            if let e = d["error"] as? Int { onEvent(.youTubeError(e)) }
            if let h = d["height"] as? Double { onEvent(.height(h)) }
            if d["offline"] != nil { onEvent(.offline) }
        }

        @MainActor
        func webView(_ web: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard let url = action.request.url else { return .cancel }
            let main = action.targetFrame?.isMainFrame ?? true
            let first = main && action.targetFrame != nil && !loadedOwnPage
            let decision = TechniqueWebPolicy.decide(url: url, mainFrame: main, newWindow: action.targetFrame == nil,
                                                     firstLoad: first, tapped: action.navigationType == .linkActivated)
            switch decision {
            case .allow:
                if first { loadedOwnPage = true }
                return .allow
            case .cancel: return .cancel
            case .login: onEvent(.loginBlocked); return .cancel
            case .outside(let u): onEvent(.outside(u)); return .cancel
            }
        }

        func webView(_ web: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            // WebKit blocks script-opened windows without a touch; a window opened by a tap leaves the player.
            guard let url = action.request.url else { return nil }
            switch TechniqueWebPolicy.decide(url: url, mainFrame: true, newWindow: true, firstLoad: false, tapped: true) {
            case .login: onEvent(.loginBlocked)
            case .outside(let u): onEvent(.outside(u))
            case .allow, .cancel: break
            }
            return nil
        }

        func webView(_ web: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError error: Error) {
            onEvent(Self.isOffline(error) ? .offline : .failed)
        }

        func webView(_ web: WKWebView, didFail n: WKNavigation!, withError error: Error) {
            if Self.isOffline(error) { onEvent(.offline) }
        }

        func webViewWebContentProcessDidTerminate(_ web: WKWebView) { onEvent(.failed) }

        private static func isOffline(_ error: Error) -> Bool {
            let e = error as NSError
            return e.domain == NSURLErrorDomain && [NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost,
                                                    NSURLErrorDataNotAllowed].contains(e.code)
        }
    }
}
