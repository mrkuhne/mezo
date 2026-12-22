import SwiftUI
import BoopCore
import BoopDesign

/// **An exercise's page in the finder, in Porcelán** (row 17): pushed inside the finder's own stack, as
/// `FinderDetail`. The same order: the technique video (or the two stills), his history with it (the one tinted card),
/// the worked muscles, the kit, and one action at the bottom. The facts lost their grey labels: icon and word in one
/// line („rúd", „összetett", „közepesen fárasztó"); the labels stay for VoiceOver.
struct PFinderDetail: View {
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
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    head
                    media
                    history
                    muscles
                    facts
                }
                .padding(.horizontal, PC.margin).padding(.top, 22).padding(.bottom, 130)
            }
            .scrollIndicators(.hidden)
            .background { PCGround(lean: .pale) }
            actionBar
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: Head

    private var head: some View {
        VStack(alignment: .leading, spacing: 12) {
            PCRoundButton("chevron.left", label: "Vissza a listához", size: 40, weight: .regular) { dismiss() }
            VStack(alignment: .leading, spacing: 4) {
                Text(finderRole(item)).font(PCFont.bodyStrong).foregroundStyle(PAloldal.hue.text)
                Text(item.name).font(PCFont.display(30, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            }
        }
    }

    // MARK: Video / stills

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
                    VStack(spacing: 12) {
                        Image(systemName: "play.fill").font(.system(size: 26, weight: .semibold)).foregroundStyle(PC.onAction)
                            .offset(x: 2)
                            .frame(width: 66, height: 66)
                            .background {
                                Circle().fill(LinearGradient(colors: [PC.actionGlow, PC.action], startPoint: .top, endPoint: .bottom))
                                    .shadow(color: PC.action.opacity(0.32), radius: 10, x: 0, y: 6)
                            }
                        Text(link.provider == .youtube ? "Technikavideó · némítva indul" : "Technikavideó · Instagram")
                            .font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    }
                    .frame(maxWidth: .infinity, minHeight: 200)
                    .background { PCRaised() }
                    .contentShape(RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous))
                }
                .buttonStyle(PCPress())
                .accessibilityLabel("Technikavideó lejátszása")
            }
        } else {
            let start = BoopConfig.mediaURL(item.imageStart), end = BoopConfig.mediaURL(item.imageEnd)
            if start == nil && end == nil {
                PCWell {
                    Text("Nincs videó és kép ehhez a gyakorlathoz.").font(PCFont.body).foregroundStyle(PC.ink2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        still(start, "Kiinduló")
                        still(end, "Végpont")
                    }
                    Text("Ehhez a gyakorlathoz nincs videó.").font(PCFont.footnote).foregroundStyle(PC.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func still(_ url: URL?, _ caption: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                PCPressed(radius: 18)
                if let url {
                    AsyncImage(url: url) { phase in
                        if case .success(let image) = phase { image.resizable().scaledToFill() } else { PFinderThumb(item: item, size: 90) }
                    }
                } else {
                    PFinderThumb(item: item, size: 90)
                }
            }
            .frame(height: 130)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            Text(caption).font(PCFont.label).foregroundStyle(PC.ink3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(caption) helyzet képe")
    }

    // MARK: History

    private var history: some View {
        PCTile(tint: PAloldal.hue, lead: true) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    PCSymbol("chart.line.uptrend.xyaxis", size: 22)
                    Text("A te történeted").font(PCFont.tile).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                }
                if let record, let last = record.last {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline) { lastBlock(last); Spacer(); bestBlock(record) }
                        VStack(alignment: .leading, spacing: 10) { lastBlock(last); bestBlock(record) }
                    }
                    let weights = record.recent.reversed().compactMap(\.weightKg)
                    if weights.count >= 2 {
                        PCSpark(values: weights.map { Optional($0) }, hue: PAloldal.hue).frame(height: 44)
                            .accessibilityElement()
                            .accessibilityLabel(weights.last! >= weights.first! ? "Emelkedő súlyok az utóbbi alkalmakon" : "Csökkenő súlyok az utóbbi alkalmakon")
                    }
                    VStack(spacing: 0) {
                        ForEach(Array(record.recent.dropFirst().prefix(4).enumerated()), id: \.offset) { i, s in
                            if i > 0 { PCRule(inset: 0) }
                            HStack {
                                Text(finderDay(s.date)).font(PCFont.body).foregroundStyle(PC.ink2)
                                Spacer()
                                Text(finderSetText(s)).font(PCFont.number(15, .medium, relativeTo: .subheadline)).foregroundStyle(PC.ink)
                            }
                            .padding(.vertical, 8)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    Text("\(record.sessionCount) edzésen csináltad").font(PCFont.footnote).foregroundStyle(PC.ink3)
                } else {
                    Text("Még nem csináltad: az első alkalom után itt látod a súlyaidat és a fejlődésedet.")
                        .font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func lastBlock(_ last: RecordSet) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(finderSetText(last)).font(PCFont.number(26, .semibold, relativeTo: .title2)).foregroundStyle(PAloldal.hue.text)
            Text("legutóbb · \(finderDay(last.date))").font(PCFont.footnote).foregroundStyle(PC.ink2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Legutóbb \(finderSetText(last)), \(finderDay(last.date))")
    }

    @ViewBuilder private func bestBlock(_ r: FinderRecord) -> some View {
        if let best = r.best {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    PCSymbol("medal.fill", size: 18)
                    Text(finderSetText(best)).font(PCFont.number(18, .semibold, relativeTo: .headline)).foregroundStyle(PC.ink)
                }
                Text("legjobb · \(finderDay(best.date))").font(PCFont.footnote).foregroundStyle(PC.ink2)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Legjobb \(finderSetText(best)), \(finderDay(best.date))")
        }
    }

    // MARK: Muscles and facts

    private var muscles: some View {
        VStack(alignment: .leading, spacing: 10) {
            PCGroupHead("Megdolgozott izmok")
            PCTray {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 14) { bodyMap.frame(width: 120, height: 140); muscleList; Spacer(minLength: 0) }
                    VStack(alignment: .leading, spacing: 12) { bodyMap.frame(height: 160).frame(maxWidth: .infinity); muscleList }
                }
                .padding(16)
            }
        }
    }

    private var bodyMap: some View {
        VKMuscleMark(muscles: [item.muscle] + item.secondary, level: 1, first: PC.load,
                     second: PC.load.opacity(0.45), firstShare: 1.0 / Double(1 + item.secondary.count))
            .accessibilityHidden(true)
    }

    private var muscleList: some View {
        VStack(alignment: .leading, spacing: 8) {
            dot(SubMuscles.name(item.muscle), PC.load, strong: true)
            ForEach(item.secondary, id: \.self) { dot(SubMuscles.name($0), PC.load.opacity(0.45), strong: false) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Megdolgozott izmok: " + ([SubMuscles.name(item.muscle)] + item.secondary.map(SubMuscles.name)).joined(separator: ", "))
    }

    private func dot(_ text: String, _ color: Color, strong: Bool) -> some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 9, height: 9)
            Text(text).font(strong ? PCFont.bodyStrong : PCFont.body).foregroundStyle(strong ? PC.ink : PC.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var facts: some View {
        let fatigue = item.fatigue.map { $0 > 0.7 ? "nagyon fárasztó" : $0 > 0.4 ? "közepesen fárasztó" : "kicsit fárasztó" }
        let cells: [(String, String, String)] = [
            ("Eszköz", finderGearWord(item.gear) ?? "nincs megadva", "dumbbell.fill"),
            ("Típus", item.type == .isolation ? "izolált" : item.type == .plyo ? "robbanékony" : "összetett", "square.stack.3d.up.fill"),
            ("Fárasztó", fatigue ?? "–", "bolt.fill"),
        ]
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { ForEach(cells, id: \.0) { fact($0.0, $0.1, $0.2) } }
            VStack(spacing: 10) { ForEach(cells, id: \.0) { fact($0.0, $0.1, $0.2) } }
        }
    }

    private func fact(_ k: String, _ v: String, _ symbol: String) -> some View {
        PCWell(padding: 12) {
            VStack(alignment: .leading, spacing: 6) {
                PCSymbol(symbol, size: 22)
                Text(v).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(k): \(v)")
    }

    // MARK: Action

    private var actionBar: some View {
        let title = mode.isMulti ? (selected ? "Kijelölés törlése" : "Kijelölöm") : "Ezt választom"
        return VStack(alignment: .leading, spacing: 8) {
            if let notice {
                Text(notice).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            }
            if mode.isMulti && selected {
                PCSecondaryButton(title, action: onPrimary).disabled(disabled).opacity(disabled ? 0.45 : 1)
            } else {
                PCPrimaryButton(title, symbol: mode.isMulti ? "plus" : "checkmark", action: onPrimary)
                    .disabled(disabled).opacity(disabled ? 0.45 : 1)
            }
        }
        .padding(.horizontal, PC.margin).padding(.top, 12).padding(.bottom, 8)
        .background(PCSkin.edzes.ground.opacity(0.96).ignoresSafeArea())
    }
}
