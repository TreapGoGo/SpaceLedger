---
name: spaceledger
description: Use when a user wants to understand why a Windows drive is full and receive a safety-ranked migration or cleanup plan. Performs read-only disk analysis, classifies large folders and files by risk, and proposes actions without deleting, moving, or modifying files unless the user explicitly requests a separate follow-up action.
version: 1.0.0
metadata: {"openclaw":{"requires":{"anyBins":["pwsh","powershell"]},"os":["windows"],"homepage":"https://github.com/TreapGoGo/SpaceLedger"}}
---

# SpaceLedger

Help users understand where disk space went and decide what to migrate or clean up safely. This is a portable agent skill: use the instructions in this file with the bundled `scripts/` and `references/` resources, regardless of the host agent runtime. The default posture is diagnostic: observe, classify, explain, and propose. Do not modify the filesystem unless the user explicitly asks for a later action outside this triage workflow.

## Non-Negotiable Safety Rules

- Treat every scan as read-only.
- Do not delete, move, rename, compress, uninstall, empty recycle bins, alter registry keys, disable hibernation, compact virtual disks, or change app settings.
- Do not ask for administrator elevation unless the user explicitly wants a deeper privileged scan.
- Do not describe unknown folders as safe to remove. Label them `unknown` and ask the user to confirm their purpose if action would be risky.
- Prefer software-managed migration over manual folder moves for chat apps, IDEs, browsers, game launchers, WSL, Docker, cloud sync folders, and media editors.
- Keep evidence and recommendations separate: first show what was found, then explain options.

## Core Workflow

1. Confirm the target drive or infer it from the user request, usually `C:`.
2. Run the read-only scanner in `scripts/scan-windows-drive.ps1` when local shell access is available.
3. Review the generated JSON or Markdown report. If scanning manually, gather equivalent evidence:
   - drive capacity and free space
   - top root entries by size
   - largest entries in the active user profile
   - largest `AppData` children
   - largest files
   - skipped paths or access-denied paths
4. Classify findings using `references/windows-risk-matrix.md`.
5. Load `references/app-migration-notes.md` only when detected paths match known apps or tooling.
6. Produce a user-facing plan organized by action type and risk, not just by size.

## Output Format

Use concise, plain language. Include these sections when enough data is available:

- **Disk Health**: total, used, free, and urgency.
- **Where Space Went**: bar-chart style Markdown table of the largest directories.
- **Best Candidates**: high-impact items grouped by low, medium, and high risk.
- **Migration Plan**: data that should move to another drive, preferably through app settings.
- **Do Not Touch Manually**: system, program, database, and virtual disk areas that need special handling.
- **Next Step**: a short, prioritized route based on the user's goal, such as emergency free space or long-term migration.

## Recommendation Rules

- Rank suggestions by evidence: size impact, reversibility, confidence, and risk.
- Say "consider deleting after manual confirmation" for low-risk personal downloads or installers, not "delete this".
- Say "migrate through app settings" when an app owns the data.
- Say "advanced operation" for hibernation, WSL/Docker virtual disks, Windows component store, restore points, and package caches.
- Mention expected tradeoffs: caches can be rebuilt, downloads may be irreplaceable, app databases can break if moved manually.
- If the user asks for an executable cleanup script, pause and explain that the triage skill intentionally does not automate destructive actions.

## Scanner Usage

Example read-only scan:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\scan-windows-drive.ps1 -Drive C: -OutputDirectory .\reports -Markdown
```

Useful options:

- `-Drive C:` sets the target drive.
- `-OutputDirectory .\reports` writes reports to a local folder.
- `-Top 30` controls how many top entries to keep.
- `-AnonymizePaths` replaces the current user's profile path with `%USERPROFILE%`.
- `-Markdown` writes a human-readable Markdown report in addition to JSON.

The scanner is intentionally read-only. If it fails on protected paths, use the skipped-path summary rather than forcing access.
