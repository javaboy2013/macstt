# macOS Speech-to-Text App Design

## Scope and Product Decisions

This document captures the validated design for a macOS speech-to-text application.

Confirmed decisions:
- Product mode: hybrid (offline-first with manual online enhancement)
- Primary input: real-time microphone transcription
- App shell: menu bar only with global hotkey
- Cloud provider for enhancement: OpenAI Whisper API
- Cloud trigger mode: manual only
- Output target: automatic clipboard copy on stop
- System support: macOS 14+
- Language in v1: Mandarin Chinese

Out-of-scope for v1:
- History timeline or transcript archive
- Multi-provider ASR routing
- Automatic language detection
- File import transcription
- Account system and sync

## Architecture Overview

The app uses SwiftUI for app lifecycle and minimal UI, with AppKit integration for menu bar and global hotkey behavior.

Core modules:
- `MenuBarApp`: app lifecycle, status icon, menu actions
- `HotkeyService`: register and handle global start/stop shortcut
- `PermissionService`: microphone and speech recognition authorization flow
- `AudioCaptureService`: microphone stream capture and session control
- `LocalTranscriptionService`: on-device streaming transcription
- `CloudEnhanceService`: optional Whisper enhancement for the current session
- `ClipboardService`: writes transcript text to pasteboard
- `SessionStore`: in-memory state machine and transcript buffer

Design principle:
- Keep v1 deterministic and transparent
- Never upload audio unless user explicitly requests enhancement
- Never lose the local transcript when cloud enhancement fails

## User Flow

1. User launches app, sees menu bar icon and current state.
2. User presses global hotkey to start a transcription session.
3. App verifies permissions and enters `recording` state.
4. Audio is captured and fed into local transcription engine.
5. Partial/final text is accumulated in the active session buffer.
6. User presses hotkey again to stop.
7. Final local transcript is copied to clipboard automatically.
8. Optional: user selects `Enhance with Whisper` from menu.
9. On success, transcript text is replaced by enhanced output and copied again.
10. On failure, local transcript remains intact and error is shown in menu.

## State Model

Session states:
- `idle`
- `requestingPermissions`
- `recording`
- `stopping`
- `ready(local)`
- `enhancing(cloud)`
- `ready(enhanced)`
- `error`

Transition rules:
- `idle -> recording` requires both microphone and speech permission granted
- `recording -> ready(local)` must finalize transcript and clipboard write
- `ready(local) -> enhancing(cloud)` only by explicit user action
- `enhancing(cloud) -> ready(enhanced)` on API success
- `enhancing(cloud) -> ready(local)` on API failure

## Error Handling

Permission errors:
- Denied permissions surface actionable instructions
- Menu state shows blocked reason with quick-open to System Settings

Capture/transcription errors:
- Preserve transcript already captured
- Allow immediate retry via hotkey without app restart

Cloud enhancement errors:
- Network, timeout, auth, quota, and unknown server errors are handled separately
- No destructive overwrite on failure
- Local text remains the source of truth until cloud success returns

## Security and Privacy

- Offline transcription is default and always available
- Cloud enhancement is explicit opt-in per session
- API key stored in macOS Keychain only
- No plaintext key in source files or persisted configs
- Logs redact transcript content and exclude raw audio payloads

## Performance Targets (v1)

- Start capture latency: under 500 ms after hotkey
- Partial text cadence: human-perceived real-time in normal conditions
- Stop-to-clipboard latency: under 1.5 s for short utterances
- Enhancement request timeout: configurable, default 30 s

## Test Strategy

Unit tests:
- Session state transitions
- Transcript assembly logic
- Error-to-state mapping
- Clipboard write behavior via protocol mock

Integration tests:
- Start/stop flow with mocked audio/transcription adapters
- Ensure `stop => clipboard copy` always executes on successful local session
- Ensure cloud failure does not wipe local transcript

Manual acceptance tests:
- Clean environment with first-run permission prompts
- Permission denied then recover flow
- Quiet and noisy room checks
- Offline mode and network-off enhancement failure
- Valid API key and invalid API key enhancement paths

## Milestones

M1: App shell and controls
- Menu bar app, hotkey, permission UX, visible status

M2: Local transcription loop
- Real-time microphone transcription and stop-to-clipboard completion

M3: Cloud enhancement
- Manual Whisper enhancement with non-destructive fallback

