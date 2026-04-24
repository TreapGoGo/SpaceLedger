# SpaceLedger

SpaceLedger is a portable agent skill for understanding why a Windows drive is full without taking destructive action. Any agent that can read a `SKILL.md`-style skill folder can use it to perform read-only disk analysis, classify large folders and files by risk, and produce a migration or cleanup proposal that separates evidence from recommendations.

The skill is intentionally conservative: it observes, reports, and explains. It does not delete files, move folders, empty recycle bins, disable hibernation, compact virtual disks, uninstall applications, or change app settings.

## What It Does

- Scans a target Windows drive in read-only mode.
- Reports disk health, large root entries, focused user-profile areas, and largest files.
- Tags common path types such as cache, temp, downloads, chat data, developer cache, media editor data, WSL/Docker virtual disks, and unknown items.
- Produces JSON and optional Markdown reports.
- Guides an agent to create safety-ranked migration or cleanup plans.

## Repository Layout

```text
SpaceLedger/
├── .clawhubignore
├── SKILL.md
├── README.md
├── LICENSE
├── agents/
│   └── openai.yaml
├── references/
│   ├── app-migration-notes.md
│   └── windows-risk-matrix.md
└── scripts/
    └── scan-windows-drive.ps1
```

`agents/openai.yaml` is optional OpenAI/Codex UI metadata. Generic agents can ignore it and use `SKILL.md`, `scripts/`, and `references/` directly.

## ClawHub Publishing

The repository root is the ClawHub skill folder. It contains `SKILL.md` plus supporting text files, and `.clawhubignore` excludes generated reports and local metadata from published bundles.

Publish from the repository root:

```powershell
clawhub skill publish . --version 1.0.0
```

SpaceLedger declares Windows as its target OS and requires either `pwsh` or `powershell`. ClawHub publishes skills under MIT-0, so this repository uses MIT-0 as its license.

## Example Scanner Usage

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\scan-windows-drive.ps1 -Drive C: -OutputDirectory .\reports -Markdown -AnonymizePaths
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
