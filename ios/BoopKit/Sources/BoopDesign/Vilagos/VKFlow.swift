import SwiftUI

/// A small chip under a row's title ("alvás, mozgás, pulzus"); `warn` in the worse colour.
public struct VKTag: Hashable, Sendable {
    public let text: String
    public let warn: Bool
    public init(_ text: String, warn: Bool = false) { self.text = text; self.warn = warn }
}

