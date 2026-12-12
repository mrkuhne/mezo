import SwiftUI

// C · Kinetic Line — the root and its bottom bar: an inverted bar, condensed tab names, the current one underlined in blue.

struct ConceptCRoot: View {
    @EnvironmentObject private var lab: LabState

    var body: some View {
        Group {
            switch lab.tab {
            case .ma: CMaScreen()
            case .naplo: CNaploScreen()
            case .edzes: CEdzesScreen()
            case .test: CTestScreen()
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { CBar() }
    }
}

struct CBar: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var base

    var body: some View {
        let p = base.cBand(.inverse)
        VStack(spacing: 0) {
            Button { lab.open(.boop) } label: {
                HStack(spacing: 12) {
                    BoopMark(state: .jelen, color: p.ink).frame(width: 28, height: 28)
                    Text(Fx.askBoop).font(.avenir(15, .medium, relativeTo: .callout)).foregroundStyle(p.ink)
                    Spacer()
                    CGlyph(kind: .mic, color: p.graphite, weight: 2).frame(width: 18, height: 18)
                }
                .padding(.horizontal, 22).frame(minHeight: 46).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Fx.askBoop).accessibilityHint(Fx.askBoopHint)
            Rectangle().fill(p.hair).frame(height: 1)
            HStack(spacing: 0) {
                ForEach(LabTab.allCases) { tab in
                    Button { lab.tab = tab } label: {
                        VStack(spacing: 0) {
                            Text(tab.title)
                                .font(.condensed(20, .heavy, relativeTo: .title3)).textCase(.uppercase).tracking(0.8)
                                .foregroundStyle(lab.tab == tab ? p.ink : p.graphite)
                                .lineLimit(1).minimumScaleFactor(0.5)
                                .padding(.horizontal, 5)
                                .frame(minHeight: 46)
                            Rectangle().fill(lab.tab == tab ? p.load : .clear).frame(height: 5)
                        }
                        .frame(maxWidth: .infinity).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(lab.tab == tab ? .isSelected : [])
                    .accessibilityShowsLargeContentViewer { Text(tab.title) }
                }
                Button { lab.open(.capture) } label: {
                    CGlyph(kind: .plus, color: p.paper, weight: 3).frame(width: 22, height: 22)
                        .frame(width: 46, height: 46).background(p.load).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Fx.captureLabel)
                .padding(.horizontal, 10)
            }
            .padding(.leading, 6)
        }
        .background(p.paper.ignoresSafeArea(edges: .bottom))
        .environment(\.pal, p)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}
