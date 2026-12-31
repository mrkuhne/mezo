import SwiftUI

/// The small icon set in the characters' own clay (owner, 2026-12-18): which system symbol has a sculpted picture
/// (`pc-ico-<key>` in the app's catalog). A symbol without one keeps its drawn form, so arrows, ticks and other
/// controls stay thin and quiet. The table mirrors `prompts/icons.json` of the Porcelán research folder.
public enum PCIconSet {
    public static let keys: [String: String] = [
        "basket.fill": "basket", "cart": "basket", "cart.fill": "basket", "bed.double": "bed", "bed.double.fill": "bed",
        "bell": "bell", "bell.badge.fill": "bell", "bell.fill": "bell", "bolt": "bolt", "bolt.fill": "bolt",
        "brain": "brain", "brain.fill": "brain", "brain.head.profile": "brain", "calendar": "calendar",
        "calendar.badge.plus": "calendar", "camera": "camera", "camera.fill": "camera", "chart.bar.fill": "chart",
        "chart.line.uptrend.xyaxis": "chart", "bubble.left.and.text.bubble.right.fill": "chat",
        "bubble.left.fill": "chat", "message.fill": "chat", "questionmark.bubble.fill": "chat", "quote.bubble": "chat",
        "checklist": "clipboard", "list.bullet": "clipboard", "list.clipboard.fill": "clipboard", "clock": "clock",
        "clock.arrow.circlepath": "clock", "clock.fill": "clock", "alarm.fill": "clock", "hourglass": "clock", "stopwatch": "clock",
        "stopwatch.fill": "clock", "timer": "clock", "drop": "drop", "drop.degreesign.fill": "drop", "drop.fill": "drop",
        "doc.fill": "file", "doc.text": "file", "doc.text.fill": "file", "dumbbell": "edzes", "dumbbell.fill": "edzes", "fork.knife": "etel", "flag": "flag", "flag.checkered": "flag",
        "flag.fill": "flag", "flame": "flame", "flame.fill": "flame", "gearshape": "gear", "gearshape.2.fill": "gear",
        "gearshape.fill": "gear", "cloud.sun.fill": "haze", "sun.haze": "haze", "sun.haze.fill": "haze",
        "heart": "heart", "heart.fill": "heart", "heart.text.square": "heart", "sun.horizon.fill": "horizon",
        "sunrise": "horizon", "sunrise.fill": "horizon", "sunset": "horizon", "sunset.fill": "horizon", "cabinet": "jar",
        "cabinet.fill": "jar", "figure.strengthtraining.functional": "kettlebell",
        "figure.strengthtraining.traditional": "kettlebell", "leaf": "leaf", "leaf.fill": "leaf", "lock": "lock",
        "lock.fill": "lock", "lungs": "lungs", "lungs.fill": "lungs", "medal": "medal", "medal.fill": "medal",
        "rosette": "medal", "moon": "moon", "moon.fill": "moon", "moon.stars.fill": "moon", "moon.zzz": "moon",
        "moon.zzz.fill": "moon", "cup.and.heat.waves.fill": "mug", "cup.and.saucer.fill": "mug", "mug.fill": "mug",
        "book": "naplo", "book.closed.fill": "naplo", "book.fill": "naplo", "pill.fill": "pills", "pills": "pills",
        "pills.fill": "pills", "photo.on.rectangle": "gallery", "photo.on.rectangle.angled": "gallery",
        "photo.stack": "gallery", "waveform.path.ecg": "pulse", "waveform.path.ecg.rectangle": "pulse",
        "figure.mixed.cardio": "run", "figure.run": "run", "figure.run.circle": "run", "figure.run.circle.fill": "run",
        "scalemass": "scale", "scalemass.fill": "scale", "sparkle": "sparkle", "sparkles": "sparkle",
        "wand.and.stars": "sparkle", "square.stack.3d.up.fill": "stack", "square.stack.fill": "stack", "star": "star",
        "star.fill": "star", "sun.max": "sun", "sun.max.fill": "sun", "ruler": "tape", "ruler.fill": "tape",
        "scope": "target", "target": "target", "figure.arms.open": "test", "figure.stand": "test",
        "figure.stand.dress": "test", "person.fill": "test", "thermometer": "thermometer",
        "thermometer.high": "thermometer", "thermometer.low": "thermometer", "thermometer.medium": "thermometer",
        "trophy": "trophy", "trophy.fill": "trophy", "book.pages": "tudas", "book.pages.fill": "tudas",
        "text.book.closed.fill": "tudas", "figure.volleyball": "volleyball", "volleyball": "volleyball",
        "volleyball.fill": "volleyball", "figure.walk": "walk", "shoeprints.fill": "walk", "applewatch": "watch",
        "applewatch.watchface": "watch", "sportscourt": "whistle", "sportscourt.fill": "whistle", "wineglass": "wine",
        "wineglass.fill": "wine",
        // the habit wizard's choices (round s24i, row 29b)
        "mouth.fill": "fogkefe", "iphone": "telefon", "hand.raised.fill": "okol", "face.smiling.inverse": "tukor",
        "tshirt.fill": "ruha",
        // SPIKE (mezo-r36n9.607.1): Párom's pink stand-ins (recoloured copies, no new picture).
        "heart.circle.fill": "parom-sziv", "drop.circle.fill": "parom-csepp", "cup.and.saucer": "parom-bogre",
        "fork.knife.circle.fill": "parom-etel", "list.clipboard": "parom-teendo", "bubble.left.circle.fill": "parom-szavak",
        "star.circle.fill": "parom-csillag", "clock.circle.fill": "parom-ora", "calendar.circle.fill": "parom-naptar",
    ]
    /// DEBUG `-pcIcons NO` shows the drawn symbols again, to compare.
    public static let on = UserDefaults.standard.object(forKey: "pcIcons") == nil || UserDefaults.standard.bool(forKey: "pcIcons")
    /// Below this height (points, the symbol's own box) a picture is a blob: the drawn symbol stays.
    static let smallest: CGFloat = 16.5
    public static func name(_ symbol: String) -> String? {
        guard on, let k = keys[symbol] else { return nil }
        let n = "pc-ico-\(k)"
        return PCObject.exists(n) ? n : nil
    }
}

/// A small icon, used where `Image(systemName:)` would stand: the sculpted picture where the set has one, else the
/// system symbol. Without `size` it follows the font around it, like a symbol does. `quiet` is the unselected state:
/// the picture fades a little instead of turning grey.
public struct PCSymbol: View {
    let symbol: String
    var size: CGFloat?
    var weight: Font.Weight
    var quiet: Bool
    public init(_ symbol: String, size: CGFloat? = nil, weight: Font.Weight = .semibold, quiet: Bool = false) {
        self.symbol = symbol; self.size = size; self.weight = weight; self.quiet = quiet
    }
    public var body: some View {
        if let size { core.font(.system(size: size, weight: weight, design: .rounded)) } else { core }
    }
    @ViewBuilder private var core: some View {
        if let n = PCIconSet.name(symbol) {
            // The symbol itself holds the place (and its accessibility), a square of the same font keeps narrow
            // symbols from making narrow pictures; the picture is a little larger than a drawn glyph to read as well.
            ZStack {
                Image(systemName: symbol).opacity(0)
                Image(systemName: "square.fill").hidden()
            }
            .overlay {
                GeometryReader { g in
                    Group {
                        if g.size.height >= PCIconSet.smallest {
                            Image(n, bundle: .main).resizable().scaledToFit()
                                .frame(width: g.size.height * 1.55, height: g.size.height * 1.22)
                                .saturation(quiet ? 0.8 : 1).opacity(quiet ? 0.78 : 1)
                                .shadow(color: .black.opacity(0.16), radius: 1.2, y: 0.8)   // lifts a cream piece off a white tile
                        } else {
                            Image(systemName: symbol)
                        }
                    }
                    .position(x: g.size.width / 2, y: g.size.height / 2)
                }
                .accessibilityHidden(true)
                .allowsHitTesting(false)
            }
        } else {
            Image(systemName: symbol)
        }
    }
}
