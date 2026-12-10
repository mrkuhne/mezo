import Foundation

/// One run through a check-in's questions (mezo-r36n9.340 spec §5.3/§5.7): the current item and dial value, the pain
/// gate and chips, going back with the answers kept, skipping, „Most csak ennyi". A value type, so the moment check-in
/// and the evening close share it and it is tested without a screen.
public struct QuestionFlow: Equatable, Sendable {
    /// What one item got.
    public struct Answer: Equatable, Sendable {
        /// The dial value; nil = skipped, or pain answered „Nem".
        public var value: Int?
        /// Pain only: the gate's answer (nil when skipped).
        public var painYes: Bool?
        /// Pain regions / craving kinds picked.
        public var picked: [String]
        public var skipped: Bool

        public init(value: Int?, painYes: Bool? = nil, picked: [String] = [], skipped: Bool = false) {
            self.value = value; self.painYes = painYes; self.picked = picked; self.skipped = skipped
        }
    }

    public let questions: [CheckInQuestion]
    public private(set) var index = 0
    /// The dial's value on the current item.
    public private(set) var value: Int
    /// Pain: „Igen" was tapped on the gate (the regions and the dial show).
    public private(set) var painYes = false
    /// Chips picked on the current item.
    public private(set) var picked: [String] = []
    public private(set) var answers: [String: Answer] = [:]
    private let startValues: [String: Int]

    public init(questions: [CheckInQuestion], startValues: [String: Int]) {
        self.questions = questions
        self.startValues = startValues
        value = questions.first.map { startValues[$0.key] ?? 5 } ?? 5
    }

    public var current: CheckInQuestion? { questions.indices.contains(index) ? questions[index] : nil }
    public var isLast: Bool { index >= questions.count - 1 }
    /// „Most csak ennyi" is offered from the second item.
    public var canQuickExit: Bool { index >= 1 }
    public var canGoBack: Bool { index > 0 }
    /// Pain before „Igen": only the Nem / Igen gate shows.
    public var showsPainGate: Bool { current?.kind == .pain && !painYes }

    public mutating func setValue(_ v: Int) { value = max(1, min(10, v)) }

    public mutating func togglePick(_ id: String) {
        if let i = picked.firstIndex(of: id) { picked.remove(at: i) } else { picked.append(id) }
    }

    public mutating func painYesTapped() { painYes = true }

    /// *Tovább*: keeps the dial value (and chips). Returns true when that was the last item.
    @discardableResult
    public mutating func next() -> Bool {
        guard let q = current else { return true }
        answers[q.key] = Answer(value: value, painYes: q.kind == .pain ? true : nil, picked: picked)
        return advance()
    }

    /// Pain gate *Nem*: no regions, no intensity.
    @discardableResult
    public mutating func painNo() -> Bool {
        guard let q = current else { return true }
        answers[q.key] = Answer(value: nil, painYes: false)
        return advance()
    }

    /// *Kihagyom*: asked, not answered.
    @discardableResult
    public mutating func skip() -> Bool {
        guard let q = current else { return true }
        answers[q.key] = Answer(value: nil, skipped: true)
        return advance()
    }

    /// The previous item with what it got (the current item's unsaved dial is kept for when he comes back).
    public mutating func back() {
        guard index > 0, let q = current else { return }
        if answers[q.key] == nil {
            // a value only moved, never confirmed, is remembered as where to start again
            pending[q.key] = Answer(value: value, painYes: painYes ? true : nil, picked: picked)
        }
        index -= 1
        restore()
    }

    /// Remembered positions of items left with *back* before being confirmed.
    private var pending: [String: Answer] = [:]

    private mutating func advance() -> Bool {
        if isLast { return true }
        index += 1
        restore()
        return false
    }

    private mutating func restore() {
        guard let q = current else { return }
        let a = answers[q.key] ?? pending[q.key]
        value = a?.value ?? startValues[q.key] ?? 5
        painYes = q.kind == .pain && a?.painYes == true
        picked = a?.picked ?? []
    }

    // MARK: - What it saves

    /// The keys shown so far, in ask order (asked + no answer = skipped; not reached = not asked).
    public var askedItems: [String] { questions.map(\.key).filter { answers[$0] != nil } }
    /// What a „Most csak ennyi" sends as asked: every answered or skipped item plus the one on screen (it was shown).
    public var shownItems: [String] {
        let here = current?.key
        return questions.map(\.key).filter { answers[$0] != nil || $0 == here }
    }

    /// Scale values by item id (pain's intensity is separate).
    public var values: [String: Int] {
        var out: [String: Int] = [:]
        for q in questions where q.kind != .pain { if let v = answers[q.key]?.value { out[q.key] = v } }
        return out
    }

    public var pain: Bool? { answers["pain"]?.painYes }
    public var painRegions: [String] { answers["pain"]?.painYes == true ? answers["pain"]?.picked ?? [] : [] }
    public var painIntensity: Int? { answers["pain"]?.painYes == true ? answers["pain"]?.value : nil }
    public var cravingKinds: [String] { answers["craving"]?.value == nil ? [] : answers["craving"]?.picked ?? [] }
}
