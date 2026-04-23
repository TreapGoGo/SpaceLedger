# Windows Risk Matrix

Use this matrix to classify disk findings. It describes default risk, not permission to act. Always adapt to the user's evidence and goals.

## Low-Risk Candidates

Usually safe to review for cleanup or migration, but still require user confirmation:

- Recycle Bin contents.
- User temp directories such as `%LOCALAPPDATA%\Temp`.
- Old installers in `Downloads`.
- Duplicate archives, PDFs, videos, and exports.
- Crash dumps such as `.dmp`, `.hprof`, and very large application logs.
- Package-manager caches when the user can redownload dependencies.
- Clearly named old backups that are not the only copy.

Expected tradeoff: space returns quickly, but downloads or old exports may be hard to recreate if the user still needs them.

## Medium-Risk Candidates

Good candidates for careful migration or app-managed cleanup:

- Chat app file stores and attachment folders.
- Video editor caches, render caches, and project media.
- Meeting recordings and screen recordings.
- IDE indexes and caches.
- Development caches for npm, pip, uv, Yarn, Go, Rust, Playwright, and browser test tools.
- Game launcher download caches and mod folders.
- Cloud sync folders when another copy exists and sync status is understood.

Expected tradeoff: caches may rebuild slowly; project media and chat files may be personal data, not disposable cache.

## High-Risk Areas

Do not recommend manual deletion or moving:

- `C:\Windows`
- `C:\Program Files`
- `C:\Program Files (x86)`
- `C:\ProgramData\Microsoft`
- Browser profiles and password/session stores.
- Chat databases and message stores.
- Mail clients and local mailboxes.
- App databases under `AppData`.
- Registry hives and user profile state files such as `NTUSER.DAT`.
- WSL or Docker `.vhdx` files.
- `pagefile.sys`, `swapfile.sys`, and other virtual memory files.

Expected tradeoff: these can break Windows, installed apps, login state, or user data if handled manually.

## Advanced Operations

These may free meaningful space, but require explicit user intent and a separate, careful workflow:

- Disable hibernation to remove `hiberfil.sys`.
- Compact WSL or Docker virtual disks after internal cleanup.
- Export and re-import WSL distributions to another drive.
- Change Docker Desktop data-root or WSL integration storage.
- Run Windows Disk Cleanup or Storage Sense.
- Remove restore points or shrink System Protection usage.
- Clean Windows Update component store with official tools.
- Uninstall large apps through Windows settings or the app's uninstaller.

When suggesting these, explain benefits, risks, and reversibility. Do not run them as part of triage.

## Unknown Items

If a path does not match a known pattern:

- Label it `unknown`.
- Report size and location.
- Infer only broad type from extension or parent folder.
- Ask the user to identify it before recommending deletion.
- Prefer migration over deletion if it looks like personal data.

## Priority Heuristic

Use this mental model when ordering recommendations:

```text
priority = size impact + reversibility + confidence - risk
```

High priority does not mean automatic deletion. It means the item deserves user attention first.
