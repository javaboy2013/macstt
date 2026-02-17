# macOS STT Manual Acceptance Checklist

## Environment
- macOS 14+
- Microphone available
- App launched from menu bar

## Checklist

- [ ] First launch requests microphone permission.
- [ ] First launch requests speech recognition permission.
- [ ] If permissions are denied, start action does not crash and status indicates failure.
- [ ] After granting permissions, start/stop works without relaunch.
- [ ] Press start, speak Mandarin, press stop -> text is copied to clipboard.
- [ ] In a noisy environment, app remains responsive and can stop normally.
- [ ] With cloud enhancement configured and network available, enhance action returns updated text.
- [ ] If cloud enhancement fails (timeout/401/network), local transcript is preserved.
- [ ] Quit action from menu bar exits app cleanly.

## Regression Focus
- No transcript loss when stopping recording.
- No transcript loss when cloud enhancement fails.
- No crash when permissions are denied.
