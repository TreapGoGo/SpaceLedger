# Safe Disk Triage Skill

Safe Disk Triage is a Codex skill for understanding why a Windows drive is full without taking destructive action. It performs read-only disk analysis, classifies large folders and files by risk, and helps produce a migration or cleanup proposal that separates evidence from recommendations.

The skill is intentionally conservative: it observes, reports, and explains. It does not delete files, move folders, empty recycle bins, disable hibernation, compact virtual disks, uninstall applications, or change app settings.

## What It Does

- Scans a target Windows drive in read-only mode.
- Reports disk health, large root entries, focused user-profile areas, and largest files.
- Tags common path types such as cache, temp, downloads, chat data, developer cache, media editor data, WSL/Docker virtual disks, and unknown items.
- Produces JSON and optional Markdown reports.
- Guides Codex to create safety-ranked migration or cleanup plans.

## Repository Layout

```text
safe-disk-triage/
├── SKILL.md
├── agents/
│   └── openai.yaml
├── references/
│   ├── app-migration-notes.md
│   └── windows-risk-matrix.md
└── scripts/
    └── scan-windows-drive.ps1
```

## Example Scanner Usage

```powershell
powershell -ExecutionPolicy Bypass -File .\safe-disk-triage\scripts\scan-windows-drive.ps1 -Drive C: -OutputDirectory .\reports -Markdown -AnonymizePaths
```

The scanner writes reports to the selected output directory. The report files may contain local paths and application names, so review them before sharing.

## Safety Model

The skill uses four default buckets:

- Low risk: temp folders, old installers, duplicate downloads, obvious caches, crash dumps, large logs.
- Medium risk: app caches, developer caches, media projects, chat attachments, recordings, old backups.
- High risk: Windows, Program Files, app databases, browser profiles, chat databases, virtual disks.
- Advanced operations: hibernation, WSL/Docker compacting, Windows component store, restore points, app uninstallers.

Unknown paths stay unknown until the user identifies them.

## Status

This is an MVP focused on Windows read-only triage. Future work can add tests with mock directory trees, optional HTML reports, and platform-specific references for macOS and Linux.
