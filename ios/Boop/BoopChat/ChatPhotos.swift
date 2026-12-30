import SwiftUI
import BoopCore
import BoopDesign

/// Photo sending in the chat (mezo-r36n9.313, spike approved 2026-12-09): the „+” sheet, the strip of picked photos
/// above the field, the photos in his bubble (from the server, through the chat's photo cache), and the full screen.

/// A photo picked for the next question: the prepared JPEG that goes to Boop and its picture for the strip.
struct ChatPickedPhoto: Identifiable {
    let id = UUID()
    let image: UIImage
    let jpeg: Data

    /// Prepares a picked or shot picture off the main actor (upright, 2048 px, JPEG, no metadata); nil if unreadable.
    static func prepare(_ data: Data) async -> ChatPickedPhoto? {
        let out = await Task.detached(priority: .userInitiated) { () -> (Data, UIImage)? in
            guard let jpeg = ChatPhotoPrep.jpeg(data),
                  let thumb = UIImage(data: jpeg)?.preparingThumbnail(of: CGSize(width: 256, height: 256)) else { return nil }
            return (jpeg, thumb)
        }.value
        return out.map { ChatPickedPhoto(image: $0.1, jpeg: $0.0) }
    }
}

/// The photos of one sent question, read through the chat's cache (on the phone first, else from the server).
struct ChatBubblePhotos: View {
    let ids: [String]
    let cache: ChatPhotoCache
    let onOpen: ([UIImage], Int) -> Void
    @State private var images: [String: UIImage] = [:]

    var body: some View {
        PChatPhotoGrid(photos: ids.map { images[$0] }, onOpen: open)
        .task(id: ids) {
            for id in ids where images[id] == nil {
                guard let data = try? await cache.load(id) else { continue }
                let image = await Task.detached(priority: .userInitiated) { UIImage(data: data) }.value
                if let image { images[id] = image }
            }
        }
    }

    private func open(_ i: Int) {
        let shown = ids.compactMap { images[$0] }
        if let at = shown.firstIndex(where: { $0 === images[ids[i]] }) { onOpen(shown, at) }
    }
}

/// One photo full screen on black: pinch to zoom, swipe between photos, *Kész* to close.
struct ChatPhotoViewer: View {
    let photos: [UIImage]
    @State var index: Int
    let onClose: () -> Void

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()
            TabView(selection: $index.haptic()) {
                ForEach(Array(photos.enumerated()), id: \.offset) { i, photo in
                    ZoomablePhoto(image: photo).tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: photos.count > 1 ? .always : .never))
            HStack {
                if photos.count > 1 {
                    Text("\(index + 1) / \(photos.count)").font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.8))
                }
                Spacer()
                Button(action: onClose) {
                    Text("Kész").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 16).frame(minHeight: 44).background(Capsule().fill(.white.opacity(0.18)))
                }
                .buttonStyle(PCPlain())
            }
            .padding(.horizontal, 18).padding(.top, 8)
        }
    }
}

private struct ZoomablePhoto: View {
    let image: UIImage
    @State private var scale: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1

    var body: some View {
        Image(uiImage: image).resizable().scaledToFit()
            .scaleEffect(min(4, max(1, scale * pinch)))
            .gesture(MagnifyGesture().updating($pinch) { v, s, _ in s = v.magnification }
                .onEnded { v in scale = min(4, max(1, scale * v.magnification)) })
            .onTapGesture(count: 2) { PCHaptics.play(.tap); withAnimation(.spring) { scale = scale > 1 ? 1 : 2 } }
            .accessibilityLabel("Kép")
    }
}

#if DEBUG
/// Invented sample photos for the simulator: drawn food on a warm plate, and a screenshot-like card.
enum ChatPhotoSamples {
    @MainActor static var all: [UIImage] { [plate("food-kasa", .orange), plate("food-ital", .teal), screenshot] }

    @MainActor static func plate(_ art: String, _ hue: Color) -> UIImage {
        let view = ZStack {
            LinearGradient(colors: [hue.opacity(0.55), .brown.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(.white.opacity(0.85)).padding(60)
            Image(art).resizable().scaledToFit().padding(120)
        }
        .frame(width: 600, height: 600)
        return ImageRenderer(content: view).uiImage ?? UIImage()
    }

    @MainActor static var screenshot: UIImage {
        let view = VStack(alignment: .leading, spacing: 14) {
            Text("Push nap A").font(.system(size: 34, weight: .bold))
            ForEach(["Fekvenyomás 4×6", "Vállból nyomás 3×8", "Tárogatás 3×12", "Tricepsz letolás 3×12", "Oldalemelés 3×15"], id: \.self) {
                Text($0).font(.system(size: 26)).padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 12).fill(.gray.opacity(0.15)))
            }
            Spacer()
        }
        .padding(40).frame(width: 600, height: 1000).background(.white).foregroundStyle(.black)
        return ImageRenderer(content: view).uiImage ?? UIImage()
    }
}
#endif
