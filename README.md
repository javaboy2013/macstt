# MacSTT

Offline-first macOS speech-to-text menu bar app (Mandarin first), with optional manual cloud enhancement.

## Current Scope
- Menu bar app shell (`macOS 14+`)
- Apple `AVAudioEngine + Speech` real-time Mandarin transcription
- Permission-gated local transcription session state machine
- Stop-to-clipboard transcript flow
- Manual cloud enhancement pipeline with non-destructive fallback
- Whisper enhancement uses recorded audio-file upload when available
- Keychain-backed API key abstraction
- Auto API key bootstrap from `OPENAI_API_KEY` and common shell profiles

## Build and Test

```bash
swift test -v
swift build -c release
```

## Package App Bundle

```bash
chmod +x scripts/package_app.sh
./scripts/package_app.sh
```

Outputs:
- `dist/MacSTT.app`
- `dist/MacSTT.zip`

## Package DMG Installer

```bash
chmod +x scripts/package_dmg.sh
./scripts/package_dmg.sh
```

Output:
- `dist/MacSTT.dmg`

## Project Layout
- `Sources/MacSTTCore`: core state machine and services
- `Sources/MacSTTApp`: menu bar app entry and UI wiring
- `Tests/MacSTTCoreTests`: unit/integration tests
- `docs/qa/manual-acceptance-macos-stt.md`: manual QA checklist
