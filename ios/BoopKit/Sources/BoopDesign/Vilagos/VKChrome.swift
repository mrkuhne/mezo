import SwiftUI

/// The five tabs of the shell: Ma · Étel · Napló · Edzés · Test (Kavics experiment, `mezo-r36n9.435`: Étel is a
/// main page of its own; before it there were four).
public enum VKTab: String, CaseIterable, Sendable, Identifiable {
    case ma, etel, naplo, edzes, test
    public var id: String { rawValue }
    public var title: String {
        switch self { case .ma: "Ma"; case .etel: "Étel"; case .naplo: "Napló"; case .edzes: "Edzés"; case .test: "Test" }
    }
    public var symbol: String {
        switch self { case .ma: "sun.max.fill"; case .etel: "fork.knife"; case .naplo: "book.closed.fill"; case .edzes: "figure.run"; case .test: "heart.fill" }
    }
}
