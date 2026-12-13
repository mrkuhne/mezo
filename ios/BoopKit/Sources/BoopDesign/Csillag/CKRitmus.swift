import SwiftUI

/// One check-in opened up, in the Csillagkép look: the answers as fixed-width numbers in three columns, the optional
/// sentence, then what the watch said at that moment (pulzus · HRV · lépés · alvás). Same inputs as `VKCheckInDetail`.
public struct CKCheckInDetail: View {
    let heading: String, pending: Bool, answers: [CheckInDetailAnswer], note: String?, snapshot: CheckInSnapshotFigures

    public init(heading: String, pending: Bool, answers: [CheckInDetailAnswer], note: String?, snapshot: CheckInSnapshotFigures) {
        self.heading = heading; self.pending = pending; self.answers = answers; self.note = note; self.snapshot = snapshot
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Text(heading).ckLabel(CK.ink2)
                Spacer(minLength: 0)
                if pending {
                    Label("még a telefonon", systemImage: "icloud.slash").font(.caption).foregroundStyle(CK.ink3)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .topLeading), count: 3), alignment: .leading, spacing: 14) {
                ForEach(answers.indices, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(answers[i].value ?? "—").font(.ckFixed(24, .regular)).foregroundStyle(CK.ink)
                        Text(answers[i].label).font(.footnote).foregroundStyle(CK.ink3).lineLimit(1).minimumScaleFactor(0.8)
                        if let detail = answers[i].detail {
                            Text(detail).font(.footnote).foregroundStyle(CK.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            if let note, !note.isEmpty {
                Text("„\(note)”").font(.body).foregroundStyle(CK.ink).fixedSize(horizontal: false, vertical: true)
            }
            Rectangle().fill(CK.hairline).frame(height: 1)
            Text("Az órád ekkor").ckLabel()
            HStack(alignment: .top, spacing: 0) {
                cell(snapshot.hr.map(String.init) ?? "—", "pulzus", CK.rose)
                cell(snapshot.hrv.map { String(Int($0.rounded())) } ?? "—", snapshotHrvLabel(hrv: snapshot.hrv, usual: snapshot.hrvUsual), CK.mint)
                cell(snapshot.steps ?? "—", "lépés", CK.amber)
                cell(snapshotSleep(minutes: snapshot.sleepMinutes), "alvás", CK.sleep)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ckPanel(.lit, glow: CK.rose)
    }

    private func cell(_ value: String, _ label: String, _ hue: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value).font(.ckFixed(17, .medium)).foregroundStyle(CK.ink).lineLimit(1).minimumScaleFactor(0.7)
            HStack(spacing: 4) {
                Circle().fill(hue).frame(width: 5, height: 5).accessibilityHidden(true)
                Text(label).font(.caption).foregroundStyle(CK.ink3).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// One step on a horizontal path: the half-lines to its neighbours and the node between them. `before` / `after`
/// say whether the line on that side is drawn at all, `litBefore` / `litAfter` whether it is travelled.
public struct CKPathStep: View {
    let state: CKNode.State
    let hue: Color
    let before: Bool, after: Bool, litBefore: Bool, litAfter: Bool
    let selected: Bool

    public init(state: CKNode.State, hue: Color, before: Bool, after: Bool, litBefore: Bool, litAfter: Bool, selected: Bool = false) {
        self.state = state; self.hue = hue; self.before = before; self.after = after
        self.litBefore = litBefore; self.litAfter = litAfter; self.selected = selected
    }

    public var body: some View {
        HStack(spacing: 0) {
            half(before, litBefore)
            ZStack {
                if selected { Circle().strokeBorder(CK.ink.opacity(0.7), lineWidth: 1).frame(width: 30, height: 30) }
                CKNode(state, hue: hue, size: 16)
            }
            .frame(width: 30, height: 30)
            half(after, litAfter)
        }
        .accessibilityHidden(true)
    }

    private func half(_ draw: Bool, _ lit: Bool) -> some View {
        Rectangle().fill(draw ? (lit ? hue.opacity(0.75) : CK.hairline) : .clear).frame(height: 1.5)
    }
}
