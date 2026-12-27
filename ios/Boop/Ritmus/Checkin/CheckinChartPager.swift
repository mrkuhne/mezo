import SwiftUI
import BoopCore
import BoopDesign

/// One answer of the day on a chart page; tap → the check-in's detail.
struct CheckinChartDot: Identifiable, Equatable {
    let id: UUID
    let hour: Double
    let value: Int
}

