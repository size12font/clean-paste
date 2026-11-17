import CleanPasteMacCore
import AppKit
import Combine
import Foundation

@MainActor
final class AppServices: ObservableObject {
    static let shared = AppServices()

    let previewModel: PreviewModel
    let launchAtLoginModel: LaunchAtLoginModel
    let controller: CleanPasteController
    private let hotkeyController: HotkeyController
    private let runtime: TargetAdaptiveClipboardRuntime

    private init() {
        let previewModel = PreviewModel()
        self.previewModel = previewModel
        self.launchAtLoginModel = LaunchAtLoginModel()
        let targetDetector = PasteTargetDetector()
        self.controller = CleanPasteController(
            targetDetector: targetDetector,
            previewModel: previewModel
        )
        self.hotkeyController = HotkeyController()
        self.runtime = TargetAdaptiveClipboardRuntime(
            controller: controller,
            targetDetector: targetDetector
        )
    }

    func start() {
        runtime.start()
        let registered = hotkeyController.start { [controller] in
            controller.cleanAndPaste()
        }
        if !registered {
            previewModel.apply(
                .failed("Command-Shift-V is already in use. Menu actions still work."),
                canonicalPaste: nil
            )
        }
    }

    func stop() {
        runtime.stop()
        hotkeyController.stop()
    }
}
