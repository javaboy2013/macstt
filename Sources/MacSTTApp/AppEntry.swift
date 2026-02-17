import AppKit
import SwiftUI
import MacSTTCore

@main
struct MacSTTMenuBarApp: App {
    @StateObject private var viewModel: MenuBarViewModel
    private let hotkeyService: HotkeyService

    init() {
        let store = SessionStore(
            permissionService: MacPermissionService(),
            clipboardService: MacClipboardService()
        )
        let liveService = AppleLiveTranscriptionService()
        let vm = MenuBarViewModel(store: store, liveService: liveService)
        let hotkeys = HotkeyService()
        _viewModel = StateObject(wrappedValue: vm)
        hotkeyService = hotkeys

        do {
            try hotkeyService.registerDefaultHotkey {
                Task { @MainActor in
                    vm.onHotkeyPressed()
                }
            }
        } catch {
            print("Failed to register global hotkey: \(error)")
        }

        Task { @MainActor in
            await SpeechPermissionRequester.requestIfNeeded()
        }
    }

    var body: some Scene {
        MenuBarExtra("MacSTT", systemImage: "mic") {
            Text("状态: \(viewModel.displayState)")
            Text("快捷键: Cmd+Shift+R")
            Button(viewModel.displayState == "Recording" ? "Stop" : "Start") {
                viewModel.onHotkeyPressed()
            }
            if viewModel.shouldShowPermissionRecovery {
                Button("Open Privacy Settings") {
                    SystemSettingsNavigator.openPrivacySettings()
                }
            }
            Button("Enhance with Whisper") {
                Task {
                    await viewModel.enhanceNow()
                }
            }
            Divider()
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
        }
    }
}
