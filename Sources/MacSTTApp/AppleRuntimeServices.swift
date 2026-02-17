import AppKit
import AVFoundation
import Speech
import MacSTTCore

final class MacPermissionService: PermissionService {
    func microphoneGranted() -> Bool {
        AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
    }

    func speechGranted() -> Bool {
        SFSpeechRecognizer.authorizationStatus() == .authorized
    }
}

final class MacClipboardService: ClipboardService {
    func write(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}

@MainActor
enum SpeechPermissionRequester {
    static func requestIfNeeded() async {
        if SFSpeechRecognizer.authorizationStatus() == .notDetermined {
            _ = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { _ in
                    continuation.resume()
                }
            }
        }

        if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
            _ = await withCheckedContinuation { continuation in
                AVCaptureDevice.requestAccess(for: .audio) { _ in
                    continuation.resume()
                }
            }
        }
    }
}

@MainActor
enum SystemSettingsNavigator {
    static func openPrivacySettings() {
        let candidates = [
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone",
            "x-apple.systempreferences:com.apple.preference.security?Privacy_SpeechRecognition",
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity"
        ]

        for candidate in candidates {
            if let url = URL(string: candidate), NSWorkspace.shared.open(url) {
                return
            }
        }

        NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/System Settings.app"))
    }
}

final class AppleLiveTranscriptionService: LiveTranscriptionService {
    enum ServiceError: Error {
        case recognizerUnavailable
        case audioEngineStartFailed
        case recordingFileFailed
    }

    private let audioEngine = AVAudioEngine()
    private let recognizer: SFSpeechRecognizer?

    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var tapInstalled = false
    private var previousTranscript = ""
    private var recordingFile: AVAudioFile?
    private var recordingFileURL: URL?

    init(locale: Locale = Locale(identifier: "zh-CN")) {
        recognizer = SFSpeechRecognizer(locale: locale)
    }

    func start(onSegment: @escaping (String) -> Void) throws {
        _ = stop()

        guard let recognizer, recognizer.isAvailable else {
            throw ServiceError.recognizerUnavailable
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        recognitionRequest = request
        previousTranscript = ""

        let inputNode = audioEngine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("macstt-\(UUID().uuidString)")
            .appendingPathExtension("caf")
        do {
            recordingFile = try AVAudioFile(forWriting: tempURL, settings: recordingFormat.settings)
            recordingFileURL = tempURL
        } catch {
            finishStreaming(cancelTask: true)
            throw ServiceError.recordingFileFailed
        }

        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { [weak self] buffer, _ in
            self?.recognitionRequest?.append(buffer)
            do {
                try self?.recordingFile?.write(from: buffer)
            } catch {
                // Keep live transcription running even if local recording write fails.
            }
        }
        tapInstalled = true

        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            finishStreaming(cancelTask: true)
            throw ServiceError.audioEngineStartFailed
        }

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }

            if let result {
                let current = result.bestTranscription.formattedString
                let delta = self.deltaText(from: current)
                if !delta.isEmpty {
                    onSegment(delta)
                }
                if result.isFinal {
                    self.finishStreaming(cancelTask: true)
                }
            }

            if error != nil {
                self.finishStreaming(cancelTask: true)
            }
        }
    }

    func stop() -> URL? {
        finishStreaming(cancelTask: true)
        previousTranscript = ""
        let completedURL = recordingFileURL
        recordingFile = nil
        recordingFileURL = nil
        return completedURL
    }

    private func finishStreaming(cancelTask: Bool) {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        if tapInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }

        recognitionRequest?.endAudio()
        recognitionRequest = nil

        if cancelTask {
            recognitionTask?.cancel()
        }
        recognitionTask = nil
    }

    private func deltaText(from current: String) -> String {
        if current.hasPrefix(previousTranscript) {
            let deltaStart = current.index(current.startIndex, offsetBy: previousTranscript.count)
            let delta = String(current[deltaStart...])
            previousTranscript = current
            return delta
        }

        previousTranscript = current
        return current
    }
}
