import SwiftUI

// B · the week as a row of seven catalogue numbers: letter above, number, a small mark below, the picked day underlined.

struct BWeekStrip<Mark: View>: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal
    let tab: LabTab
    /// Days after this index are inactive (future).
    var activeUpTo: Int = Fx.todayIndex
    @ViewBuilder var mark: (Int) -> Mark

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { i in
                let active = i <= activeUpTo
                let picked = lab.selectedDay(tab) == i
                Button { lab.select(day: i, on: tab) } label: {
                    VStack(spacing: 5) {
                        Text(Fx.weekLetters[i]).font(.avenir(10.5, .demi, relativeTo: .caption2)).textCase(.uppercase).tracking(1).lineLimit(1).minimumScaleFactor(0.6)
                            .foregroundStyle(active ? pal.graphite : pal.faint)
                        Text("\(Fx.weekNumbers[i])").font(.avenir(20, picked ? .medium : .regular, relativeTo: .title3))
                            .foregroundStyle(active ? pal.ink : pal.faint).lineLimit(1).minimumScaleFactor(0.6)
                        Rectangle().fill(picked ? pal.ink : .clear).frame(width: 18, height: 1)
                        mark(i).frame(height: 12)
                    }
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!active)
                .accessibilityLabel("\(LabState.dayNames[i]), \(Fx.weekNumbers[i]).")
                .accessibilityAddTraits(picked ? .isSelected : [])
            }
        }
        .padding(.horizontal, 17)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}
