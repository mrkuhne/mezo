import SwiftUI

// E · Daily Print — the day as a printed newspaper page. The root and its bottom bar (a section index at the foot).

struct ConceptERoot: View {
    @EnvironmentObject private var lab: LabState
    var body: some View {
        Group {
            switch lab.tab {
            case .ma: EMaScreen()
            case .naplo: ENaploScreen()
            case .edzes: EEdzesScreen()
            case .test: ETestScreen()
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { EBar() }
    }
}

struct EBar: View {
    @EnvironmentObject private var lab: LabState
    @Environment(\.pal) private var pal

    var body: some View {
        VStack(spacing: 0) {
            ERule(weight: .thick)
            Button { lab.open(.boop) } label: {
                HStack(spacing: 12) {
                    BoopMark(state: .jelen, color: pal.ink).frame(width: 28, height: 28)
                    Text(Fx.askBoop).font(.serif(17, .regular, relativeTo: .callout)).italic().foregroundStyle(pal.ink)
                    Spacer()
                    Image(systemName: "arrow.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(pal.ink)
                }
                .padding(.horizontal, eMargin).frame(minHeight: 46).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Fx.askBoop).accessibilityHint(Fx.askBoopHint)
            ERule(weight: .hair)
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(LabTab.allCases) { tab in
                    let on = lab.tab == tab
                    Button { lab.tab = tab } label: {
                        VStack(spacing: 0) {
                            Rectangle().fill(on ? pal.ink : pal.hair).frame(height: on ? 3 : 1)
                            Text(tab.title).font(.system(size: 17, weight: on ? .bold : .regular, design: .serif))
                                .foregroundStyle(on ? pal.ink : pal.graphite).lineLimit(1).minimumScaleFactor(0.6)
                                .frame(maxWidth: .infinity, minHeight: 46)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityShowsLargeContentViewer { Text(tab.title) }
                }
                Button { lab.open(.capture) } label: {
                    Image(systemName: "plus").font(.system(size: 20, weight: .regular)).foregroundStyle(pal.ink)
                        .frame(width: 46, height: 46).overlay(Rectangle().strokeBorder(pal.ink, lineWidth: 1.5))
                        .frame(width: 54, height: 50).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Fx.captureLabel)
            }
            .padding(.leading, eMargin - 4).padding(.trailing, 10)
        }
        .background(pal.paper.ignoresSafeArea(edges: .bottom))
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}
