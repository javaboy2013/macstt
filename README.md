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

## Developer ID Signing and Notarization

### 1) Prepare Apple credentials (one-time)

```bash
# Verify your Developer ID cert exists in keychain
security find-identity -v -p codesigning

# Store notarization credentials in keychain profile (example profile name: AC_PASSWORD)
xcrun notarytool store-credentials AC_PASSWORD \
  --apple-id "YOUR_APPLE_ID" \
  --team-id "YOUR_TEAM_ID" \
  --password "YOUR_APP_SPECIFIC_PASSWORD"
```

### 2) Build signed artifacts + notarize + staple

```bash
chmod +x scripts/notarize_release.sh

SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="AC_PASSWORD" \
./scripts/notarize_release.sh
```

Outputs:
- `dist/MacSTT.app` (signed + stapled)
- `dist/MacSTT.dmg` (signed + stapled)
- `dist/MacSTT.zip` (rebuilt from stapled app)
- `dist/notary-result.json`

## Project Layout
- `Sources/MacSTTCore`: core state machine and services
- `Sources/MacSTTApp`: menu bar app entry and UI wiring
- `Tests/MacSTTCoreTests`: unit/integration tests
- `docs/qa/manual-acceptance-macos-stt.md`: manual QA checklist
