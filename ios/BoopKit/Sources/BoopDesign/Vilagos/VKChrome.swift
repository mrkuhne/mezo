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
