import XCTest
import ClipCore
@testable import CleanPasteMacCore

final class TargetAdaptiveClipboardRuntimeTests: XCTestCase {
    @MainActor
    func testFailedTargetRewriteRetriesAfterBackoff() {
        let reader = RuntimeReader(snapshot: PasteboardSnapshot(changeCount: 1, typeIdentifiers: []))
        let writer = FailingThenSucceedingWriter()
        let detector = CountingTargetDetector(mode: .semanticLists)
        let clock = RuntimeClock()
        let controller = CleanPasteController(
            reader: reader,
            writer: writer,
            pasteSender: RuntimePasteSender(),
            permissionChecker: RuntimePermissionChecker(),
            targetDetector: detector,
            previewModel: PreviewModel(canonicalPaste: canonicalPaste())
        )
        let runtime = TargetAdaptiveClipboardRuntime(
            controller: controller,
            clipboardMonitor: ClipboardMonitor(reader: reader),
            targetDetector: detector,
            notificationCenter: NotificationCenter(),
            targetPollingInterval: 0.2,
            now: { clock.now() }
        )

        runtime.adaptClipboardToCurrentTarget()
        runtime.adaptClipboardToCurrentTarget()
        clock.advance(by: 0.4)
        runtime.adaptClipboardToCurrentTarget()

        XCTAssertEqual(writer.modes, [.semanticLists, .semanticLists])
        XCTAssertEqual(detector.observationCount, 3)
        XCTAssertEqual(controller.previewModel.status, .cleaned)
    }

    @MainActor
    func testAdaptationUsesSingleTargetObservationForOneRewrite() {
        let reader = RuntimeReader(snapshot: PasteboardSnapshot(changeCount: 1, typeIdentifiers: []))
        let writer = FailingThenSucceedingWriter(failFirstWrite: false)
        let detector = CountingTargetDetector(mode: .semanticLists)
        let controller = CleanPasteController(
            reader: reader,
            writer: writer,
            pasteSender: RuntimePasteSender(),
            permissionChecker: RuntimePermissionChecker(),
            targetDetector: detector,
            previewModel: PreviewModel(canonicalPaste: canonicalPaste())
        )
        let runtime = TargetAdaptiveClipboardRuntime(
            controller: controller,
            clipboardMonitor: ClipboardMonitor(reader: reader),
            targetDetector: detector,
            notificationCenter: NotificationCenter(),
            targetPollingInterval: 60
        )

        runtime.adaptClipboardToCurrentTarget()

        XCTAssertEqual(writer.modes, [.semanticLists])
        XCTAssertEqual(detector.observationCount, 1)
    }

    @MainActor
    func testUnchangedTargetDoesNotRewriteClipboardAgain() {
        let reader = RuntimeReader(snapshot: PasteboardSnapshot(changeCount: 1, typeIdentifiers: []))
        let writer = FailingThenSucceedingWriter(failFirstWrite: false)
        let detector = CountingTargetDetector(mode: .literalMarkers)
        let controller = CleanPasteController(
            reader: reader,
            writer: writer,
            pasteSender: RuntimePasteSender(),
            permissionChecker: RuntimePermissionChecker(),
            targetDetector: detector,
            previewModel: PreviewModel(canonicalPaste: canonicalPaste())
        )
        let runtime = TargetAdaptiveClipboardRuntime(
            controller: controller,
            clipboardMonitor: ClipboardMonitor(reader: reader),
            targetDetector: detector,
            notificationCenter: NotificationCenter(),
            targetPollingInterval: 60
        )

        runtime.adaptClipboardToCurrentTarget()
        runtime.adaptClipboardToCurrentTarget()

        XCTAssertEqual(writer.modes, [.literalMarkers])
    }

    @MainActor
    func testTargetAdaptationProcessesPendingCopyBeforeRewritingClipboard() {
        let reader = RuntimeReader(snapshot: PasteboardSnapshot(
            changeCount: 1,
            typeIdentifiers: [PasteboardTypeIdentifier.plainText],
            plainText: "Original"
        ))
        let writer = FailingThenSucceedingWriter(failFirstWrite: false)
        let detector = CountingTargetDetector(mode: .literalMarkers)
        let controller = CleanPasteController(
            reader: reader,
            writer: writer,
            pasteSender: RuntimePasteSender(),
            permissionChecker: RuntimePermissionChecker(),
            targetDetector: detector,
            previewModel: PreviewModel(canonicalPaste: canonicalPaste())
        )
        let runtime = TargetAdaptiveClipboardRuntime(
            controller: controller,
            clipboardMonitor: ClipboardMonitor(reader: reader),
            targetDetector: detector,
            notificationCenter: NotificationCenter(),
            targetPollingInterval: 60
        )
        runtime.start()
        defer { runtime.stop() }
        writer.reset()
        detector.resetObservationCount()

        reader.storedSnapshot = PasteboardSnapshot(
            changeCount: 2,
            typeIdentifiers: [PasteboardTypeIdentifier.plainText],
            plainText: "**New copy**"
        )
        detector.mode = .semanticLists

        runtime.adaptClipboardToCurrentTarget()
        runtime.adaptClipboardToCurrentTarget()

        XCTAssertFalse(writer.writes.contains("1. First\n2. Second"))
        XCTAssertEqual(writer.writes, ["New copy"])
        XCTAssertEqual(writer.modes, [.semanticLists])
        XCTAssertEqual(detector.observationCount, 2)
    }

    @MainActor
    func testFailedAutomaticCleanDoesNotRewriteStaleCanonicalPaste() {
        let reader = RuntimeReader(snapshot: PasteboardSnapshot(
            changeCount: 1,
            typeIdentifiers: [PasteboardTypeIdentifier.plainText],
            plainText: "Original"
        ))
        let writer = FailingThenSucceedingWriter(failFirstWrite: false)
        let detector = CountingTargetDetector(mode: .literalMarkers)
        let controller = CleanPasteController(
            reader: reader,
            writer: writer,
            pasteSender: RuntimePasteSender(),
            permissionChecker: RuntimePermissionChecker(),
            targetDetector: detector,
            previewModel: PreviewModel(canonicalPaste: canonicalPaste())
        )
        let runtime = TargetAdaptiveClipboardRuntime(
            controller: controller,
            clipboardMonitor: ClipboardMonitor(reader: reader),
            targetDetector: detector,
            notificationCenter: NotificationCenter(),
            targetPollingInterval: 60
        )
        runtime.start()
        defer { runtime.stop() }
        writer.reset()

        reader.storedSnapshot = PasteboardSnapshot(
            changeCount: 2,
            typeIdentifiers: ["public.png"]
        )
        detector.mode = .semanticLists

        runtime.adaptClipboardToCurrentTarget()
        runtime.adaptClipboardToCurrentTarget()

        XCTAssertTrue(writer.writes.isEmpty)
    }

    @MainActor
    func testQueuedActivationDoesNotAdaptAfterRuntimeStops() async {
        let notificationCenter = NotificationCenter()
        let reader = RuntimeReader(snapshot: PasteboardSnapshot(changeCount: 1, typeIdentifiers: []))
        let writer = FailingThenSucceedingWriter(failFirstWrite: false)
        let detector = CountingTargetDetector(mode: .literalMarkers)
        let controller = CleanPasteController(
            reader: reader,
            writer: writer,
            pasteSender: RuntimePasteSender(),
            permissionChecker: RuntimePermissionChecker(),
            targetDetector: detector,
            previewModel: PreviewModel(canonicalPaste: canonicalPaste())
        )
        let runtime = TargetAdaptiveClipboardRuntime(
            controller: controller,
            clipboardMonitor: ClipboardMonitor(reader: reader),
            targetDetector: detector,
            notificationCenter: notificationCenter,
            targetPollingInterval: 60
        )
        runtime.start()
        writer.reset()
        detector.mode = .semanticLists

        notificationCenter.post(name: NSWorkspace.didActivateApplicationNotification, object: nil)
        runtime.stop()
        await Task.yield()

        XCTAssertTrue(writer.writes.isEmpty)
    }

    private func canonicalPaste() -> CanonicalPaste {
        CanonicalPaste(
            previewText: "1. First\n2. Second",
            sourceFlavor: .plainText,
            observedTypeIdentifiers: [PasteboardTypeIdentifier.plainText],
            transformVersion: CleanPasteTransform.version
        )
    }
}

private final class RuntimeReader: PasteboardReading, @unchecked Sendable {
    var storedSnapshot: PasteboardSnapshot

    init(snapshot: PasteboardSnapshot) {
        self.storedSnapshot = snapshot
    }

    func snapshot() -> PasteboardSnapshot { storedSnapshot }
}

@MainActor
private final class CountingTargetDetector: PasteTargetDetecting {
    var mode: ListOutputMode
    private(set) var observationCount = 0

    init(mode: ListOutputMode) {
        self.mode = mode
    }

    func currentListOutputMode() -> ListOutputMode {
        observationCount += 1
        return mode
    }

    func resetObservationCount() {
        observationCount = 0
    }
}

private final class FailingThenSucceedingWriter: CleanPasteboardWriting, @unchecked Sendable {
    private var remainingFailures: Int
    private(set) var writes: [String] = []
    private(set) var modes: [ListOutputMode] = []

    init(failFirstWrite: Bool = true) {
        remainingFailures = failFirstWrite ? 1 : 0
    }

    func write(_ text: String, listMode: ListOutputMode) throws {
        writes.append(text)
        modes.append(listMode)
        if remainingFailures > 0 {
            remainingFailures -= 1
            throw PasteboardWriteError.writeFailed
        }
    }

    func reset() {
        writes = []
        modes = []
    }
}

private struct RuntimePasteSender: PasteSending {
    func sendPaste() -> Bool { false }
}

private struct RuntimePermissionChecker: AccessibilityPermissionChecking {
    var isTrusted: Bool { false }
    func requestAccessPrompt() {}
}

@MainActor
private final class RuntimeClock {
    private var current = Date(timeIntervalSince1970: 0)

    func now() -> Date { current }

    func advance(by interval: TimeInterval) {
        current.addTimeInterval(interval)
    }
}
