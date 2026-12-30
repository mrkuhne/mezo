import SwiftUI
import BoopCore
import BoopDesign

/// **Attaching in Porcelán** (`mezo-r36n9.421.15`): the „+" sheet (Fotó · Galéria · Fájl · Étel rögzítése), the file
/// card, the picked photos above the field and the photos in his bubble. Same actions and limits as `ChatPhotos.swift`
/// and `ChatFiles.swift`; only the drawing differs. A file or photo waiting in the field is read, so it sits in a well;
/// a sent one opens, so it is raised.

/// The „+" sheet: four doors on one shelf.
struct PChatAttachSheet: View {
    /// nil where the phone has no camera (the row is not shown).
    let onCamera: (() -> Void)?
    let onGallery: () -> Void
    var onFile: () -> Void = {}
    let onMeal: () -> Void
    @Environment(\.dismiss) private var dismiss

    /// The sheet's one detent: the head and the doors, no more (one row fewer without a camera).
    static func height(camera: Bool) -> CGFloat { camera ? 352 : 296 }

    var body: some View {
        PCSheetPage("Mit küldenél?", onClose: { dismiss() }) {
            PCTray {
                if let onCamera { door("camera.fill", "Fotó", onCamera); PCRule(inset: 66) }
                door(PChatSymbols.gallery, "Galéria", onGallery)
                PCRule(inset: 66)
                door(PChatSymbols.file, "Fájl", onFile)
                PCRule(inset: 66)
                door("fork.knife", "Étel rögzítése", onMeal, hue: .food)
            }
        }
    }

    private func door(_ symbol: String, _ title: String, _ action: @escaping () -> Void, hue: PCHue = .neutral) -> some View {
        Button(action: action) { PCShelfRow(symbol: symbol, hue: hue, title: title) }
            .buttonStyle(PCPress(tick: false))
            .accessibilityLabel(title)
    }
}

/// The symbols of the Galéria and Fájl doors (clay `gallery` and `file`, row 2's icons).
enum PChatSymbols {
    static let gallery = "photo.on.rectangle.angled"
    static let file = "doc.text.fill"
}

/// A file as a card: its icon, the name (middle-truncated) and its line. In the field it is read (a well) with a round
/// remove button; in his bubble it is raised and a tap opens the preview.
struct PChatFileCard: View {
    let file: ChatFileShown
    var onRemove: (() -> Void)? = nil
    var onOpen: (() -> Void)? = nil

    var body: some View {
        let content = HStack(spacing: 12) {
            PCGlyphSeat(PChatSymbols.file, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(file.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(1).truncationMode(.middle)
                Text(file.line).font(PCFont.footnote).foregroundStyle(PC.ink3)
            }
            Spacer(minLength: 0)
            if let onRemove {
                PCRoundButton("xmark", label: "Fájl eltávolítása", size: 30, weight: .bold, action: onRemove)
            }
        }
        .padding(.leading, 10).padding(.trailing, onRemove == nil ? 16 : 4).padding(.vertical, 8)
        .frame(maxWidth: 290, alignment: .leading)

        if let onOpen {
            Button(action: onOpen) { content.background { PCRaised(radius: PC.tileRadius) } }
                .buttonStyle(PCPress())
                .accessibilityLabel("Elküldött fájl: \(file.name), \(file.line)")
                .accessibilityHint("Megnyitja a fájlt")
        } else {
            content.environment(\.pcSeatLift, false).background { PCPressed(radius: PC.tileRadius) }
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Csatolt fájl: \(file.name), \(file.line)")
        }
    }
}

/// The picked photos above the field (at most four), each with its own round remove button.
struct PChatPhotoStrip: View {
    let photos: [UIImage]
    let onRemove: (Int) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(Array(photos.enumerated()), id: \.offset) { i, photo in
                    Image(uiImage: photo).resizable().scaledToFill()
                        .frame(width: 64, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: PC.smallRadius, style: .continuous))
                        .padding(4)
                        .background { PCPressed(radius: PC.smallRadius + 4) }
                        .accessibilityLabel("Csatolt kép, \(i + 1). a \(photos.count)-ból")
                        .overlay(alignment: .topTrailing) {
                            PCRoundButton("xmark", label: "Kép eltávolítása, \(i + 1). a \(photos.count)-ból", size: 24,
                                          weight: .bold) { onRemove(i) }
                                .offset(x: 14, y: -14)
                        }
                }
            }
            .padding(.top, 12).padding(.trailing, 14).padding(.leading, 2)
        }
    }
}

/// His photos in the question bubble: one large, two side by side, three or four in a grid. A tap opens them full
/// screen; a photo still loading is an empty well.
struct PChatPhotoGrid: View {
    let photos: [UIImage?]
    let onOpen: (Int) -> Void

    var body: some View {
        let cols = photos.count == 1 ? 1 : 2
        let side: CGFloat = photos.count == 1 ? 230 : 118
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(side), spacing: 6), count: cols), spacing: 6) {
            ForEach(Array(photos.enumerated()), id: \.offset) { i, photo in
                Button { onOpen(i) } label: {
                    Group {
                        if let photo { Image(uiImage: photo).resizable().scaledToFill() } else { PC.well }
                    }
                    .frame(width: side, height: photos.count == 1 ? 260 : side)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(PC.rim, lineWidth: 1))
                    .shadow(color: PC.shade(0.10), radius: 10, x: 0, y: 5)
                }
                .disabled(photo == nil)
                .buttonStyle(PCPress())
                .accessibilityLabel("Elküldött kép, \(i + 1). a \(photos.count)-ból")
                .accessibilityHint("Teljes képernyőn megnyitja")
            }
        }
    }
}
