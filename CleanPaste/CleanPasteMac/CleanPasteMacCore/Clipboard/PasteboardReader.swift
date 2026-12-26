import AppKit
import Foundation

public protocol PasteboardReading: Sendable {
    /// Return nil if finding the count requires fetching a snapshot.
    var changeCount: Int? { get }
    func snapshot() -> PasteboardSnapshot
}

public extension PasteboardReading {
    var changeCount: Int? { nil }
}

public final class PasteboardReader: PasteboardReading, @unchecked Sendable {
    private let pasteboard: NSPasteboard

    public init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    public var changeCount: Int? { pasteboard.changeCount }

    public func snapshot() -> PasteboardSnapshot {
        let types = pasteboard.types ?? []
        var textualRepresentations: [String: String] = [:]
        for type in types {
            textualRepresentations[type.rawValue] = pasteboard.string(forType: type)
        }

        return PasteboardSnapshot(
            changeCount: pasteboard.changeCount,
            typeIdentifiers: types.map(\.rawValue),
            textualRepresentations: textualRepresentations
        )
    }
}
