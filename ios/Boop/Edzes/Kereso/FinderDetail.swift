import SwiftUI
import BoopCore
import BoopDesign

// The finder's exercise page (mezo-r36n9.372, approved spike): the technique video first, then the owner's history
// with this exercise, the worked muscles, the kit and the cost — and one big action at the bottom.

struct FinderDetail: View {
    let item: FinderItem
    let record: FinderRecord?
    let mode: FinderMode
    let selected: Bool
    let disabled: Bool
    var notice: String? = nil
    let onPrimary: () -> Void

    @State private var playing = false
    @Environment(\.techniquePlayer) private var player
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss

    private var link: TechniqueVideoLink? {
        guard let raw = item.video, case .link(let l) = TechniqueVideoLink.parse(raw) else { return nil }
        return l
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            PRGround().ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    head
                    VStack(alignment: .leading, spacing: 16) {
                        media
                        historyCard
                        musclesCard
                        facts
                    }
                    .padding(.horizontal, 16).padding(.bottom, 120)
                }
            }
            actionBar
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: Head

    private var head: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button { dismiss() } label: {
                Label("Vissza a listához", systemImage: "chevron.left").font(.footnote.weight(.semibold))
                    .foregroundStyle(VK.ink)
                    .padding(.horizontal, 12).frame(minHeight: 44).background(Capsule().fill(VK.fg.opacity(0.12)))
            }
            .buttonStyle(.plain).padding(.bottom, 14)
            Text(finderRole(item)).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
            Text(item.name).font(.title.weight(.bold)).foregroundStyle(VK.ink)
                .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 22).padding(.top, 58).padding(.bottom, 20)
        .background { VKHeroPanel(tone: .terheles) }
    }

    // MARK: Video / pictures

    @ViewBuilder private var media: some View {
        if let link {
            if playing {
                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.black)
                    player.make(link) { event in if case .outside(let url) = event { openURL(url) } }
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .frame(height: link.provider == .youtube && link.kind != .shorts ? 210 : 440)
            } else {
                Button { playing = true } label: {
                    ZStack(alignment: .bottomLeading) {
                        VKHeroPanel(tone: .terheles).opacity(0.85)
                        LinearGradient(colors: [VK.ground.opacity(0.1), VK.ground.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                        Circle().fill(.white).frame(width: 66, height: 66)   // keep-white: the play disc on the poster
                            .overlay(Image(systemName: "play.fill").font(.system(size: 26)).foregroundStyle(.black).offset(x: 2))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Technikavideó").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                            Text(link.provider == .youtube ? "YouTube · némítva indul" : "Instagram")
                                .font(.caption).foregroundStyle(VK.ink2)
                        }
                        .padding(16)
                    }
                    .frame(height: 210)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Technikavideó lejátszása")
            }
        } else {
            let start = BoopConfig.mediaURL(item.imageStart), end = BoopConfig.mediaURL(item.imageEnd)
            HStack(spacing: 10) {
                still(start, "Kiinduló")
                still(end, "Végpont")
            }
            Text(start == nil && end == nil ? "Nincs videó és kép ehhez a gyakorlathoz." : "Nincs videó — a képek a gyakorlattárból jönnek.")
                .font(.caption).foregroundStyle(VK.ink3)
        }
    }

    private func still(_ url: URL?, _ caption: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.fg.opacity(0.06))
                if let url {
                    AsyncImage(url: url) { phase in
                        if case .success(let image) = phase { image.resizable().scaledToFill() } else { FinderThumb(item: item, size: 90) }
                    }
                } else {
                    FinderThumb(item: item, size: 90)
                }
            }
            .frame(height: 130)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            Text(caption).font(.caption2.weight(.semibold)).foregroundStyle(VK.ink3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(caption) helyzet képe")
    }

    // MARK: History

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("A te történeted").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                .accessibilityAddTraits(.isHeader)
            if let record, let last = record.last {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline) { lastBlock(last, record); Spacer(); bestBlock(record) }
                    VStack(alignment: .leading, spacing: 10) { lastBlock(last, record); bestBlock(record) }
                }
                let weights = record.recent.reversed().compactMap(\.weightKg)
                if weights.count >= 2 {
                    FinderSparkline(values: weights).frame(height: 44)
                        .accessibilityLabel(weights.last! >= weights.first! ? "Emelkedő súlyok az utóbbi alkalmakon" : "Csökkenő súlyok az utóbbi alkalmakon")
                }
                ForEach(Array(record.recent.dropFirst().prefix(4).enumerated()), id: \.offset) { _, s in
                    HStack {
                        Text(finderDay(s.date)).font(.footnote).foregroundStyle(VK.ink2)
                        Spacer()
                        Text(finderSetText(s)).font(.footnote.monospacedDigit()).foregroundStyle(VK.ink)
                    }
                    .accessibilityElement(children: .combine)
                }
                Text("\(record.sessionCount) edzésen csináltad").font(.caption).foregroundStyle(VK.ink3)
            } else {
                Text("Még nem csináltad").font(.headline).foregroundStyle(VK.ink)
                Text("Az első alkalom után itt látod a súlyaidat és a fejlődésedet.").font(.subheadline)
                    .foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(VK.fg.opacity(0.07)))
    }

    private func lastBlock(_ last: RecordSet, _ r: FinderRecord) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(finderSetText(last)).font(.title2.weight(.bold).monospacedDigit()).foregroundStyle(VK.terheles2)
            Text("legutóbb · \(finderDay(last.date))").font(.caption).foregroundStyle(VK.ink2)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func bestBlock(_ r: FinderRecord) -> some View {
        if let best = r.best {
            VStack(alignment: .leading, spacing: 2) {
                Text(finderSetText(best)).font(.headline.monospacedDigit()).foregroundStyle(VK.ink)
                Text("legjobb · \(finderDay(best.date))").font(.caption).foregroundStyle(VK.ink2)
            }
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: Muscles and facts

    private var musclesCard: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 14) { bodyMap.frame(width: 130, height: 150); muscleList; Spacer(minLength: 0) }
            VStack(alignment: .leading, spacing: 12) { bodyMap.frame(height: 170).frame(maxWidth: .infinity); muscleList }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(VK.fg.opacity(0.07)))
    }

    private var bodyMap: some View {
        VKMuscleMark(muscles: [item.muscle] + item.secondary, level: 1, first: VK.terheles,
                     second: VK.terheles2.opacity(0.55), firstShare: 1.0 / Double(1 + item.secondary.count))
            .accessibilityHidden(true)
    }

    private var muscleList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Megdolgozott izmok").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
            dot(SubMuscles.name(item.muscle), VK.terheles, strong: true)
            ForEach(item.secondary, id: \.self) { dot(SubMuscles.name($0), VK.terheles2.opacity(0.55), strong: false) }
        }
        .accessibilityElement(children: .combine)
    }

    private func dot(_ text: String, _ color: Color, strong: Bool) -> some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 9, height: 9)
            Text(text).font(strong ? .subheadline.weight(.semibold) : .subheadline).foregroundStyle(strong ? VK.ink : VK.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var facts: some View {
        let cells: [(String, String, String)] = [
            ("Eszköz", finderGearWord(item.gear) ?? "nincs megadva", "dumbbell"),
            ("Típus", item.type == .isolation ? "izolált" : item.type == .plyo ? "robbanékony" : "összetett", "square.stack.3d.up"),
            ("Fárasztó", item.fatigue.map { $0 > 0.7 ? "nagyon" : $0 > 0.4 ? "közepesen" : "kicsit" } ?? "–", "bolt"),
        ]
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { ForEach(cells, id: \.0) { fact($0.0, $0.1, $0.2) } }
            VStack(spacing: 10) { ForEach(cells, id: \.0) { fact($0.0, $0.1, $0.2) } }
        }
    }

    private func fact(_ k: String, _ v: String, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: symbol).foregroundStyle(VK.terheles2).accessibilityHidden(true)
            Text(v).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            Text(k).font(.caption2).foregroundStyle(VK.ink3)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.fg.opacity(0.07)))
        .accessibilityElement(children: .combine)
    }

    // MARK: Action

    private var actionBar: some View {
        let title = mode.isMulti ? (selected ? "Kijelölés törlése" : "Kijelölöm") : "Ezt választom"
        let quiet = mode.isMulti && selected
        return VStack(alignment: .leading, spacing: 8) {
            if let notice {
                Text(notice).font(.footnote.weight(.medium)).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(action: onPrimary) {
            Text(title).font(.headline).foregroundStyle(quiet ? VK.ink : VK.ground)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(Capsule().fill(quiet ? VK.fg.opacity(0.14) : VK.fg))
        }
            .buttonStyle(.plain)
            .disabled(disabled)
        }
        .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 8)
        .background(PRGround().ignoresSafeArea())
        .overlay(alignment: .top) { Rectangle().fill(VK.hairline).frame(height: 0.5) }
    }
}

/// The recent weights as one gold line, oldest left.
struct FinderSparkline: View {
    let values: [Double]
    var body: some View {
        GeometryReader { g in
            let lo = values.min() ?? 0, hi = values.max() ?? 1, span = max(hi - lo, 1)
            Path { p in
                for (i, v) in values.enumerated() {
                    let pt = CGPoint(x: g.size.width * Double(i) / Double(max(values.count - 1, 1)),
                                     y: g.size.height * (1 - 0.15 - 0.7 * (v - lo) / span))
                    i == 0 ? p.move(to: pt) : p.addLine(to: pt)
                }
            }
            .stroke(VK.terheles2, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        }
    }
}

/// „2026-12-03" → „dec. 3."; anything else as it came.
func finderDay(_ iso: String) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
    guard let d = f.date(from: String(iso.prefix(10))) else { return iso }
    let out = DateFormatter(); out.locale = Locale(identifier: "hu_HU"); out.dateFormat = "MMM d."
    return out.string(from: d)
}
