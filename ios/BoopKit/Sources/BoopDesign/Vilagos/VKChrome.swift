import SwiftUI

/// The four tabs of the new shell (spec §5.1).
public enum VKTab: String, CaseIterable, Sendable, Identifiable {
    case ma, etel, naplo, edzes, test
    public var id: String { rawValue }
    public var title: String {
        switch self { case .ma: "Ma"; case .etel: "Étel"; case .naplo: "Napló"; case .edzes: "Edzés"; case .test: "Test" }
    }
    public var symbol: String {
        switch self { case .ma: "sun.max"; case .etel: "fork.knife"; case .naplo: "book.closed"; case .edzes: "dumbbell"; case .test: "heart" }
    }
}
