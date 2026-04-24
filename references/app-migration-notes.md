# App Migration Notes

Load this reference only when scan findings match these app families. These are guidance notes, not automatic actions.

## WeChat, WeCom, QQ, Tencent Data

- Treat message databases as high risk.
- Treat received files, images, videos, exports, and old backups as migration candidates.
- Prefer changing file storage location inside the app.
- If old backup folders appear duplicated, ask the user to verify which copy is current before proposing deletion.
- Do not manually move live database folders while the app is running.

## WSL and Docker

- `.vhdx` files can be very large but are not normal archives.
- Do not delete `.vhdx` files manually.
- Safer options include cleaning files inside the distro/container environment, exporting and re-importing to another drive, or compacting after cleanup.
- Compacting and relocation should be separate advanced workflows.

## JetBrains, VS Code, Cursor, Trae, Windsurf, Code Editors

- Indexes, caches, and logs are often rebuildable.
- Extensions, settings, workspaces, and auth/session state are not disposable.
- Very large logs can usually be reviewed and removed after the app is closed, but triage should only recommend confirmation.
- IDE cache cleanup is best done through the IDE or by targeting documented cache folders.

## npm, pip, uv, Yarn, Go, Rust, Playwright

- Package caches are usually rebuildable and good low-to-medium risk cleanup candidates.
- Cleanup may make future installs slower and require network access.
- Global tool installs are different from caches; do not treat them as disposable.
- Playwright browser binaries can be large and may be reinstalled by projects later.

## Media Editors: Jianying/CapCut, Clipchamp, Premiere, DaVinci

- Distinguish cache, render output, project files, and source media.
- Cache can often be regenerated.
- Project files and source media should be migrated, not deleted.
- Prefer changing cache/project locations in the app settings.
- Moving media manually can break project links.

## Meeting and Collaboration Apps: Zoom, Teams, Lark/Feishu, Tencent Meeting

- Recordings and exported chat files are user data; migrate before deleting.
- Cache and logs are usually less risky, but may include recent session state.
- Prefer app settings for download/recording locations.

## Browsers and Electron Apps

- Browser caches may be rebuildable.
- Profiles contain passwords, sessions, extensions, IndexedDB, and app state.
- Large IndexedDB blobs can be app data rather than cache.
- Recommend built-in browser/app storage management over manual deletion.

## NVIDIA and GPU Tooling

- Driver installers, caches, and shader caches can be sizable.
- Avoid manual deletion under `ProgramData` unless the path is clearly a documented cache.
- Prefer NVIDIA installer cleanup options or Windows storage tools.

## Games and Launchers

- Separate installed game files, saves, mods, screenshots, recordings, and download caches.
- Saves may be small but important.
- Game installations should be moved through the launcher when possible.
- Mod folders may be user-curated and not easy to recreate.
