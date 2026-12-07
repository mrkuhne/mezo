import SwiftUI

/// One row of a day's timeline: the time, a lit disc with the glyph and a rail fading from the hue, the title and
/// the detail. `planned` draws a dashed empty disc.
public struct VKTimelineRow: View {
    let time: String
    let title: String
    let detail: String
    let color: Color
    let icon: String
    var planned: Bool
    var last: Bool
    public init(time: String, title: String, detail: String, color: Color, icon: String, planned: Bool = false, last: Bool = false) {
        self.time = time; self.title = title; self.detail = detail; self.color = color; self.icon = icon
        self.planned = planned; self.last = last
    }
    public var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(time).font(.footnote.weight(.medium)).monospacedDigit().foregroundStyle(VK.ink3)
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(width: 52, alignment: .trailing).padding(.top, 10)
            VStack(spacing: 0) {
                ZStack {
                    if planned {
                        Circle().strokeBorder(VK.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                    } else {
                        Circle().fill(color.opacity(0.25))
                        Circle().fill(color).frame(width: 30, height: 30).blur(radius: 10).opacity(0.5)
                    }
                    Image(systemName: icon).font(.system(size: 13, weight: .bold)).foregroundStyle(planned ? VK.ink3 : color)
                }
                .frame(width: 34, height: 34)
                if !last {
                    Rectangle().fill(LinearGradient(colors: [color.opacity(0.35), VK.hairline], startPoint: .top, endPoint: .bottom))
                        .frame(width: 2).frame(maxHeight: .infinity)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(planned ? VK.ink2 : VK.ink)
                if !detail.isEmpty {
                    Text(detail).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 6).padding(.bottom, last ? 8 : 18)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8).padding(.top, 6)
        .accessibilityElement(children: .combine)
    }
}
