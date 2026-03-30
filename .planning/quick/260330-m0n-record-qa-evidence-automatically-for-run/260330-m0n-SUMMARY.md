# 260330-m0n Summary

## Task

Record QA evidence automatically for `run_test` by starting device screen recording during test execution, tagging step events, and returning recording metadata in results.

## What changed

- `TestRunnerService` now starts a device recording for device-backed test runs, adds timestamped events for test start/end and per-step pass/fail, and stores recording metadata on the `TestResult`.
- `TestResult` now includes optional `recording` metadata so the Hub API and MCP layer can surface evidence details.
- The MCP `run_test` tool now:
  - tells the model that screen recording evidence is captured automatically
  - copies the generated recording into the current workspace under `openmob-evidence/`
  - renames the artifact from the test case name plus timestamp
  - copies the `.srt` sidecar too when present

## Outcome

When an AI agent uses `run_test`, the resulting QA evidence can be handed back as a concrete path inside the current project workspace rather than only living under `~/.openmob/recordings`.
