import AppKit
import SwiftUI
import MacSTTCore

@main
struct MacSTTMenuBarApp: App {
    @StateObject private var viewModel: MenuBarViewModel
    private let hotkeyService: HotkeyService
    private let keyStore: APIKeyStore

    init() {
        let keys = KeychainStore()
        do {
            let bootstrapper = APIKeyBootstrapper(
                keyStore: keys,
                sources: [
                    EnvironmentVariableAPIKeySource(),
                    ShellProfileAPIKeySource()
                ]
            )
            _ = try bootstrapper.importIfNeeded()
        } catch {
            print("Failed to auto import API key: \(error)")
        }

        let cloudService = APIKeyBackedCloudEnhanceService(
            keyStore: keys,
            transport: URLSessionHTTPTransport()
        )
        let store = SessionStore(
            permissionService: MacPermissionService(),
            clipboardService: MacClipboardService(),
            cloudService: cloudService
        )
        let liveService = AppleLiveTranscriptionService()
        let vm = MenuBarViewModel(store: store, liveService: liveService)
        let hotkeys = HotkeyService()
        _viewModel = StateObject(wrappedValue: vm)
        hotkeyService = hotkeys
        keyStore = keys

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
        MenuBarExtra {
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
            Button("Set OpenAI API Key") {
                promptForAPIKey()
            }
            Button("Test OpenAI API Key") {
                Task {
                    await testAPIKey()
                }
            }
            Divider()
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
        } label: {
            // Keep icon + short text so the item remains discoverable in crowded menu bars.
            Label("STT", systemImage: "mic.fill")
                .labelStyle(.titleAndIcon)
                .symbolRenderingMode(.monochrome)
        }
        .menuBarExtraStyle(.menu)
    }

    private func promptForAPIKey() {
        let alert = NSAlert()
        alert.messageText = "Set OpenAI API Key"
        alert.informativeText = "Stored securely in macOS Keychain."
        alert.alertStyle = .informational

        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 24))
        if let existing = try? keyStore.readAPIKey() {
            field.stringValue = existing
        }

        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")

        let result = alert.runModal()
        guard result == .alertFirstButtonReturn else { return }

        let trimmed = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            showAlert(message: "API key cannot be empty.")
            return
        }

        do {
            try keyStore.save(apiKey: trimmed)
            showAlert(message: "API key saved.")
        } catch {
            showAlert(message: "Failed to save API key: \(error)")
        }
    }

    private func showAlert(message: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    @MainActor
    private func testAPIKey() async {
        let service = APIKeyBackedCloudEnhanceService(
            keyStore: keyStore,
            transport: URLSessionHTTPTransport()
        )

        do {
            _ = try await service.enhance("ping")
            showAlert(message: "API key is valid.")
        } catch let error as CloudEnhanceError {
            showAlert(message: message(for: error))
        } catch {
            showAlert(message: "Validation failed: \(error.localizedDescription)")
        }
    }

    private func message(for error: CloudEnhanceError) -> String {
        switch error {
        case .missingAPIKey:
            return "API key not found. Set or import OPENAI_API_KEY first."
        case .missingAudioFile:
            return "No recording file available for enhancement."
        case .unauthorized:
            return "API key is invalid."
        case .timeout:
            return "Request timed out."
        case .network:
            return "Network error. Check your connection and retry."
        case .unknown:
            return "Validation failed with an unknown error."
        }
    }
}
