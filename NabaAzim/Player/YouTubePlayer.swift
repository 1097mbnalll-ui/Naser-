import SwiftUI
import WebKit

/// Plays recitations that exist only on YouTube, through YouTube's official IFrame player
/// inside one long-lived web view. PlayerService drives it and mirrors its state, so the
/// transport controls, the scrubber, chapters, the sleep timer and «وردي اليوم» work the same way.
///
/// YouTube's terms require the player to stay visible while it plays, so it is shown on
/// «يُشغَّل الآن» (large or compact) and pauses when that screen closes.
@MainActor
final class YouTubePlayer {
    /// The page's origin. YouTube refuses embeds that arrive without a referring site
    /// («خطأ في إعداد المشغل»), so the page is given the app's public web address.
    static let origin = URL(string: "https://1097mbnalll-ui.github.io/")!

    let webView: WKWebView
    var onTime: ((Double, Double) -> Void)?
    /// YouTube states: -1 unstarted, 0 ended, 1 playing, 2 paused, 3 buffering, 5 cued.
    var onState: ((Int) -> Void)?
    var onError: ((Int) -> Void)?

    private let bridge: Bridge
    private var loaded = false

    init() {
        let bridge = Bridge()
        self.bridge = bridge
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.allowsPictureInPictureMediaPlayback = true
        config.userContentController.add(bridge, name: "yt")
        webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 180), configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        bridge.owner = self
    }

    func load(id: String, start: Double, autoplay: Bool) {
        let call = "load(\(Self.js(id)),\(Int(max(0, start))),\(autoplay))"
        if loaded {
            webView.evaluateJavaScript(call)
        } else {
            loaded = true
            webView.loadHTMLString(Self.page(first: call), baseURL: Self.origin)
        }
    }

    func play() { run("P&&P.playVideo()") }
    func pause() { run("P&&P.pauseVideo()") }
    func stop() { run("P&&P.stopVideo()") }
    func seek(to seconds: Double) { run("P&&P.seekTo(\(max(0, seconds)),true)") }
    func setRate(_ rate: Float) { run("P&&P.setPlaybackRate(\(rate))") }

    private func run(_ js: String) {
        guard loaded else { return }
        webView.evaluateJavaScript(js)
    }

    fileprivate func receive(_ body: Any) {
        guard let m = body as? [String: Any], let e = m["e"] as? String else { return }
        switch e {
        case "time":
            let t = (m["t"] as? NSNumber)?.doubleValue ?? 0
            let d = (m["d"] as? NSNumber)?.doubleValue ?? 0
            onTime?(t, d)
        case "state":
            onState?((m["s"] as? NSNumber)?.intValue ?? -1)
        case "error":
            onError?((m["c"] as? NSNumber)?.intValue ?? 0)
        default:
            break
        }
    }

    private static func js(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    private static func page(first call: String) -> String {
        """
        <!doctype html><html><head><meta charset="utf-8">
        <meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1">
        <style>html,body{margin:0;height:100%;background:#000;overflow:hidden}#p{position:absolute;inset:0;width:100%;height:100%}</style>
        </head><body><div id="p"></div>
        <script>
        var P=null,ready=false,pending=null;
        function post(m){try{window.webkit.messageHandlers.yt.postMessage(m)}catch(e){}}
        function load(id,t,a){
          if(!ready){pending=[id,t,a];return}
          if(P){ if(a){P.loadVideoById({videoId:id,startSeconds:t})}else{P.cueVideoById({videoId:id,startSeconds:t})} return }
          P=new YT.Player('p',{videoId:id,
            playerVars:{start:t,autoplay:a?1:0,playsinline:1,rel:0,fs:1,origin:location.origin},
            events:{
              onReady:function(){ if(a){P.playVideo()} },
              onStateChange:function(ev){post({e:'state',s:ev.data})},
              onError:function(ev){post({e:'error',c:ev.data})}
            }});
        }
        function onYouTubeIframeAPIReady(){ready=true; if(pending){var p=pending;pending=null;load(p[0],p[1],p[2])}}
        setInterval(function(){ if(P&&P.getCurrentTime){post({e:'time',t:P.getCurrentTime()||0,d:P.getDuration()||0})} },500);
        \(call);
        </script>
        <script src="https://www.youtube.com/iframe_api"></script>
        </body></html>
        """
    }
}

/// Receives the page's messages. Kept apart so the web view does not hold the player strongly.
@MainActor
private final class Bridge: NSObject, WKScriptMessageHandler {
    weak var owner: YouTubePlayer?

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        owner?.receive(message.body)
    }
}

/// Puts the shared YouTube web view on screen.
struct YouTubeSurface: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> UIView {
        let host = UIView()
        host.backgroundColor = .black
        attach(to: host)
        return host
    }

    func updateUIView(_ host: UIView, context: Context) {
        if webView.superview !== host { attach(to: host) }
    }

    private func attach(to host: UIView) {
        webView.removeFromSuperview()
        webView.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            webView.topAnchor.constraint(equalTo: host.topAnchor),
            webView.bottomAnchor.constraint(equalTo: host.bottomAnchor),
        ])
    }
}
