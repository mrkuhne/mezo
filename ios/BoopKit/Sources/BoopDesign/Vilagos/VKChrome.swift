import SwiftUI

/// The four tabs of the new shell (spec §5.1).
public enum VKTab: String, CaseIterable, Sendable, Identifiable {
    case ma, naplo, edzes, test
    public var id: String { rawValue }
    public var title: String {
        switch self { case .ma: "Ma"; case .naplo: "Napló"; case .edzes: "Edzés"; case .test: "Test" }
    }
    public var symbol: String {
        switch self { case .ma: "sun.max.fill"; case .naplo: "book.closed.fill"; case .edzes: "figure.run"; case .test: "heart.fill" }
    }
}

extension VKTab {
    /// The tab's outline glyph in the Living Atlas look (mezo-r36n9.415): the same four symbols the app already
    /// uses, drawn as lines while the tab is not selected (the selected tab keeps `symbol`).
    public var outlineSymbol: String {
        switch self {
        case .ma: "sun.max"
        case .naplo: "book.closed"
        case .edzes: "figure.run"
        case .test: "heart"
        }
    }
}
