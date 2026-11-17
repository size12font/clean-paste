import AppKit
import Foundation

@MainActor
public final class TargetAdaptiveClipboardRuntime {
    private let controller: CleanPasteController
    private let clipboardMonitor: ClipboardMonitor
    private let targetDetector: PasteTargetDetecting
    private let notificationCenter: NotificationCenter
    private let targetPollingInterval: TimeInterval
    private let now: @MainActor () -> Date
    private var applicationActivationObserver: NSObjectProtocol?
    private var targetPollingTimer: Timer?
    private var lastListOutputMode: ListOutputMode?
    private var failedListOutputMode: ListOutputMode?
    private var retryNotBefore: Date?
    private var retryDelay: TimeInterval = 0
    private var runGeneration = 0
    private var adaptationListOutputMode: ListOutputMode?
    private var processedClipboardChangeDuringAdaptation = false
    private var mayRewriteCanonicalPaste = true

    public init(
        controller: CleanPasteController,
        clipboardMonitor: ClipboardMonitor = ClipboardMonitor(),
        targetDetector: PasteTargetDetecting,
        notificationCenter: NotificationCenter = NSWorkspace.shared.notificationCenter,
        targetPollingInterval: TimeInterval = 0.2,
        now: @escaping @MainActor () -> Date = { Date() }
    ) {
        self.controller = controller
        self.clipboardMonitor = clipboardMonitor
        self.targetDetector = targetDetector
        self.notificationCenter = notificationCenter
        self.targetPollingInterval = targetPollingInterval
        self.now = now
    }

    public func start() {
        stop()
        runGeneration &+= 1
        resetRetryState()
        let runGeneration = self.runGeneration
        clipboardMonitor.start { [weak self] snapshot in
            guard let self else { return }
            if self.adaptationListOutputMode != nil {
                self.processedClipboardChangeDuringAdaptation = true
            }
            let result: CleanPasteActionResult
            if let adaptationListOutputMode = self.adaptationListOutputMode {
                result = self.controller.cleanAutomatically(
                    snapshot,
                    listMode: adaptationListOutputMode
                )
            } else {
                result = self.controller.cleanAutomatically(snapshot)
            }
            if result.previewText != nil {
                self.mayRewriteCanonicalPaste = true
                if let adaptationListOutputMode = self.adaptationListOutputMode {
                    self.lastListOutputMode = adaptationListOutputMode
                }
                self.resetRetryState()
            } else {
                self.mayRewriteCanonicalPaste = false
            }
        }
        applicationActivationObserver = notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard self?.runGeneration == runGeneration else { return }
                self?.adaptClipboardToCurrentTarget()
            }
        }

        let timer = Timer(timeInterval: targetPollingInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard self?.runGeneration == runGeneration else { return }
                self?.adaptClipboardToCurrentTarget()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        targetPollingTimer = timer
        adaptClipboardToCurrentTarget()
    }

    public func stop() {
        runGeneration &+= 1
        clipboardMonitor.stop()
        if let applicationActivationObserver {
            notificationCenter.removeObserver(applicationActivationObserver)
            self.applicationActivationObserver = nil
        }
        targetPollingTimer?.invalidate()
        targetPollingTimer = nil
        lastListOutputMode = nil
        adaptationListOutputMode = nil
        processedClipboardChangeDuringAdaptation = false
        mayRewriteCanonicalPaste = true
        resetRetryState()
    }

    func adaptClipboardToCurrentTarget() {
        let listMode = targetDetector.currentListOutputMode()
        processedClipboardChangeDuringAdaptation = false
        adaptationListOutputMode = listMode
        clipboardMonitor.poll()
        adaptationListOutputMode = nil
        guard !processedClipboardChangeDuringAdaptation else { return }
        guard mayRewriteCanonicalPaste else { return }
        guard listMode != lastListOutputMode else { return }

        if let retryNotBefore,
           failedListOutputMode == listMode,
           now() < retryNotBefore {
            return
        }

        switch controller.prepareClipboard(for: listMode) {
        case .prepared:
            lastListOutputMode = listMode
            mayRewriteCanonicalPaste = true
            clipboardMonitor.acknowledgeCurrentClipboard()
            resetRetryState()
        case .noCanonicalPaste:
            lastListOutputMode = listMode
            mayRewriteCanonicalPaste = false
            resetRetryState()
        case .failed:
            scheduleRetry(for: listMode)
        }
    }

    private func scheduleRetry(for listMode: ListOutputMode) {
        if failedListOutputMode == listMode {
            retryDelay = min(retryDelay * 2, 5)
        } else {
            retryDelay = 0.4
        }
        failedListOutputMode = listMode
        retryNotBefore = now().addingTimeInterval(retryDelay)
    }

    private func resetRetryState() {
        failedListOutputMode = nil
        retryNotBefore = nil
        retryDelay = 0
    }
}
