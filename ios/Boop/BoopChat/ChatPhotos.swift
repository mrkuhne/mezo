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

/// „+” → what to send: Fotó (camera) · Galéria · Étel rögzítése. Drawn icons, no subtitles (owner, round 3).
struct ChatAttachSheet: View {
    /// nil where the phone has no camera (the row is not shown).
    let onCamera: (() -> Void)?
    let onGallery: () -> Void
    var onFile: () -> Void = {}
    let onMeal: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Mit küldenél?").font(.headline).foregroundStyle(VK.ink).padding(.horizontal, 8).padding(.bottom, 6)
                .accessibilityAddTraits(.isHeader)
            if let onCamera { row("kaja-ikon-photo", "Fotó", onCamera) }
            row("kaja-ikon-gallery", "Galéria", onGallery)
            row("kaja-ikon-file", "Fájl", onFile)
            row("kaja-meal-main", "Étel rögzítése", onMeal)
        }
        .padding(.horizontal, 16).padding(.top, 22).padding(.bottom, 8)
        .vkSheetStyle([.height(370)])
    }

    private func row(_ icon: String, _ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(icon).resizable().scaledToFit().frame(width: 40, height: 40).accessibilityHidden(true)
                Text(title).font(.body.weight(.medium)).foregroundStyle(VK.ink)
                Spacer()
            }
            .padding(.horizontal, 12).frame(minHeight: 60)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.track))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The picked photos above the field (at most four), each with its own remove button.
struct ChatPhotoStrip: View {
    let photos: [UIImage]
    let onRemove: (Int) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Array(photos.enumerated()), id: \.offset) { i, photo in
                    Image(uiImage: photo).resizable().scaledToFill()
                        .frame(width: 64, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(alignment: .topTrailing) {
                            Button { onRemove(i) } label: {
                                Image(systemName: "xmark").font(.caption2.weight(.bold)).foregroundStyle(.white)
                                    .frame(width: 22, height: 22).background(Circle().fill(.black.opacity(0.6)))
                                    .frame(width: 44, height: 44).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .offset(x: 14, y: -14)
                            .accessibilityLabel("Kép eltávolítása, \(i + 1). a \(photos.count)-ból")
                        }
                        .accessibilityLabel("Csatolt kép, \(i + 1). a \(photos.count)-ból")
                }
            }
            .padding(.top, 12).padding(.trailing, 14)
        }
    }
}

/// His photos in the question bubble: one large, two side by side, three or four in a grid. Tap opens full screen.
/// A photo still loading is a quiet tile.
struct ChatPhotoGrid: View {
    let photos: [UIImage?]
    let onOpen: (Int) -> Void

    var body: some View {
        let cols = photos.count == 1 ? 1 : 2
        let side: CGFloat = photos.count == 1 ? 230 : 118
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(side), spacing: 6), count: cols), spacing: 6) {
            ForEach(Array(photos.enumerated()), id: \.offset) { i, photo in
                Button { onOpen(i) } label: {
                    Group {
                        if let photo { Image(uiImage: photo).resizable().scaledToFill() } else { VK.track }
                    }
                    .frame(width: side, height: photos.count == 1 ? 260 : side)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .disabled(photo == nil)
                .buttonStyle(.plain)
                .accessibilityLabel("Elküldött kép, \(i + 1). a \(photos.count)-ból")
                .accessibilityHint("Teljes képernyőn megnyitja")
            }
        }
    }
}

/// The photos of one sent question, read through the chat's cache (on the phone first, else from the server).
struct ChatBubblePhotos: View {
    let ids: [String]
    let cache: ChatPhotoCache
    let onOpen: ([UIImage], Int) -> Void
    /// The Porcelán frame draws the grid in its own look (`PChatPhotoGrid`); the loading is the same.
    var porcelain = false
    @State private var images: [String: UIImage] = [:]

    var body: some View {
        Group {
            if porcelain { PChatPhotoGrid(photos: ids.map { images[$0] }, onOpen: open) }
            else { ChatPhotoGrid(photos: ids.map { images[$0] }, onOpen: open) }
        }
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
            TabView(selection: $index) {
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
                .buttonStyle(.plain)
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
            .onTapGesture(count: 2) { withAnimation(.spring) { scale = scale > 1 ? 1 : 2 } }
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
