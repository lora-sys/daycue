# Contributing to DayCue

DayCue `v0.1.0` is a native macOS app (SwiftUI + AppKit, built with SwiftPM). Contributions are welcome for bug fixes, tests and documentation inside the V0.1 scope (PRD F01–F08).

## Before you start

- Read [DayCue_PRD.md](DayCue_PRD.md) and [AGENTS.md](AGENTS.md).
- Open an issue before a larger change so scope can be agreed. V0.1 stays inside F01–F08. AI, accounts, cloud sync, project management, pomodoro, check-in, completion-rate statistics and behavior monitoring are out of scope.
- The design drafts under `design/` and the character artwork, app icon and installer background derived from them are not covered by the MIT License. They are bundled with `v0.1.0` by the repository owner's decision, not by rights-holder clearance; see [NOTICE.md](NOTICE.md). Do not add any other copyrighted character art, scraped assets or lookalike artwork without cleared rights.

## Pull requests

- Keep each pull request small and focused on one change.
- Write product and planning docs in Chinese, in plain language.
- Run `swift test` and `bash verify/check-repo.sh` before pushing. `verify/check-repo.sh` checks required files and local Markdown links.
- Do not commit secrets, personal data, local databases, app builds or `.audit/` logs.
- Describe what changed, how you verified it, and what remains unverified.

## License

By contributing, you agree that your code and documentation contributions are licensed under the MIT License. Design assets under `design/` remain excluded.
