# Quick Task Summary

- ID: `260330-gya`
- Title: `Concept audit and UI logic reset for OpenMob`
- Date: `2026-03-30`
- Skills used: `ui-ux-pro-max`, `gsd-quick`

## Goal

Check whether the current Hub UI logic matches the actual OpenMob concept and identify the product structure the app should follow before more UI implementation work.

## Core Finding

The current Hub keeps drifting toward a generic dashboard/admin app. OpenMob is not primarily a dashboard product. It is a local control center for:

1. seeing available mobile devices
2. attaching AI tooling
3. sending actions/tests to those devices
4. reading the resulting logs and state

The UI should optimize for direct control and clear next steps, not for decorative dashboard density.

## Concept Correction

The right product framing is:

- **Primary object:** device
- **Primary flow:** connect device -> inspect device -> control/test device
- **Secondary flow:** make MCP / bridge available
- **Support flow:** logs and system diagnosis

This means the UI should feel closer to a **control workspace** than an analytics dashboard.

## Structural Recommendations

- Keep the home surface minimal and action-oriented.
- Make device presence the most important signal on the first screen.
- Reduce runtime/process cards to a smaller “readiness” area instead of hero content.
- Use plain-language labels for non-technical users.
- Prefer direct navigation from summary panels into devices/logs/testing/system areas.
- Avoid filling space with status cards that do not change user decisions.

## Proposed App Hierarchy

1. **Dashboard**
   - What is ready
   - What needs attention
   - Shortcuts to the next useful area
2. **Devices**
   - Real working surface for device browsing and connection
3. **Device Detail**
   - Main execution surface for actions, preview, and test runs
4. **Logs**
   - Utility page for review/copy/debug
5. **Testing**
   - Secondary workflow, not home-screen hero content
6. **System Check**
   - Setup/repair/support page

## Outcome

The project is not fully on track at the UI logic level yet. The issue is not visual polish alone. The product structure needs to stay aligned with OpenMob’s real concept: a self-hosted device control center for AI agents.
