#if canImport(UIKit)
import Testing
import SwiftUI
@testable import BoopDesign

/// Atlas Graphite (mezo-r36n9.419): the palette's contrast floor in both appearances, the body-figure rule, and the
/// muscle map's table (every region inside its plate's shown box).
@Suite("Graphite tokens")
struct GRTokensTests {
    private let grounds: [GRPair] = [GR.P.canvas, GR.P.porcelain, GR.P.washGreen, GR.P.washBlue, GR.P.washStone]

    @Test func textInksMeetTheFloorOnEveryGround() {
        for dark in [false, true] {
            for g in grounds {
                #expect(GR.P.ink.contrast(on: g, dark: dark) >= 7)
                #expect(GR.P.ink2.contrast(on: g, dark: dark) >= 4.5)
                #expect(GR.P.ink3.contrast(on: g, dark: dark) >= 4.5)
            }
        }
    }

    @Test func accentsUsedAsTextMeetTheFloor() {
        for dark in [false, true] {
            for g in grounds {
                #expect(GR.P.forest.contrast(on: g, dark: dark) >= 4.5)
                #expect(GR.P.petrol.contrast(on: g, dark: dark) >= 4.5)
                #expect(GR.P.ocean.contrast(on: g, dark: dark) >= 4.5)
                #expect(GR.P.alert.contrast(on: g, dark: dark) >= 4.5)
            }
        }
    }

    @Test func buttonLabelsMeetTheFloorOnTheirFill() {
        for dark in [false, true] {
            #expect(GR.P.onAction.contrast(on: GR.P.action, dark: dark) >= 4.5)
            #expect(GR.P.onGo.contrast(on: GR.P.go, dark: dark) >= 4.5)
        }
    }

    @Test func darkIsItsOwnPaletteNotAnInversion() {
        // the night ground is a graphite green-black, not the light ground's negative
        #expect(GR.P.canvas.dark != (0xFFFFFF - GR.P.canvas.light))
        #expect(GR.P.canvas.luminance(dark: true) < 0.02)
        #expect(GR.P.canvas.luminance(dark: false) > 0.85)
    }

    // MARK: the body figure

    @Test func theFigureFollowsTheProfileOnlyWhereItIsClear() {
        #expect(GRBodyChoice.resolve(.auto, profileSex: "F") == .female)
        #expect(GRBodyChoice.resolve(.auto, profileSex: "M") == .male)
        #expect(GRBodyChoice.resolve(.auto, profileSex: " female ") == .female)
        #expect(GRBodyChoice.resolve(.auto, profileSex: nil) == .neutral)
        #expect(GRBodyChoice.resolve(.auto, profileSex: "") == .neutral)
        #expect(GRBodyChoice.resolve(.auto, profileSex: "OTHER") == .neutral)
    }

    @Test func aChosenFigureWinsOverTheProfile() {
        #expect(GRBodyChoice.resolve(.female, profileSex: "M") == .female)
        #expect(GRBodyChoice.resolve(.male, profileSex: "F") == .male)
        #expect(GRBodyChoice.resolve(.neutral, profileSex: "F") == .neutral)
    }

    @Test func everyPlateHasBothFiguresAndNeutralNeverShowsASexedBody() {
        for plate in GRAnatomy.allCases {
            #expect(plate.asset(.female)?.hasSuffix("-f") == true)
            #expect(plate.asset(.male)?.hasSuffix("-m") == true)
            if let n = plate.asset(.neutral) { #expect(!n.hasPrefix("anat-")) }
        }
        #expect(GRMusclePlate.of(back: false, variant: .neutral) == nil)
        #expect(GRMusclePlate.of(back: true, variant: .female) == .backF)
        #expect(GRMusclePlate.of(back: false, variant: .male) == .frontM)
    }

    // MARK: the muscle map

    @Test func everyRegionSitsInsideItsPlatesShownBox() {
        let front = ["chest", "shoulder", "biceps", "core", "thigh"], back = ["back", "shoulder", "triceps", "glute", "thigh"]
        for plate in GRMusclePlate.allCases {
            let crop = plate.crop
            #expect(crop.minX >= 0 && crop.maxX <= 1 && crop.minY >= 0 && crop.maxY <= 1)
            for group in plate.rawValue.hasPrefix("front") ? front : back {
                let blobs = plate.blobs(group)
                #expect(!blobs.isEmpty, "\(plate.rawValue) has no \(group)")
                for b in blobs {
                    #expect(b.x - b.rx >= crop.minX && b.x + b.rx <= crop.maxX, "\(plate.rawValue) \(group) leaves the box sideways")
                    #expect(b.y - b.ry >= crop.minY && b.y + b.ry <= crop.maxY, "\(plate.rawValue) \(group) leaves the box vertically")
                }
            }
        }
    }

    @Test func theFemaleAndMaleMapsCoverTheSameGroups() {
        for side in ["front", "back"] {
            let m = GRMusclePlate(rawValue: side + "-m")!, f = GRMusclePlate(rawValue: side + "-f")!
            for group in ["chest", "shoulder", "biceps", "triceps", "back", "core", "thigh", "glute"] {
                #expect(m.blobs(group).count == f.blobs(group).count, "\(side) \(group) differs between the figures")
            }
        }
    }
}
#endif
