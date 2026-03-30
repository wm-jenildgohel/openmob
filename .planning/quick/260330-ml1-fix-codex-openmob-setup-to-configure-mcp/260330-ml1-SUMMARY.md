# Quick Task Summary

## Task
Fix OpenMob AI tool setup so Codex is configured correctly, add Antigravity support, and align installer/docs with actual behavior across Linux and Windows.

## Why
- Codex sessions were failing with `unknown MCP server 'openmob'` because some setup paths only installed `AGENTS.md` and skipped Codex MCP registration.
- The Hub UI did not expose Antigravity as a configurable target even though project-local skill installation is a valid integration model.
- Public installers and README still described Codex and Gemini as instruction-only setups, which no longer matched how OpenMob should work.

## What Changed
- Updated Hub setup logic in `openmob_hub/lib/services/ai_tool_setup_service.dart`:
  - Codex now installs both `~/.codex/config.toml` MCP config and `~/.codex/AGENTS.md`.
  - Added Antigravity detection and project-local skill installation to `.agent/skills/openmob/SKILL.md`.
- Updated `openmob_hub/lib/ui/screens/system_check_screen.dart`:
  - Added Antigravity to per-tool setup handling.
  - Added Antigravity to skill-install support and user messaging.
- Updated installer scripts:
  - `openmob_skills/install.sh`
  - `scripts/install-skill.sh`
  - `scripts/install-skill.ps1`
  - Codex now gets MCP config plus instructions.
  - Gemini now gets MCP config plus instructions.
  - Antigravity installs into the current project when `.agent/` exists.
- Updated `README.md` so setup guidance matches the actual runtime model and includes Windows-specific paths.

## Verification
- `dart analyze openmob_hub/lib/services/ai_tool_setup_service.dart openmob_hub/lib/ui/screens/system_check_screen.dart`
- `bash -n openmob_skills/install.sh`
- `bash -n scripts/install-skill.sh`

## Windows Notes
- Codex remains a valid Windows target. OpenAI help content still references `config.toml` for Codex configuration, and newer OpenAI product docs indicate Windows availability for the Codex app/stack.
- Gemini on Windows is less solid. Official Gemini CLI docs still point to `~/.gemini/settings.json`, but public upstream issues show Windows MCP/settings handling has been flaky. OpenMob now writes the expected files, but Gemini-on-Windows may still fail upstream even when OpenMob config is correct.

## Follow-up
- Verify the PowerShell installer on a real Windows machine because `pwsh` was not available in the current Linux environment.
- If Gemini Windows MCP remains unreliable, surface that explicitly in the Hub UI instead of marking the tool as fully healthy just because config files were written.
