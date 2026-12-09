import Foundation

/// The wizard's pages (spec §5a): twenty numbered steps, with the intro, three interstitials, the building loader and
/// the finale between them. One change to the approved order (ruling R6): the muscle tiers and the programme come
/// before the training-mode page, because that page edits the block the programme choice creates.
public enum RutinStep: String, CaseIterable, Sendable {
    case intro, rolad, ismerlek, cel, eletmod, edzes, sport, het, hangsuly, program, mezo, napok, izmok, hatas
    case etelKoz, etkezes, celok, kiegeszitok, receptek, kamra, menu, alvasKoz, alvas, jovahagy, epitem, kesz

    public static let flow: [RutinStep] = allCases
    static let numbered: [RutinStep] = [.rolad, .cel, .eletmod, .edzes, .sport, .het, .hangsuly, .program, .mezo, .napok, .izmok,
                                        .hatas, .etkezes, .celok, .kiegeszitok, .receptek, .kamra, .menu, .alvas, .jovahagy]
    public static let count = numbered.count

    /// 1…20 for a numbered step, nil for the pages in between.
    public var number: Int? { Self.numbered.firstIndex(of: self).map { $0 + 1 } }

    /// Where a saved draft reopens: its own page, never past the approve step (the loader and finale are not places).
    public static func resume(index: Int) -> Int {
        min(max(index, 0), flow.firstIndex(of: .jovahagy) ?? 0)
    }
}
