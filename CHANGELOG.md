# Changelog

All notable changes to OpenMob are documented here.

## [v0.0.13] - 2026-03-31

### Added

- Implement automatic recording evidence for run_test
- package updater in release artifacts
- orchestrate safe hub-initiated updates
- add external openmob updater helper

### Fixed

- bundle libstdc++ in AppImage to resolve GLIBCXX_3.4.32 error

### Docs

- align README with packaged updater flow
- record updater migration task summary

### Maintenance

- stop tracking updater build artifacts

### Other

- Merge pull request #1 from wm-jenildgohel/fix/linux-appimage-glibcxx-compat

## [v0.0.12] - 2026-03-30

### Fixed

- update bugs.md with new findings and tool call errors

## [v0.0.11] - 2026-03-27

### Added

- enhance OpenMob skill installer with detailed QA methodology and tool usage instructions
- MCP resources, server instructions, improved tool descriptions + --help
- live device screen mirroring via scrcpy-server + media_kit
- add wireless device pairing dialog in Devices screen
- wireless device pairing (Android 11+) + connect wirelessly
- redesign testing screen — visual step builder, remove Flutter test, cleaner layout
- update color palette to match logo (blue + orange)
- responsive sidebar + UI polish (animations, transitions, status dots)
- polish Hub UI — pulsing status dots, page transitions, entrance animations, improved cards

### Fixed

- debounce installAll and installSkillFiles (prevents rapid-fire duplicate installs)
- test runner null safety — validate params before casting (prevents Null is not subtype of num)
- individual Setup button now awaits install + re-detects (Codex state persists)
- case-insensitive openmob detection — 'OpenMob' in AGENTS.md was not matching 'openmob'
- Codex CLI setup persists + Setup All always installs Codex/Gemini
- Setup All now actually overwrites stale configs with npx (was skipping configured tools)
- Install Skills and Setup All buttons now show feedback snackbar
- resolve all bugs from bugs.md — 7 UI bugs + 4 MCP findings
- remove media_kit video references — use screenshot polling only (reliable)
- handle media_kit locale crash — fallback to screenshots gracefully
- live mirror fallback shows actual screenshots + fix scrcpy-server path
- remove media_kit_libs_video (use system libmpv on Linux, bundled on Windows)
- New Test button now works when no scripts exist (was blocked by empty state)
- rename Dashboard to Home in sidebar (prevents text wrapping)
- sidebar spacing + Iconsax icons for consistent look
- revert to proven slate palette with blue accent (not blue+orange mess)
- open real terminal window for AiBridge on Windows
- AppImage Flutter AOT crash — keep bundle structure intact

### Docs

- sync all skill files with 38 tools + resources + wireless pairing

## [v0.0.10] - 2026-03-27

### Added

- one-command skill installer for all AI tools
- add Windows installer (Inno Setup) + Linux AppImage
- publish AiBridge to crates.io as openmob-bridge
- add npm README, license, keywords, metadata for openmob-mcp

### Fixed

- use filesandordirs (not filesandirs) in Inno Setup UninstallDelete
- checkout main HEAD in installer/appimage/release jobs (not stale tag)
- remove invalid 'checked' flag from Inno Setup task (checked by default)
- skip npm/crates publish if version already exists (idempotent pipeline)
- remove missing Inno Setup wizard image references
- update logo size in README for better visibility
- always use npx openmob-mcp for AI tool configs
- build macOS MCP on macos-latest, drop ARM64 pkg (Rosetta works)
- add environment: publish to build-mcp job (NPM_TOKEN is environment secret)
- move NPM_TOKEN check from if-condition to shell (secrets not allowed in if)
- npm publish auth — write .npmrc directly with token
- npm publish was silently failing — use --ignore-scripts + remove || echo

### Docs

- add AI Tool Integration section + update all tool counts to 34

### Maintenance

- add Cargo.lock

## [v0.0.9] - 2026-03-26

### Added

- sync versioning across all 3 components + npm publish + npx fallback
- P0 feature parity with MobAI — 7 new tools, smart find, npx support, dual naming
- add screen recording + scrcpy auto-install
- update skills with all 26 MCP tools + NLP summaries

### Fixed

- sync all 5 version locations to 0.0.8 + CI patches all on release
- add npm registry-url for publish auth
- resolve 9 audit issues across CI, Hub, and MCP
- check ~/.openmob/tools/ for MCP binary in ProcessManager
- don't write broken MCP config when binary not found
- wrap Windows .cmd/.bat scripts with cmd.exe for PTY execution
- AiBridge immediate exit detection + better error messages

## [v0.0.8] - 2026-03-26

### Added

- add 21 missing Android features (P0 + P1 + P2)
- add NLP-friendly summaries to all MCP tools + QA communication guide
- enhance response functions with summaries and improved error handling

### Fixed

- upgrade CI Flutter to 3.41.5 + restore xml ^6.6.0
- downgrade xml to ^6.5.0 (6.6.0 requires Dart 3.8+, CI has 3.7.2)
- replace printf with echo commands for YAML compatibility
- YAML syntax error in workflow + mermaid diagram in README
- workflow Node version + INSTALL.txt formatting
- resolve all 14 issues from feature audit
- update service now actually replaces app files and relaunches
- ensure built binaries have correct version via artifact pipeline
- set version BEFORE building so binaries have correct version
- resolve remaining Windows audit issues (ISSUE-09,10,15,17,20,25,27,28)
- resolve 13 Windows compatibility issues from audit
- AiBridge stops immediately on Windows — 3 root causes
- resolve critical Windows/fresh-install issues

### Improved

- optimize all components for smoothness

### Docs

- update README with all 25 MCP tools + new features

### Maintenance

- upgrade dependencies for better performance and security

### Other

- Merge branch 'main' of github.com:wm-jenildgohel/openmob
- Merge branch 'main' of github.com:wm-jenildgohel/openmob
- Change logo width from 280 to 380
- Update logo image in README.md

## [v0.0.7] - 2026-03-25

### Added

- auto-bump version in pubspec + update_service after release
- add update checker UI to System Check screen

### Fixed

- set version to 0.0.6, no auto-increment
- Windows compat + auto-update + ADB knowledge

### Improved

- cache binary/terminal lookups for instant AiBridge launch

## [v0.0.6] - 2026-03-25

### Added

- single-package distribution — bundle MCP + AiBridge inside Flutter build

### Fixed

- use @yao-pkg/pkg instead of deprecated pkg (supports Node 20+)
- MCP Install button now builds from source after Node.js install
- Windows terminal support + MCP absolute path + port retry + dedup skills

## [v0.0.5] - 2026-03-25

### Added

- verified AI tool paths + Windsurf/Codex/Gemini + log copy button
- auto-install OpenMob skills into all AI tools on setup
- automatic first-run setup — zero clicks required

### Fixed

- check Node.js before starting MCP + remove AiBridge install button

## [v0.0.4] - 2026-03-25

### Fixed

- Windows path separators + friendly errors + MCP Install button

## [v0.0.3] - 2026-03-25

### Added

- complete UI/UX overhaul — dark dev-tool design system
- set custom app logo for Linux, Windows, and macOS
- faster live preview (500ms polling) + scrcpy detection
- add unlock device endpoint (wake + swipe + dismiss keyguard)
- auto-detect and one-click configure AI tools from Hub

### Fixed

- rewrite all UI text for non-technical QA testers
- crop whitespace from README logo — 1280x698 → 405x285
- Windows path separators + auto-install Node.js and AiBridge
- system check cards clip on Windows — replace GridView with Wrap
- use actual OpenMob logo in sidebar instead of Material icon
- zoom in app logo — crop whitespace, fill icon properly
- split PTY reader/writer into separate locks — unfreeze terminal input

### Docs

- increase logo to 520px
- increase README logo size to 360px
- rewrite README with logo, auto-install docs, manual fallbacks

### Maintenance

- remove unused logo.svg asset

## [v0.0.2] - 2026-03-25

### Added

- auto-install ADB platform-tools on first run

### Fixed

- remove unused dependencies from pubspec.lock
- prevent white screen on Windows by running UI before service init

## [v0.0.1] - 2026-03-25

### Added

- README, .gitignore, GitHub Actions release workflow
- add Linux and Windows distribution packages for OpenMob MCP
- Windows distribution package with cross-compiled binaries
- standalone executable distribution package
- add openmob_skills/ user-facing skill package with installer
- complete OpenMob skill package with install configs for all AI tools
- add OpenMob skill for AI agents
- wire TestingScreen into sidebar navigation and dashboard shell
- add TestingScreen with script editor, runner, and results dashboard
- add test API routes and wire TestRunnerService
- add test models and TestRunnerService
- add run_test MCP tool for structured test execution
- screen implementations with live preview, system check, and log filtering
- dashboard shell with sidebar, process controls, live preview, log viewer, tool card
- add ProcessManager with MCP lifecycle and AiBridge health polling, wire all services into main.dart
- add process/tool models, LogService, SystemCheckService, and ResColors extension
- Implement end-to-end integration hub polish
- add Makefile for cross-compilation and .gitignore
- wire CLI with bridge, HTTP server, signal handling, and tool detection
- add Axum HTTP server with 5 API endpoints
- add Bridge orchestrator with 4 concurrent tokio tasks
- add BusyDetector and InjectionQueue modules
- scaffold Rust Cargo project with PTY, ANSI, patterns, and CLI
- wire iOS services into DeviceManager, ScreenshotService, UiTreeService, ActionService, main.dart
- implement all 11 MCP tool handlers and index.ts entry point
- add platform field to Device model, create SimctlService and IdbService
- scaffold MCP project with package.json, tsconfig, types, and hub-client
- add device detail screen with metadata, bridge controls, and periodic refresh
- add device card, connection badge, home screen with reactive device list
- create HTTP API routes and wire services into ApiServer
- build ActionService with all device interaction commands
- build ScreenshotService and UiTreeService
- build DeviceManager with discovery, metadata enrichment, WiFi connect, and rxdart state
- add ADB service, shelf HTTP server, and Flutter app shell
- create Flutter project scaffold with models, constants, and dependencies

### Fixed

- second DropdownButtonFormField initialValue on Windows + gitignore
- DropdownButtonFormField compat + FVM setup + Flutter version docs
- remove process_run dependency, sanitize README for public repo
- lower Dart SDK constraint to ^3.5.0 for CI compatibility
- preserve device bridge state across ADB refresh cycles
- launch AiBridge in real terminal emulator instead of headless subprocess
- AiBridge validates agent before start + agent picker + clearer UX
- AiBridge start/stop from Hub UI + LivePreview dispose crash
- suppress benign Rust warnings in pty_handler and queue
- correct device_id key casing in run_test MCP tool

### Improved

- restructure MCP server to SOLID/SRP architecture + auto-detect Hub
- restructure MCP server to SOLID/SRP architecture

### Docs

- complete phase execution
- complete Hub QA UI plan
- complete Hub QA backend plan
- complete run_test MCP tool plan
- create phase plan
- auto-generated context
- complete phase execution
- complete full desktop UI plan
- complete hub backend services plan
- create phase plan for end-to-end integration and hub polish
- auto-generated context
- complete phase execution
- complete CLI wiring plan
- complete HTTP server plan
- complete BusyDetector, Queue, Bridge plan
- complete Cargo scaffold plan
- create Rust phase plans (re-plan from Go)
- create phase plan — 4 plans across 3 waves
- research AiBridge CLI Go PTY wrapper domain
- auto-generated context (discuss skipped)
- complete phase execution
- complete iOS simulator support plan
- complete MCP server tools plan
- create phase plan
- auto-generated context (discuss skipped)
- complete phase execution
- complete Flutter Desktop UI plan
- complete ActionService and HTTP API routes plan
- complete core ADB services plan
- complete project scaffold plan
- create phase 1 plan - Hub Core + Android Device Layer (4 plans, 4 waves)
- research Hub Core + Android Device Layer
- auto-generated context (discuss skipped)
- create roadmap (5 phases)
- define v1 requirements
- complete project research
- initialize project

### Maintenance

- add project config

### Other

- test(05): verification report
- test(04): verification report
- test(03): verification report
- test(02): verification report
- test(01): verification report

