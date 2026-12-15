# Changelog

Notable changes to DayCue are recorded here. The format follows Keep a Changelog and versions follow Semantic Versioning.

## [Unreleased]

### Added

- Menu bar popup: clicking the status item opens a compact card with the day's saved plan tasks nearest to the current time (up to 4, chronological, with time range and phase/status badge, current task highlighted, empty state when none), keeping 今日计划, 历史记录, pause/resume and quit actions in the footer. Selection logic lives in `DayCueDomain` (`MenuBarPlanDigest`) with unit tests.
- Reminder sounds: five soft glass-bell cues (start, prewrap, status confirmation, resume, record confirmation) synthesized at runtime on-device as 44.1 kHz 16-bit mono PCM WAV — no external audio assets and no voice. Settings gain a persisted `soundEnabled` toggle (default on, old settings files without the field decode as on) and a preview button; playback is gated while reminders are paused and lock-screen notification sound follows the same switch; playback failure never blocks reminders or recording.
- Warm liquid-glass UI polish: translucent material cards with warm tinting, fine gradient highlight strokes, soft layered shadows and restrained hover/press feedback across the main window, settings, menu bar popup and status-confirmation HUD (AppKit `GlassBackdropView`), while keeping the cream, warm-orange and deep-brown palette.

### Changed

- Today, history, settings, sidebar, menu bar popup and status HUD refined in the warm liquid-glass direction without adding new features or changing the information architecture; fullscreen reminder keeps its opaque deep-brown backdrop.
- PRD F03–F05 and section 5 updated to include the reminder sounds and liquid-glass language; planning docs record sound synthesis rules, cue timings, glass layers and the new verification evidence.

## [v0.1.0] - 2026-12-14

### Added

- Native macOS app (SwiftUI + AppKit, SwiftPM) implementing PRD F01–F08: daily planning with validation and atomic save, background scheduling with persisted event dedupe, 3-second fullscreen start reminder, 5-minute prewrap reminder, one-click status confirmation, history with manual correction, restart and sleep recovery, menu bar controls, pause/resume and login item.
- Universal (`arm64` + `x86_64`) `DayCue.app` and drag-to-install `DayCue-v0.1.0-macOS-universal.dmg` with the design-aligned app icon and installer background.
- Responsive fullscreen reminder layout that adapts to screen size and orientation (portrait, landscape, square, ultrawide) and to Reduce Motion, covered by `DayCuePresentationTests`.
- Demo video under `docs/demo/` and preview screenshots under `docs/assets/`.

### Changed

- README rewritten as a minimal centered layout: app icon, title, Simple Icons badges (repo-check, Swift 6, macOS 14+, Release v0.1.0, MIT) and an inline playable demo video embedded through GitHub user-attachments; removed the version/install blockquote, project intro, naming note, preview galleries and poster cover.
- Demo video shortened to a 10-second core flow (今日计划 → 添加任务 → 保存并调度 → 全屏开始提醒 → 状态与历史) from real installed-app window captures, the offscreen fullscreen-reminder render and captions, with no verification or debug text on screen; the empty and add-task states were captured from the installed `v0.1.0` with isolated data, and the release asset, README inline video and Release notes were updated to the same file.
- Removed unused preview and verification screenshots from `docs/assets/`; only images used by the current demo remain.
- App icon, character artwork and installer background now follow the design drafts: character images are bundled in the app, the icon is generated from `design/06-app-icon.png`, and the installer background is generated from `design/05-installer-dmg.png` without a version chip.
- README, NOTICE, AGENTS and planning documents updated for the released state; design asset provenance is recorded in [NOTICE.md](NOTICE.md).

### Known limitations

- The build is ad-hoc signed and not notarized (no Apple Developer account). On another Mac, Gatekeeper requires right-click Open or removing the quarantine attribute.
- Character artwork rights remain with their holders; it ships by the repository owner's explicit decision, see [NOTICE.md](NOTICE.md).
- The demo video combines computer-use screenshots of the installed app, offscreen renders of the fullscreen reminder and captions; it is not a continuous screen recording because the fullscreen panel sits at layer 999 and screen recording permission is not available in this environment.
- Real-workday verification was not performed. Sleep/wake, lock-screen fallback, login item and clock-change behavior are covered by unit tests, not full on-device automation.
- AI chat, accounts, cloud sync, project management, pomodoro, check-in, statistics and activity monitoring are out of scope.

## Initialization baseline (v0.1.0-init) - 2026-12-14

Included in the first `v0.1.0` commit; no separate tag or release was published.

### Added

- Repository initialized with the product PRD (`DayCue_PRD.md`) and six design drafts in `design/`.
- Planning documents cover architecture and data, interface and fullscreen motion, and QA and release.
- Agent entry points and project files include `AGENTS.md`, `CLAUDE.md`, `README.md`, `CONTRIBUTING.md`, MIT `LICENSE`, `NOTICE.md` and `verify/check-repo.sh`.
