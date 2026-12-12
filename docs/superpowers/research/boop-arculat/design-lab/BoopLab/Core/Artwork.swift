import AVFoundation
import SwiftUI

// Generated artwork in the form the prototypes use it.
// Stills are one-channel "ink maps" (ink light on black): the brightness becomes transparency and the shape is filled
// with any colour, so the same file is graphite on a light page, chalk on a dark page, or a signal colour.
// Clips are silent and paper-free: dark ink on white for a multiply blend, light ink on black for a screen blend.

enum InkStore {
    private static var cache: [String: UIImage] = [:]
    static func image(_ name: String) -> UIImage? {
        if let hit = cache[name] { return hit }
        guard let path = Bundle.main.path(forResource: name, ofType: "heic"), let image = UIImage(contentsOfFile: path) else { return nil }
        cache[name] = image
        return image
    }
    /// Width / height of the source, for layout.
    static func aspect(_ name: String) -> CGFloat {
        guard let size = image(name)?.size, size.height > 0 else { return 1 }
        return size.width / size.height
    }
}

/// A generated still drawn in the page's ink. Decorative: hidden from VoiceOver.
struct InkArt: View {
    let name: String
    /// nil = the palette's ink.
    var color: Color? = nil
    var fill = true
    var opacity: Double = 1
    var alignment: Alignment = .center
    @Environment(\.pal) private var pal

    var body: some View {
        if let image = InkStore.image(name) {
            Rectangle()
                .fill((color ?? pal.ink).opacity(opacity))
                .mask(alignment: alignment) {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: fill ? .fill : .fit)
                        .luminanceToAlpha()
                }
                .clipped()
                .accessibilityHidden(true)
        }
    }
}

/// The paper's grain, tiled very faintly over a ground.
struct PaperGrain: View {
    var strength: Double = 0.05
    @Environment(\.pal) private var pal
    var body: some View {
        if let image = InkStore.image("tex-paper") {
            Rectangle()
                .fill(pal.ink.opacity(strength))
                .mask { Image(uiImage: image).resizable(resizingMode: .tile).luminanceToAlpha() }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// One of the three clips: "origin", "ignition", "completion". Plays once (or loops) and holds its last frame.
/// With Reduce Motion it shows the last frame only.
struct InkMotion: View {
    let name: String
    var loop = false
    var fill = false
    var onEnd: (() -> Void)? = nil
    @Environment(\.pal) private var pal
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let url = Bundle.main.url(forResource: "motion-\(name)-\(pal.isDark ? "dark" : "light")", withExtension: "mp4") {
            ClipPlayer(url: url, loop: loop, fill: fill, still: reduceMotion, dark: pal.isDark, onEnd: onEnd)
                .id(url)
                .accessibilityHidden(true)
        }
    }
}

private struct ClipPlayer: UIViewRepresentable {
    let url: URL
    let loop: Bool
    let fill: Bool
    let still: Bool
    let dark: Bool
    let onEnd: (() -> Void)?

    func makeUIView(context: Context) -> ClipView {
        let view = ClipView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        view.playerLayer.videoGravity = fill ? .resizeAspectFill : .resizeAspect
        // The clip has no transparency of its own; the blend makes its ground disappear into the page.
        view.layer.compositingFilter = dark ? "screenBlendMode" : "multiplyBlendMode"
        view.start(url: url, loop: loop, still: still, onEnd: onEnd)
        return view
    }
    func updateUIView(_ view: ClipView, context: Context) {}
    static func dismantleUIView(_ view: ClipView, coordinator: ()) { view.stop() }
}

final class ClipView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    private var player: AVPlayer?
    private var observer: NSObjectProtocol?

    func start(url: URL, loop: Bool, still: Bool, onEnd: (() -> Void)?) {
        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        player.isMuted = true
        player.actionAtItemEnd = .pause
        player.allowsExternalPlayback = false
        playerLayer.player = player
        self.player = player
        if still {
            let end = CMTime(seconds: 4.9, preferredTimescale: 600)
            player.seek(to: end, toleranceBefore: .zero, toleranceAfter: .zero)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { onEnd?() }
            return
        }
        observer = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak player] _ in
            if loop {
                player?.seek(to: .zero)
                player?.play()
            } else {
                onEnd?()
            }
        }
        player.play()
    }

    func stop() {
        player?.pause()
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        player = nil
    }
}
