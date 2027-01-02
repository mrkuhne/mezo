import SwiftUI

// ATLAS · Porcelán — what each landscape is made of. Exported from the drawing the owner approved (2026-12-31,
// `docs/superpowers/research/atlas-tajak/tajak.js`); `PCLandscape.swift` paints it. x = a share of the width, y = points
// from the drawing's top, colours are 0xRRGGBB.

extension PCLandscapeDrawing {
    /// Ma: the sun going down between coloured hills, a tiny house with a smoking chimney in the pines.
    static let dusk = PCLandscapeDrawing(
        height: 640,
        sky: [(0, 0x131A2C), (80, 0x25274F), (112, 0x442F62), (140, 0x61355E), (166, 0x7E4358), (190, 0xA86656), (240, 0x5A4A6A), (540, 0x12303A)],
        light: Light(x: 0.5, y: 192, radius: 122, color: 0xFFBA78, strength: 0.48),
        sun: Light(x: 0.47, y: 196, radius: 18, color: 0xFFDAA0, strength: 0.92),
        stars: 16, starsTo: 110,
        clouds: [Cloud(x: 0.62, y: 112, width: 74, height: 4, strength: 0.2),
                 Cloud(x: 0.98, y: 136, width: 56, height: 4, strength: 0.16),
                 Cloud(x: 0.36, y: 122, width: 46, height: 3.5, strength: 0.14)], cloud: 0xFFB29E,
        birds: [(0.355, 140, 5), (0.4, 132, 4), (0.33, 130, 3.5)],
        haze: 0xECAABE,
        ridges: duskHills)
    private static let duskHills: [Ridge] = [
        Ridge(y: 170, waves: [Wave(height: 20, turns: 5.2, from: 0.6), Wave(height: 9, turns: 11.3, from: 2.1), Wave(height: 3, turns: 27, from: 0.4)],
              color: 0x443A6C, mist: 0.05, mirrored: 1.29, rim: 0xFFBEA0, rimAt: 0.47),
        Ridge(y: 220, waves: [Wave(height: 24, turns: 3.7, from: 2.9), Wave(height: 8, turns: 9.1, from: 0.3), Wave(height: 3, turns: 23, from: 1.8)],
              color: 0x2C4672, mist: 0.03, mirrored: 1,
              pines: [(0.555, 11), (0.58, 15), (0.603, 12), (0.7, 12), (0.72, 16), (0.965, 15), (0.985, 19)], pine: 0x22385F, house: 0.64, smoke: true),
        Ridge(y: 274, waves: [Wave(height: 20, turns: 4.4, from: 4.6), Wave(height: 7, turns: 12.7, from: 1.2)],
              color: 0x1C4C62, mist: 0.03, mirrored: 1, rim: 0xB4E6DC,
              pines: [(0.55, 19), (0.578, 26), (0.603, 20), (0.69, 24), (0.715, 29), (0.95, 28), (0.98, 34)], pine: 0x143A4C),
        Ridge(y: 336, waves: [Wave(height: 16, turns: 3.1, from: 1.1), Wave(height: 5, turns: 10.3, from: 3.3)],
              color: 0x123E48, mist: 0.03, mirrored: 1, rim: 0x96DCC8,
              pines: [(0.6, 24), (0.63, 33), (0.658, 27), (0.965, 30), (0.99, 38)], pine: 0x0D2F39),
    ]

    /// Párom: the same evening in pink, the sun to the left of the couple, two birds flying together.
    static let rose = PCLandscapeDrawing(
        height: 640,
        sky: [(0, 0x17142A), (80, 0x2E2350), (112, 0x53306A), (140, 0x7C3A72), (166, 0xA64E78), (190, 0xD47C86), (240, 0x6E4470), (540, 0x1B2A3C)],
        light: Light(x: 0.3, y: 192, radius: 130, color: 0xFFA8C0, strength: 0.5),
        sun: Light(x: 0.29, y: 196, radius: 18, color: 0xFFD8DE, strength: 0.92),
        stars: 18, starsTo: 110,
        clouds: [Cloud(x: 0.56, y: 114, width: 74, height: 4, strength: 0.2),
                 Cloud(x: 0.94, y: 136, width: 56, height: 4, strength: 0.16),
                 Cloud(x: 0.12, y: 124, width: 46, height: 3.5, strength: 0.14)], cloud: 0xFFB6CC,
        birds: [(0.5, 140, 5), (0.535, 133, 4.5)],
        haze: 0xF2B0CC,
        ridges: roseHills)
    private static let roseHills: [Ridge] = [
        Ridge(y: 170, waves: [Wave(height: 20, turns: 5.2, from: 0.6), Wave(height: 9, turns: 11.3, from: 2.1), Wave(height: 3, turns: 27, from: 0.4)],
              color: 0x5C3A7A, mist: 0.05, mirrored: 1.29, rim: 0xFFC0D4, rimAt: 0.29),
        Ridge(y: 220, waves: [Wave(height: 24, turns: 3.7, from: 2.9), Wave(height: 8, turns: 9.1, from: 0.3), Wave(height: 3, turns: 23, from: 1.8)],
              color: 0x4A3070, mist: 0.03, mirrored: 1,
              pines: [(0.505, 11), (0.53, 15), (0.553, 12), (0.64, 12), (0.66, 16), (0.965, 15), (0.985, 19)], pine: 0x3A2660, house: 0.595, smoke: true),
        Ridge(y: 274, waves: [Wave(height: 20, turns: 4.4, from: 4.6), Wave(height: 7, turns: 12.7, from: 1.2)],
              color: 0x363062, mist: 0.03, mirrored: 1, rim: 0xF0B4D8,
              pines: [(0.05, 19), (0.078, 26), (0.103, 20), (0.45, 24), (0.475, 29)], pine: 0x2A2650),
        Ridge(y: 336, waves: [Wave(height: 16, turns: 3.1, from: 1.1), Wave(height: 5, turns: 10.3, from: 3.3)],
              color: 0x243052, mist: 0.03, mirrored: 1, rim: 0xD8A8D0,
              pines: [(0.02, 24), (0.05, 33), (0.078, 27)], pine: 0x1B2642),
    ]

    /// Terhelés: sharp ridges against a coral evening.
    static let peaks = PCLandscapeDrawing(
        height: 640,
        sky: [(0, 0x121A26), (90, 0x1C223C), (150, 0x3D2E4E), (214, 0x693C4C), (270, 0x8E4E48), (330, 0x4F384F), (640, 0x1B243A)],
        light: Light(x: 0.16, y: 262, radius: 190, color: 0xFC9870, strength: 0.48),
        sun: Light(x: 0.155, y: 262, radius: 20, color: 0xFFCCA4, strength: 0.7),
        stars: 10, starsTo: 130, starsClear: true,
        clouds: [Cloud(x: 0.86, y: 196, width: 70, height: 5, strength: 0.14),
                 Cloud(x: 0.3, y: 214, width: 60, height: 4, strength: 0.12),
                 Cloud(x: 0.97, y: 226, width: 60, height: 4, strength: 0.14)], cloud: 0xFAB096,
        birds: [(0.8, 176, 5), (0.84, 168, 4), (0.77, 166, 3.5)],
        ridges: peaksHills)
    private static let peaksHills: [Ridge] = [
        Ridge(y: 276, waves: [Wave(height: 40, turns: 5.1, from: 0.2), Wave(height: 17, turns: 12.3, from: 1.2), Wave(height: 5, turns: 29, from: 0.4)],
              color: 0x503E5E, mist: 0.08, sharp: true, slope: 0xFFB092),
        Ridge(y: 326, waves: [Wave(height: 30, turns: 6.6, from: 2.4), Wave(height: 12, turns: 15, from: 0.7), Wave(height: 4, turns: 33, from: 0)],
              color: 0x3C3550, mist: 0.1, sharp: true, slope: 0xF09684),
        Ridge(y: 388, waves: [Wave(height: 18, turns: 3.9, from: 4.1), Wave(height: 8, turns: 9.7, from: 1)],
              color: 0x282E48, mist: 0.08,
              pines: [(0.015, 14), (0.03, 17), (0.055, 25), (0.085, 20), (0.11, 14), (0.135, 10), (0.9, 13), (0.93, 18), (0.96, 24), (0.985, 17)], pine: 0x202640),
        Ridge(y: 452, waves: [Wave(height: 14, turns: 3, from: 0.8), Wave(height: 4, turns: 11, from: 2)],
              color: 0x1B243A, mist: 0.05),
    ]

    /// Regeneráció: a still lake, reeds and pines on its near shore.
    static let lake = PCLandscapeDrawing(
        height: 640,
        sky: [(0, 0x121A26), (90, 0x0E3240), (160, 0x1A4D5C), (226, 0x2D5C64), (280, 0x285863), (640, 0x102E36)],
        light: Light(x: 0.88, y: 232, radius: 150, color: 0xFFE2B2, strength: 0.26),
        sun: Light(x: 0.9, y: 236, radius: 14, color: 0xFFECC8, strength: 0.55),
        clouds: [Cloud(x: 0.12, y: 150, width: 90, height: 9, strength: 0.09),
                 Cloud(x: 0.74, y: 132, width: 110, height: 10, strength: 0.09),
                 Cloud(x: 0.93, y: 208, width: 60, height: 8, strength: 0.1),
                 Cloud(x: 0.06, y: 214, width: 50, height: 6, strength: 0.1)], cloud: 0xD6ECEC,
        birds: [(0.1, 196, 5), (0.145, 188, 4), (0.07, 186, 3.5)],
        ridges: lakeHills,
        water: Water(from: 334, to: 404, top: 0x306872, bottom: 0x1B4653, glint: 0.9),
        near: lakeShore,
        reeds: true)
    private static let lakeHills: [Ridge] = [
        Ridge(y: 262, waves: [Wave(height: 22, turns: 4.4, from: 0.9), Wave(height: 8, turns: 10.1, from: 2.6), Wave(height: 3, turns: 24, from: 0.4)],
              color: 0x285965, mist: 0.07),
        Ridge(y: 304, waves: [Wave(height: 18, turns: 3.6, from: 3.4), Wave(height: 7, turns: 9.4, from: 0.2)],
              color: 0x1F4B59, mist: 0.07,
              pines: [(0.02, 15), (0.04, 20), (0.065, 13), (0.78, 9), (0.8, 12), (0.82, 17), (0.845, 14), (0.93, 16), (0.955, 21), (0.98, 15)], pine: 0x1B4754),
    ]
    private static let lakeShore: [Ridge] = [
        Ridge(y: 410, waves: [Wave(height: 13, turns: 3.2, from: 2.2), Wave(height: 4, turns: 9.8, from: 0.6)],
              color: 0x143C45, mist: 0.05,
              pines: [(0.02, 30), (0.055, 38), (0.095, 29), (0.94, 31), (0.975, 40)], pine: 0x0B323B),
        Ridge(y: 468, waves: [Wave(height: 12, turns: 2.9, from: 0.3), Wave(height: 4, turns: 11.5, from: 1.4)],
              color: 0x102E36, mist: 0.03),
    ]

    /// Alvás: a violet night, the moon, a shooting star, fireflies.
    static let night = PCLandscapeDrawing(
        height: 640,
        sky: [(0, 0x121A26), (90, 0x191D40), (180, 0x28275B), (270, 0x3B3473), (330, 0x3A346E), (640, 0x171E38)],
        light: Light(x: 0.09, y: 236, radius: 150, color: 0xCEACFF, strength: 0.34),
        moon: (0.09, 236, 15),
        stars: 46, starsTo: 290, starsClear: true,
        shooting: (0.84, 196),
        milkyWay: true,
        ridges: nightHills,
        fireflies: 16)
    private static let nightHills: [Ridge] = [
        Ridge(y: 316, waves: [Wave(height: 18, turns: 4.7, from: 0.4), Wave(height: 8, turns: 10.9, from: 1.9), Wave(height: 3, turns: 25, from: 0.8)],
              color: 0x373265, mist: 0.07),
        Ridge(y: 356, waves: [Wave(height: 20, turns: 3.4, from: 2.7), Wave(height: 7, turns: 9.6, from: 0.5)],
              color: 0x2B2953, mist: 0.08),
        Ridge(y: 404, waves: [Wave(height: 16, turns: 4.1, from: 4.4), Wave(height: 6, turns: 11.9, from: 1)],
              color: 0x1F2343, mist: 0.07,
              pines: [(0.012, 11), (0.03, 15), (0.052, 22), (0.08, 17), (0.105, 12), (0.865, 12), (0.89, 16), (0.915, 24), (0.945, 19), (0.97, 13)], pine: 0x191D39, house: 0.14),
        Ridge(y: 458, waves: [Wave(height: 13, turns: 3, from: 1.3), Wave(height: 4, turns: 10.7, from: 3)],
              color: 0x171E38, mist: 0.04),
    ]
}
