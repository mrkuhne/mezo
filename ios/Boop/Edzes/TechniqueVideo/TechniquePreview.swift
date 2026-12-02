#if DEBUG
import SwiftUI
import BoopCore
import BoopDesign

/// Simulator review of the Technika sheet (mezo-r36n9.234): `-previewTechnique <state>` opens the sheet alone with an
/// invented exercise and a **stub** player that never loads anything; add `-previewTechniqueLive YES` for the real web
/// player (a manual playback check). States: none youtube instagram edit badlink share removed rest over loading
/// catalogfail offline slow gone embedoff error savefail forbidden notfound readonly unlinked.
struct TechniquePreviewRoot: View {
    let state: String
    private static let cat = UUID(uuidString: "c1c2c3d4-0300-4a2b-9c3d-111122223333")!
    private static let yt = "https://www.youtube.com/watch?v=M7lc1UVf-VE"
    private static let ig = "https://www.instagram.com/reel/PROBA0000/"

    var body: some View {
        NK.ground.ignoresSafeArea()
            .sheet(isPresented: .constant(true)) {
                TechniqueSheet(target: target, videos: model, hue: .mozgas, restEnds: restEnds, onBack: nil, preset: preset)
                    .presentationDetents([.large])
                    .presentationBackground(NK.ground)
                    .presentationCornerRadius(34)
                    .interactiveDismissDisabled()
                    .environment(\.techniquePlayer, UserDefaults.standard.bool(forKey: "previewTechniqueLive") ? .live : stub)
            }
            .onAppear { if state == "slow" { TechniqueSheetTiming.slowAfter = 1 } }
    }

    private var target: TechniqueTarget {
        TechniqueTarget(name: state == "long" ? "Egykezes döntött törzsű kábeles evezés semleges fogással" : "Fekvenyomás",
                        catalogId: state == "unlinked" ? nil : Self.cat,
                        note: "A lapocka végig hátrahúzva, a könyök kb. 45 fokban.", videoCopy: nil,
                        stillStart: nil, stillEnd: nil)
    }

    private var link: String? {
        switch state {
        case "none", "badlink", "share": return nil
        case "instagram": return Self.ig
        default: return Self.yt
        }
    }

    private var model: TechniqueVideoModel {
        let s = state, link = link
        let row = CatalogExercise(id: Self.cat, slug: "fekvenyomas", name: "Fekvenyomás", muscle: "chest", type: .compound,
                                  stim: 0.8, fatigue: 0.5, videoURL: link, imageStartURL: "/exercises/bench-press-a.jpg",
                                  imageEndURL: "/exercises/bench-press-b.jpg", mediaEditable: s != "readonly")
        let save: TechniqueVideoModel.Save = { id, url throws(TechniqueVideoError) in
            try? await Task.sleep(for: .milliseconds(600))
            switch s {
            case "savefail": throw .server
            case "forbidden": throw .forbidden
            case "notfound": throw .notFound
            default: return TechniqueVideoItem(id: id, videoURL: url, mediaEditable: true)
            }
        }
        return TechniqueVideoModel(save: save, loadCatalog: {
            switch s {
            case "loading": try await Task.sleep(for: .seconds(3600)); return []
            case "catalogfail": throw URLError(.notConnectedToInternet)
            default: return [row]
            }
        })
    }

    private var restEnds: (@MainActor () -> Date?)? {
        switch state {
        case "rest": let end = Date().addingTimeInterval(84); return { end }
        case "over": let end = Date().addingTimeInterval(2); return { end }
        default: return nil
        }
    }

    private var preset: (@MainActor (TechniqueSheetState) async -> Void)? {
        let s = state
        return { sheet in
            switch s {
            case "edit": sheet.startEditing(); sheet.paste(Self.ig)
            case "badlink": sheet.startEditing(); sheet.paste("https://www.tiktok.com/@edzo/video/7301234567890"); await sheet.save()
            case "share": sheet.startEditing(); sheet.paste("https://www.instagram.com/share/reel/PROBA0000"); await sheet.save()
            case "savefail", "forbidden", "notfound": sheet.startEditing(); sheet.paste(Self.ig); await sheet.save()
            case "removed": await sheet.remove()
            case "offline", "slow", "gone", "embedoff", "error", "youtubeplay", "instagramplay": sheet.play()
            default: break
            }
        }
    }

    /// Stands where the web player would be; answers the way the chosen state needs.
    private var stub: TechniquePlayerFactory {
        let s = state
        return TechniquePlayerFactory { _, onEvent in
            AnyView(Color.black.overlay(Text("Lejátszó (próba)").nkFont(13).foregroundStyle(.white.opacity(0.5)))
                .task {
                    try? await Task.sleep(for: .milliseconds(400))
                    switch s {
                    case "offline": onEvent(.offline)
                    case "gone": onEvent(.youTubeError(100))
                    case "embedoff": onEvent(.youTubeError(150))
                    case "error": onEvent(.youTubeError(2))
                    case "slow": break
                    default: onEvent(.ready)
                    }
                })
        }
    }
}
#endif
