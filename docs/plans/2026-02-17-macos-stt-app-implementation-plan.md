# macOS STT App Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build a macOS 14+ menu bar speech-to-text app that transcribes Mandarin in real time with offline-first behavior and manual Whisper enhancement.

**Architecture:** Keep UI thin and move behavior into a testable core module. Use a deterministic session state machine that coordinates permissions, recording, local transcription, clipboard copy, and optional cloud enhancement. Treat cloud enhancement as non-destructive: local transcript remains authoritative unless enhancement succeeds.

**Tech Stack:** Swift 5.10, SwiftUI, AppKit (`MenuBarExtra` + status items), AVFoundation, Speech, URLSession, Security (Keychain), XCTest

---

Skill references to apply during execution: `@test-driven-development`, `@systematic-debugging`, `@verification-before-completion`.

## Pre-Task Setup (one-time)

Run these commands before Task 1:

```bash
swift package init --name MacSTT --type executable
mkdir -p Sources/MacSTTCore Sources/MacSTTApp Tests/MacSTTCoreTests
mv Sources/main.swift Sources/MacSTTApp/main.swift
```

Expected: `Package.swift` exists and `swift test` can run (even with zero tests).

### Task 1: Session State Machine

**Files:**
- Modify: `Package.swift`
- Create: `Sources/MacSTTCore/SessionStore.swift`
- Create: `Tests/MacSTTCoreTests/SessionStoreTests.swift`

**Step 1: Write the failing test**

```swift
import XCTest
@testable import MacSTTCore

final class SessionStoreTests: XCTestCase {
    func test_start_fromIdle_entersRecording() {
        let store = SessionStore()
        XCTAssertEqual(store.state, .idle)

        store.startLocal()

        XCTAssertEqual(store.state, .recording)
    }
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter SessionStoreTests/test_start_fromIdle_entersRecording -v`
Expected: FAIL with compile error like `Cannot find 'SessionStore' in scope`.

**Step 3: Write minimal implementation**

```swift
import Foundation

public final class SessionStore {
    public enum State: Equatable {
        case idle
        case recording
        case readyLocal(String)
        case enhancing
        case readyEnhanced(String)
        case error(String)
    }

    public private(set) var state: State = .idle

    public init() {}

    public func startLocal() {
        state = .recording
    }
}
```

Also update `Package.swift` to add `MacSTTCore` target and test target:

```swift
// in targets
.target(name: "MacSTTCore"),
.executableTarget(name: "MacSTTApp", dependencies: ["MacSTTCore"]),
.testTarget(name: "MacSTTCoreTests", dependencies: ["MacSTTCore"])
```

**Step 4: Run test to verify it passes**

Run: `swift test --filter SessionStoreTests/test_start_fromIdle_entersRecording -v`
Expected: PASS.

**Step 5: Commit**

```bash
git add Package.swift Sources/MacSTTCore/SessionStore.swift Tests/MacSTTCoreTests/SessionStoreTests.swift
git commit -m "feat: add initial session state machine"
```

### Task 2: Permission Gate Logic

**Files:**
- Create: `Sources/MacSTTCore/PermissionService.swift`
- Modify: `Sources/MacSTTCore/SessionStore.swift`
- Create: `Tests/MacSTTCoreTests/PermissionServiceTests.swift`

**Step 1: Write the failing test**

```swift
import XCTest
@testable import MacSTTCore

final class PermissionServiceTests: XCTestCase {
    func test_start_whenDenied_setsErrorState() {
        let permission = StubPermissionService(micGranted: false, speechGranted: true)
        let store = SessionStore(permissionService: permission)

        store.startRequested()

        XCTAssertEqual(store.state, .error("Microphone permission denied"))
    }
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter PermissionServiceTests/test_start_whenDenied_setsErrorState -v`
Expected: FAIL with missing `StubPermissionService` or initializer.

**Step 3: Write minimal implementation**

```swift
public protocol PermissionService {
    func microphoneGranted() -> Bool
    func speechGranted() -> Bool
}

public struct StubPermissionService: PermissionService {
    public let micGranted: Bool
    public let speechGranted: Bool

    public init(micGranted: Bool, speechGranted: Bool) {
        self.micGranted = micGranted
        self.speechGranted = speechGranted
    }

    public func microphoneGranted() -> Bool { micGranted }
    public func speechGranted() -> Bool { speechGranted }
}
```

Add `startRequested()` in `SessionStore`:

```swift
public func startRequested() {
    guard permissionService.microphoneGranted() else {
        state = .error("Microphone permission denied")
        return
    }
    guard permissionService.speechGranted() else {
        state = .error("Speech recognition permission denied")
        return
    }
    state = .recording
}
```

**Step 4: Run test to verify it passes**

Run: `swift test --filter PermissionServiceTests/test_start_whenDenied_setsErrorState -v`
Expected: PASS.

**Step 5: Commit**

```bash
git add Sources/MacSTTCore/PermissionService.swift Sources/MacSTTCore/SessionStore.swift Tests/MacSTTCoreTests/PermissionServiceTests.swift
git commit -m "feat: add permission gate for start flow"
```

### Task 3: Transcript Buffer and Stop-to-Clipboard Behavior

**Files:**
- Create: `Sources/MacSTTCore/ClipboardService.swift`
- Modify: `Sources/MacSTTCore/SessionStore.swift`
- Create: `Tests/MacSTTCoreTests/TranscriptFlowTests.swift`

**Step 1: Write the failing test**

```swift
import XCTest
@testable import MacSTTCore

final class TranscriptFlowTests: XCTestCase {
    func test_stop_writesTranscript_toClipboard() {
        let clipboard = SpyClipboardService()
        let store = SessionStore(
            permissionService: StubPermissionService(micGranted: true, speechGranted: true),
            clipboardService: clipboard
        )

        store.startRequested()
        store.appendPartial("你好")
        store.appendPartial("世界")
        store.stopLocal()

        XCTAssertEqual(clipboard.lastValue, "你好世界")
        XCTAssertEqual(store.state, .readyLocal("你好世界"))
    }
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter TranscriptFlowTests/test_stop_writesTranscript_toClipboard -v`
Expected: FAIL with missing methods/services.

**Step 3: Write minimal implementation**

```swift
public protocol ClipboardService {
    func write(_ text: String)
}

public final class SpyClipboardService: ClipboardService {
    public private(set) var lastValue: String?
    public init() {}
    public func write(_ text: String) { lastValue = text }
}
```

Add to `SessionStore`:

```swift
private var buffer = ""

public func appendPartial(_ text: String) {
    guard case .recording = state else { return }
    buffer += text
}

public func stopLocal() {
    let finalText = buffer
    clipboardService.write(finalText)
    state = .readyLocal(finalText)
    buffer = ""
}
```

**Step 4: Run test to verify it passes**

Run: `swift test --filter TranscriptFlowTests/test_stop_writesTranscript_toClipboard -v`
Expected: PASS.

**Step 5: Commit**

```bash
git add Sources/MacSTTCore/ClipboardService.swift Sources/MacSTTCore/SessionStore.swift Tests/MacSTTCoreTests/TranscriptFlowTests.swift
git commit -m "feat: copy local transcript to clipboard on stop"
```

### Task 4: Cloud Enhancement (Manual and Non-Destructive)

**Files:**
- Create: `Sources/MacSTTCore/CloudEnhanceService.swift`
- Modify: `Sources/MacSTTCore/SessionStore.swift`
- Create: `Tests/MacSTTCoreTests/CloudEnhanceTests.swift`

**Step 1: Write the failing test**

```swift
import XCTest
@testable import MacSTTCore

final class CloudEnhanceTests: XCTestCase {
    func test_enhanceFailure_keepsLocalTranscript() async throws {
        let cloud = StubCloudEnhanceService(result: .failure(CloudEnhanceError.network))
        let store = SessionStore(
            permissionService: StubPermissionService(micGranted: true, speechGranted: true),
            clipboardService: SpyClipboardService(),
            cloudService: cloud
        )

        store.startRequested()
        store.appendPartial("今天天气")
        store.stopLocal()
        await store.enhanceCurrentTranscript()

        XCTAssertEqual(store.state, .readyLocal("今天天气"))
    }
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter CloudEnhanceTests/test_enhanceFailure_keepsLocalTranscript -v`
Expected: FAIL with missing cloud service and async APIs.

**Step 3: Write minimal implementation**

```swift
public enum CloudEnhanceError: Error {
    case network
    case unauthorized
    case timeout
    case unknown
}

public protocol CloudEnhanceService {
    func enhance(_ text: String) async throws -> String
}

public struct StubCloudEnhanceService: CloudEnhanceService {
    public let result: Result<String, CloudEnhanceError>
    public init(result: Result<String, CloudEnhanceError>) { self.result = result }

    public func enhance(_ text: String) async throws -> String {
        switch result {
        case .success(let value): return value
        case .failure(let err): throw err
        }
    }
}
```

Add to `SessionStore`:

```swift
public func enhanceCurrentTranscript() async {
    guard case .readyLocal(let local) = state else { return }
    state = .enhancing
    do {
        let enhanced = try await cloudService.enhance(local)
        clipboardService.write(enhanced)
        state = .readyEnhanced(enhanced)
    } catch {
        state = .readyLocal(local)
    }
}
```

**Step 4: Run test to verify it passes**

Run: `swift test --filter CloudEnhanceTests/test_enhanceFailure_keepsLocalTranscript -v`
Expected: PASS.

**Step 5: Commit**

```bash
git add Sources/MacSTTCore/CloudEnhanceService.swift Sources/MacSTTCore/SessionStore.swift Tests/MacSTTCoreTests/CloudEnhanceTests.swift
git commit -m "feat: add manual cloud enhancement with safe fallback"
```

### Task 5: Whisper HTTP Client and Error Mapping

**Files:**
- Create: `Sources/MacSTTCore/WhisperClient.swift`
- Create: `Tests/MacSTTCoreTests/WhisperClientTests.swift`

**Step 1: Write the failing test**

```swift
import XCTest
@testable import MacSTTCore

final class WhisperClientTests: XCTestCase {
    func test_map401_toUnauthorized() async {
        let transport = StubHTTPTransport(statusCode: 401, body: Data())
        let client = WhisperClient(apiKey: "k", transport: transport)

        do {
            _ = try await client.enhance("hello")
            XCTFail("Expected unauthorized")
        } catch let err as CloudEnhanceError {
            XCTAssertEqual(err, .unauthorized)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter WhisperClientTests/test_map401_toUnauthorized -v`
Expected: FAIL with missing `WhisperClient`.

**Step 3: Write minimal implementation**

```swift
public protocol HTTPTransport {
    func post(url: URL, headers: [String: String], body: Data) async throws -> (Int, Data)
}

public struct WhisperClient: CloudEnhanceService {
    private let apiKey: String
    private let transport: HTTPTransport

    public init(apiKey: String, transport: HTTPTransport) {
        self.apiKey = apiKey
        self.transport = transport
    }

    public func enhance(_ text: String) async throws -> String {
        let url = URL(string: "https://api.openai.com/v1/audio/transcriptions")!
        let body = Data(text.utf8)
        let (status, responseBody) = try await transport.post(
            url: url,
            headers: ["Authorization": "Bearer \(apiKey)"],
            body: body
        )

        if status == 401 { throw CloudEnhanceError.unauthorized }
        if status >= 500 { throw CloudEnhanceError.network }
        if let parsed = String(data: responseBody, encoding: .utf8), !parsed.isEmpty {
            return parsed
        }
        throw CloudEnhanceError.unknown
    }
}
```

**Step 4: Run test to verify it passes**

Run: `swift test --filter WhisperClientTests/test_map401_toUnauthorized -v`
Expected: PASS.

**Step 5: Commit**

```bash
git add Sources/MacSTTCore/WhisperClient.swift Tests/MacSTTCoreTests/WhisperClientTests.swift
git commit -m "feat: add whisper client with status-based error mapping"
```

### Task 6: Keychain-backed API Key Storage

**Files:**
- Create: `Sources/MacSTTCore/KeychainStore.swift`
- Create: `Tests/MacSTTCoreTests/KeychainStoreTests.swift`

**Step 1: Write the failing test**

```swift
import XCTest
@testable import MacSTTCore

final class KeychainStoreTests: XCTestCase {
    func test_roundTrip_saveAndRead() throws {
        let store = InMemoryKeychainStore()
        try store.save(apiKey: "abc")
        XCTAssertEqual(try store.readAPIKey(), "abc")
    }
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter KeychainStoreTests/test_roundTrip_saveAndRead -v`
Expected: FAIL with missing `InMemoryKeychainStore`.

**Step 3: Write minimal implementation**

```swift
public protocol APIKeyStore {
    func save(apiKey: String) throws
    func readAPIKey() throws -> String?
}

public final class InMemoryKeychainStore: APIKeyStore {
    private var value: String?
    public init() {}
    public func save(apiKey: String) throws { value = apiKey }
    public func readAPIKey() throws -> String? { value }
}
```

Then add `KeychainStore` implementation using Security APIs for production.

**Step 4: Run test to verify it passes**

Run: `swift test --filter KeychainStoreTests/test_roundTrip_saveAndRead -v`
Expected: PASS.

**Step 5: Commit**

```bash
git add Sources/MacSTTCore/KeychainStore.swift Tests/MacSTTCoreTests/KeychainStoreTests.swift
git commit -m "feat: add key storage abstraction for whisper key"
```

### Task 7: Menu Bar App + Global Hotkey Wiring

**Files:**
- Modify: `Sources/MacSTTApp/main.swift`
- Create: `Sources/MacSTTApp/MenuBarViewModel.swift`
- Create: `Sources/MacSTTApp/HotkeyService.swift`
- Create: `Tests/MacSTTCoreTests/MenuBarViewModelTests.swift`

**Step 1: Write the failing test**

```swift
import XCTest
@testable import MacSTTCore

final class MenuBarViewModelTests: XCTestCase {
    func test_hotkeyToggle_callsStartThenStop() {
        let vm = MenuBarViewModel(store: .preview)
        vm.onHotkeyPressed()
        XCTAssertEqual(vm.displayState, "Recording")
        vm.onHotkeyPressed()
        XCTAssertEqual(vm.displayState, "Ready")
    }
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter MenuBarViewModelTests/test_hotkeyToggle_callsStartThenStop -v`
Expected: FAIL with missing view model symbols.

**Step 3: Write minimal implementation**

Implement `MenuBarViewModel` with a toggle command that maps state text:

```swift
public final class MenuBarViewModel {
    private let store: SessionStore
    public private(set) var displayState: String = "Idle"

    public init(store: SessionStore) { self.store = store }

    public func onHotkeyPressed() {
        switch store.state {
        case .recording:
            store.stopLocal()
            displayState = "Ready"
        default:
            store.startRequested()
            displayState = "Recording"
        }
    }
}
```

Wire `MenuBarExtra` in `main.swift` and bind menu actions:
- Start/Stop
- Enhance with Whisper
- Quit

**Step 4: Run test to verify it passes**

Run: `swift test --filter MenuBarViewModelTests/test_hotkeyToggle_callsStartThenStop -v`
Expected: PASS.

**Step 5: Commit**

```bash
git add Sources/MacSTTApp/main.swift Sources/MacSTTApp/MenuBarViewModel.swift Sources/MacSTTApp/HotkeyService.swift Tests/MacSTTCoreTests/MenuBarViewModelTests.swift
git commit -m "feat: wire menu bar and hotkey toggle"
```

### Task 8: Final Verification and Acceptance

**Files:**
- Create: `docs/qa/manual-acceptance-macos-stt.md`
- Modify: `README.md`

**Step 1: Write failing integration test for full local flow**

```swift
func test_fullLocalFlow_startSpeakStop_entersReadyLocal() {
    let env = TestEnvironment.localSuccess
    env.vm.onHotkeyPressed()
    env.store.appendPartial("测试")
    env.vm.onHotkeyPressed()
    XCTAssertEqual(env.store.state, .readyLocal("测试"))
}
```

**Step 2: Run test to verify it fails**

Run: `swift test --filter fullLocalFlow -v`
Expected: FAIL due missing test harness.

**Step 3: Implement minimal harness and docs**

- Add `TestEnvironment.localSuccess`
- Add manual QA checklist with:
  - permission denied/recovery
  - start/stop clipboard
  - cloud success/failure fallback

**Step 4: Run complete verification suite**

Run:

```bash
swift test -v
swift build -c release
```

Expected:
- All tests PASS
- Release build succeeds without warnings that block shipping

**Step 5: Commit**

```bash
git add README.md docs/qa/manual-acceptance-macos-stt.md Tests Sources
git commit -m "chore: finalize verification docs and integration checks"
```

## Definition of Done

- Menu bar app starts and can be controlled entirely by global hotkey
- Mandarin local transcription works in real time
- Stop action always copies transcript to clipboard
- Whisper enhancement is manual and never destroys local transcript on failure
- API key is stored via Keychain-backed store
- Unit and integration tests are green
- Manual acceptance checklist is documented and executed

## Execution Handoff

Plan complete and saved to `docs/plans/2026-02-17-macos-stt-app-implementation-plan.md`. Two execution options:

1. Subagent-Driven (this session) - I dispatch fresh subagent per task, review between tasks, fast iteration
2. Parallel Session (separate) - Open new session with executing-plans, batch execution with checkpoints

Which approach?
