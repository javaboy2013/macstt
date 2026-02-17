import AppKit
import SwiftUI
import MacSTTCore

@main
struct MacSTTMenuBarApp: App {
    @StateObject private var viewModel = MenuBarViewModel(store: SessionStore())

    var body: some Scene {
        MenuBarExtra("MacSTT", systemImage: "mic") {
            Text("状态: \(viewModel.displayState)")
            Button(viewModel.displayState == "Recording" ? "Stop" : "Start") {
                viewModel.onHotkeyPressed()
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
