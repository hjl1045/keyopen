# KeyOpen

Shared rules for every AI agent (Claude, Codex and others). Edit this file; `CLAUDE.md` is a symlink to it.

A macOS menu-bar app that shows which keyboard shortcuts are still free. Swift package: `Sources/`, `Tests/`. See `README.md`.

## Rules

- Suggest-only: KeyOpen never changes a binding or a system setting.
- `swift build` and `swift test` must pass.
- Never guess a hotkey storage format: an unread hotkey gets recommended as free. Confirm every reader against ground truth, with a test that reads the installed config and skips when it is absent.
- Absence is not "free": system defaults the user never changed have no stored entry.
- Agents cannot see or click the app's UI. Put decisions and layout arithmetic in `KeyOpenCore` where tests can reach them, and say plainly what still needs a person to look.
- The installed app does not track `main`: rebuild with `scripts/package.sh` and reinstall before anyone tests it.
- Give `MenuBarExtra(.window)` content a solid background; the default glass washes out the palette.
- Releases: `docs/DISTRIBUTION.md`; App Store: `docs/APP_STORE.md`.
