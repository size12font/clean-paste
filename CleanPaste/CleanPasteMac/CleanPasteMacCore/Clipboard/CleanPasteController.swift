import ClipCore
import Combine
import Foundation

public enum CleanPasteActionResult: Equatable, Sendable {
    case cleaned(String)
    case pasted(String)
    case needsManualPaste(String)
    case failed(String)

    public var previewText: String? {
        switch self {
        case .cleaned(let text), .pasted(let text), .needsManualPaste(let text):
            text
        case .failed:
            nil
        }
    }
}

enum TargetClipboardPreparationResult: Equatable, Sendable {
    case prepared
    case noCanonicalPaste
    case failed
}

@MainActor
public final class CleanPasteController: ObservableObject {
    private let reader: PasteboardReading
    private let writer: CleanPasteboardWriting
    private let pasteSender: PasteSending
    private let permissionChecker: AccessibilityPermissionChecking
    private let targetDetector: PasteTargetDetecting
    private var didRequestAccessibilityAccess = false

    public let previewModel: PreviewModel

    public init(
        reader: PasteboardReading = PasteboardReader(),
        writer: CleanPasteboardWriting = CleanPasteboardWriter(),
        pasteSender: PasteSending = SyntheticPasteSender(),
        permissionChecker: AccessibilityPermissionChecking = AccessibilityPermissionModel(),
        targetDetector: PasteTargetDetecting = PasteTargetDetector(),
        previewModel: PreviewModel = PreviewModel()
    ) {
        self.reader = reader
        self.writer = writer
        self.pasteSender = pasteSender
        self.permissionChecker = permissionChecker
        self.targetDetector = targetDetector
        self.previewModel = previewModel
    }

    @discardableResult
    public func cleanClipboardNow() -> CleanPasteActionResult {
        clean(
            snapshot: reader.snapshot(),
            reportFailure: true,
            listMode: targetDetector.currentListOutputMode()
        )
    }

    @discardableResult
    public func cleanAutomatically(_ snapshot: PasteboardSnapshot) -> CleanPasteActionResult {
        clean(
            snapshot: snapshot,
            reportFailure: false,
            listMode: targetDetector.currentListOutputMode()
        )
    }

    @discardableResult
    func cleanAutomatically(
        _ snapshot: PasteboardSnapshot,
        listMode: ListOutputMode
    ) -> CleanPasteActionResult {
        clean(snapshot: snapshot, reportFailure: false, listMode: listMode)
    }

    private func clean(
        snapshot: PasteboardSnapshot,
        reportFailure: Bool,
        listMode: ListOutputMode
    ) -> CleanPasteActionResult {
        do {
            let result = try CleanPasteTransform.clean(snapshot.content)
            try writer.write(
                result.previewText,
                listMode: listMode
            )
            previewModel.apply(.cleaned, canonicalPaste: result)
            return .cleaned(result.previewText)
        } catch {
            let message = error.localizedDescription
            if reportFailure {
                previewModel.apply(.failed(message), canonicalPaste: nil)
            }
            return .failed(message)
        }
    }

    @discardableResult
    func prepareClipboard(for listMode: ListOutputMode) -> TargetClipboardPreparationResult {
        guard let canonicalPaste = previewModel.canonicalPaste else {
            return .noCanonicalPaste
        }

        do {
            try writer.write(
                canonicalPaste.previewText,
                listMode: listMode
            )
            if case .failed = previewModel.status {
                previewModel.apply(.cleaned, canonicalPaste: canonicalPaste)
            }
            return .prepared
        } catch {
            let message = error.localizedDescription
            if previewModel.status != .failed(message) {
                previewModel.apply(.failed(message), canonicalPaste: nil)
            }
            return .failed
        }
    }

    @discardableResult
    public func cleanAndPaste() -> CleanPasteActionResult {
        let cleanResult = cleanClipboardNow()
        guard let previewText = cleanResult.previewText else {
            return cleanResult
        }

        guard permissionChecker.isTrusted else {
            if !didRequestAccessibilityAccess {
                didRequestAccessibilityAccess = true
                permissionChecker.requestAccessPrompt()
            }
            previewModel.apply(.manualPasteRequired, canonicalPaste: previewModel.canonicalPaste)
            return .needsManualPaste(previewText)
        }

        if pasteSender.sendPaste() {
            previewModel.apply(.pasted, canonicalPaste: previewModel.canonicalPaste)
            return .pasted(previewText)
        }

        previewModel.apply(.manualPasteRequired, canonicalPaste: previewModel.canonicalPaste)
        return .needsManualPaste(previewText)
    }
}
