#if DEBUG
import SwiftUI
import BoopDesign

/// Simulator review only (`-zmGallery YES`): the weather board (round 2 §1 — the five scenes in five weathers), the
/// weather marks, then the five window scenes full width and the kit's instruments. `-zmGallerySection ablakok` shows
/// only the full-width windows (with `-zmWeather "…"` to judge one weather large); `jelek` only the marks.
struct ZMGallery: View {
    static let states: [(name: String, weather: ZMWeather)] = [
        ("Nyugodt", .calm),
        ("Vihar", ZMWeather(sun: 0.2, clouds: 0.95, wind: 0.9, fog: 0.3, sparkle: 0.25)),
        ("Köd", ZMWeather(sun: 0.45, clouds: 0.45, wind: 0.05, fog: 0.95)),
        ("Hajnal", ZMWeather(sun: 0.3, clouds: 0.15, wind: 0.05, fog: 0.2, dawn: 0.3, sparkle: 0.9)),
        ("Izzás · fények · ösvény", ZMWeather(sun: 0.55, clouds: 0.1, wind: 0.1, fog: 0.05, trail: 1, lights: 1, glow: 0.9)),
    ]

    private var section: String { UserDefaults.standard.string(forKey: "zmGallerySection") ?? "" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ZM.gap) {
                switch section {
                case "ablakok": windows.padding(.top, 50)
                case "jelek": marks.padding(.top, 60)
                default:
                    weatherBoard.padding(.top, 6)
                    marks
                    windows
                    instruments
                }
            }
            .padding(.horizontal, ZM.margin).padding(.bottom, 140)
        }
        .background(ZMGround())
    }

    /// Five weathers × five scenes: per weather a label tile and the five windows, three to a row.
    private var weatherBoard: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Self.states, id: \.name) { state in
                VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        label(state.name, state.weather)
                        cell(.ma, state.weather)
                        cell(.etel, state.weather)
                    }
                    HStack(spacing: 6) {
                        cell(.naplo, state.weather)
                        cell(.edzes, state.weather)
                        cell(.test, state.weather)
                    }
                }
            }
        }
    }

    private func cell(_ scene: ZMScene, _ weather: ZMWeather) -> some View {
        ZMWindow(scene, height: 76, weather: weather) { EmptyView() }
    }

    private func label(_ name: String, _ weather: ZMWeather) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(name).font(.caption.weight(.semibold)).foregroundStyle(ZM.ink).lineLimit(2).minimumScaleFactor(0.8)
            HStack(spacing: 5) {
                ZMWeatherGlyph(ZMDayWeather.kind(weather), size: 18).foregroundStyle(ZM.glacier)
                Text(ZMDayWeather.word(weather)).font(.caption2).foregroundStyle(ZM.ink2).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 76, maxHeight: 76, alignment: .topLeading)
        .background(ZMSurface(.milk, radius: ZM.radius))
    }

    private var marks: some View {
        ZMTile(.milk) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(ZMWeatherKind.allCases, id: \.self) { k in
                    VStack(spacing: 6) {
                        ZMWeatherGlyph(k, size: 26).foregroundStyle(ZM.glacier)
                        Text(k.word).font(.caption2).foregroundStyle(ZM.ink2).multilineTextAlignment(.center)
                            .lineLimit(2).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var windows: some View {
        VStack(alignment: .leading, spacing: ZM.gap) {
            Text("Ablakok").font(.title2.weight(.light)).foregroundStyle(ZM.ink)
            ForEach([ZMScene.ma, .etel, .naplo, .edzes, .test], id: \.self) { s in
                ZMWindow(s, height: 150, weather: ZMDayWeather.reviewOverride) {
                    Text(s.rawValue).font(.system(.title3, design: .serif)).italic().foregroundStyle(.white)
                }
            }
        }
    }

    private var instruments: some View {
        VStack(alignment: .leading, spacing: ZM.gap) {
            ZMPair {
                ZMTile(.slate) { HStack { ZMDial(value: 72, size: 90); ZMCoin("7", label: "nap", progress: 0.6) } }
            } b: {
                ZMTile(.milk) { VStack(alignment: .leading) { ZMNumeral("1 820", unit: "kcal", size: 34); ZMTicks(0.6).frame(height: 14) } }
            }
            ZMTile(.milk) { ZMSpark([3, 4, 3.5, 5, 4.2, nil, 4.8], band: 3.5...4.6).frame(height: 70) }
        }
    }
}
#endif
