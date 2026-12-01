# Mac Legacy Inspector (MLI)

[日本語 README はこちら (README_ja.md)](./README_ja.md)

A lightweight, **100% native Swift** macOS utility to audit and triage legacy Intel-only apps, launch agents/daemons, KEXTs, `/usr/local` leftovers, and orphaned files remaining on Apple Silicon Macs — with **zero external dependencies** (no Python, no Homebrew, no Xcode Command Line Tools required).

---

## Features

- **100% Native Swift Scanner**: Direct Mach-O / FAT binary header parsing (arm64 / x86_64 / i386 / PPC) with zero external runtime dependencies.
- **Cross-Check Against macOS System Report**: Automatically compares MLI's direct scan with `system_profiler SPApplicationsDataType` and highlights matched items, MLI-only findings, and System Report-only apps (e.g., `/Library/Printers` or deep subfolders).
- **8 Inspection Categories**:
  - Applications (`/Applications`, `~/Applications`)
  - LaunchAgents & LaunchDaemons (including broken plists whose launch target no longer exists)
  - `/usr/local` binaries, Frameworks, and legacy directories (including Intel Homebrew symlinks)
  - Kernel Extensions (`KEXT`) & System Extensions
  - `PrivilegedHelperTools`, `Internet Plug-Ins`, `PreferencePanes`
  - Orphaned `Application Support` folders (3+ years old with no matching installed app)
  - Non-Apple installer package history (`pkgutil`)
- **Fast 3-State Triage (`Unset → Delete → Keep`)**:
  - 1-click toggle button on every row, plus bulk `Select All (Del)` (protects items marked `Keep`) and `Clear All`.
  - Auto-saves triage decisions and notes to `~/Library/Application Support/Mac Legacy Inspector/decisions.json`.
  - 1-click **Copy AI Prompt** to ask any AI assistant about an unfamiliar binary or daemon.
- **Safe Trash-Move Script Export (`.txt`)**:
  - MLI `v1.x` never deletes files directly inside the app.
  - Export items marked `Delete` (filtered strictly to the current scan results) as a human-readable shell script with a **1-line safety lock** at the top.
  - Moves items into `~/.Trash/MLI_Trash_<timestamp>/` while preserving original file ownership and permissions, plus a `manifest.txt` recording original paths, owners, and modes (restore manually via `sudo mv` using `manifest.txt`; note that Terminal may require Full Disk Access to write to `~/.Trash`).
- **Bilingual UI (English / Japanese)**: Auto-detects macOS system language and supports instant live switching from the Top Menu or `Language` menu bar.
- **Built-in Scan Safety Guards**: Live elapsed timer, 30s/90s heartbeat notices, Stop button, 300s timeout, and `scan.log` in Application Support.

---

## Requirements

- **Apple Silicon Mac** (M1 / M2 / M3 / M4 or later)
- **macOS 14.0 (Sonoma) or later**
- No administrator password required for scanning (only needed if you choose to run the exported Trash-move script on system paths like `/Applications` or `/Library`).

---

## Installation

1. Download `Mac-Legacy-Inspector-v1.6.2.dmg` (or `.zip`) from the Releases page.
2. Drag **`Mac Legacy Inspector.app`** into your `Applications` folder.
3. **First launch (unnotarized / ad-hoc signed builds)**:
   - On macOS 15+, if Gatekeeper warns about an unidentified developer, open **System Settings → Privacy & Security**, scroll down to Security, and click **Open Anyway**.
   - *(Builds signed and notarized with an Apple Developer ID launch directly with no warning.)*

---

## Build from Source

```bash
git clone <repository-url>
cd MLI
./build.sh
```

To build distribution packages (`.dmg`, `.zip`, and `SHA256SUMS.txt` in `dist/`):

```bash
./release-check.sh
./package.sh
```

---

## Data Storage & Uninstall

### Where MLI Stores Data
1. **Scan data, triage decisions & logs**:
   - `~/Library/Application Support/Mac Legacy Inspector/`
     - `decisions.json` (triage decisions and notes)
     - `scan_result.json` (last scan cache)
     - `scan.log` (scan log)
2. **App preferences (language, window state)**:
   - `~/Library/Preferences/com.iorisoft.mac-legacy-inspector.plist`
3. **Saved window state** (created automatically by macOS):
   - `~/Library/Saved Application State/com.iorisoft.mac-legacy-inspector.savedState`

### Clean Reset (Keep App, Clear Settings & Data)
Quit MLI, then run in Terminal:

```bash
rm -rf "$HOME/Library/Application Support/Mac Legacy Inspector"
defaults delete com.iorisoft.mac-legacy-inspector 2>/dev/null || true
rm -rf "$HOME/Library/Saved Application State/com.iorisoft.mac-legacy-inspector.savedState"
```

### Complete Uninstall
Move `Mac Legacy Inspector.app` from `/Applications` to the Trash (or delete it), then run the reset commands above:

```bash
rm -rf "/Applications/Mac Legacy Inspector.app"
rm -rf "$HOME/Library/Application Support/Mac Legacy Inspector"
defaults delete com.iorisoft.mac-legacy-inspector 2>/dev/null || true
rm -rf "$HOME/Library/Saved Application State/com.iorisoft.mac-legacy-inspector.savedState"
```

---

## Roadmap

- **`v1.x.x` — MLI (Mac Legacy Inspector)**: Inspection, triage, and safe Trash-move script export (this repository).
- **`v2.0.0+` — MLIC (Mac Legacy Inspector and Cleaner)**: Planned separate project adding built-in quarantine & cleaning workflows.

---

## License

MIT License — Copyright (c) 2026 IORI SOFT. See [LICENSE](./LICENSE).
