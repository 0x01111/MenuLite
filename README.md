# MenuLite

[English](README.md) | [简体中文](README.zh-CN.md)

[![CI](https://github.com/0x01111/MenuLite/actions/workflows/ci.yml/badge.svg)](https://github.com/0x01111/MenuLite/actions/workflows/ci.yml)
[![Platform](https://img.shields.io/badge/platform-macOS%2012%2B%20(Universal)-blue.svg)](#compatibility)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

A lightweight bilingual AppKit menu bar system monitor for **macOS 12+** (Intel & Apple Silicon Universal binary). No external runtime, elevated privileges, or separate background daemon. All monitoring runs locally; only manual or opt-in update checks contact GitHub.

![MenuLite theme preview](docs/themes.png)

---

## Quick Start

### Option A: Download Prebuilt Release
1. Download **`MenuLite-*-Universal.dmg`** (or `.zip`) from [GitHub Releases](https://github.com/0x01111/MenuLite/releases).
2. Open the DMG and drag **`MenuLite.app`** into **Applications**.
3. Launch **`MenuLite.app`**. If macOS Gatekeeper warns on first open because builds are ad-hoc signed, right-click **`MenuLite.app`** → **Open**.

### Option B: Build & Install from Source
Requirements: macOS 12+ with the macOS SDK and Swift compiler (Xcode Command Line Tools: `xcode-select --install`).

```sh
git clone https://github.com/0x01111/MenuLite.git
cd MenuLite
./test.sh
./build.sh
cp -R build/MenuLite.app /Applications/
open /Applications/MenuLite.app
```

Run `./package.sh` to build and verify a Universal DMG, ZIP, and SHA-256 checksum in `build/`.

---

## How to Use

Click the **CPU / RAM** status item in the menu bar to open the popover, or open **Monitor & Settings** from the menu (double-clicking a running copy also brings up settings; only one instance runs at a time). There is no Dock icon; use **Quit** at the bottom of the menu to exit.

### Menu Bar Customization
- **Fields & Refresh Interval**: Choose which fields to show (`CPU`, `RAM`, network, disk R/W, etc.) and pick a **1 / 3 / 5 / 10 s** refresh interval (default **3 s**). Settings are saved automatically.
- **Two-line compact layout & CPU sparkline**: Toggle independently. Single selected field stays on one line; sparkline shows the last 16 total CPU samples.
- **Reorder, Icons & Font Size**: Drag enabled fields inside **Monitor & Settings** to reorder them, switch to icon labels, or adjust the single-line font size (two-line stays 9 pt).
- **Color Themes**: Choose System, Teal, Blue, Violet, Rose, or Amber. High CPU load coloring is enabled by default (orange at 75%, red at 90% total CPU).

### Monitor & Settings (v1.0.0)
- **History Trends**: In-memory 5, 15, or 60-minute charts for CPU, memory, network, and disk (orange = upload / write). History resets when the app restarts.
- **Apps & Connections**: Samples every 3 s, grouping helpers under their parent app bundle and standalone processes by name. Process CPU uses `100% = 1 logical core`; RSS may double-count shared pages. TCP counts readable established sockets (no endpoints or payloads are stored).
- **Alerts (opt-in)**: Off by default and requires macOS notification permission. CPU and temperature alerts trigger after 30 s above threshold; low battery only alerts on battery power. Each alert type has a 15-minute cooldown. Temperature alerts require SmartFan.
- **Updates (opt-in)**: Off by default. Can check manually or daily against GitHub Releases. Prompts before downloading, verifies the publisher Ed25519 signature and version, swaps the bundle atomically, and relaunches.

### Battery, SSD & Optional SmartFan
- **Battery**: Full charge vs. design capacity ratio (can exceed 100%), cycle count, and battery-terminal power (positive = charging, negative = discharging).
- **NVMe SSD**: Reads native SMART data from the first supported internal NVMe drive every 5 minutes (no `smartctl` needed). Host writes are tracked relative to the first sample of the current local day.
- **Temperature & Fan (optional)**: Read-only from `/var/run/smartfan_state.json` if [SmartFan](https://github.com/0x01111/SmartFan) is installed. Shows `—` when missing or stale (>15 s). MenuLite never writes to the SMC.

### Launch at Login
Place `MenuLite.app` in `/Applications` before enabling **Launch at Login**.
- **macOS 12**: Writes `~/Library/LaunchAgents/io.github.0x01111.MenuLite.plist`. Uncheck before moving or deleting the app.
- **macOS 13+**: Uses `SMAppService` (macOS may ask you to confirm in Login Items settings).

---

## Reading the Numbers

- **CPU**: Busy time across all logical cores (`100%` = full machine). Process view uses single-core scale (`100%` = 1 core).
- **Memory**: Estimated from active + wired + compressor physical pages (may differ slightly from Activity Monitor).
- **Network**: Sums active `en*` interfaces, skipping VPN tunnels. Wait one interval after launch or wake.
- **Disk I/O**: Sums `IOBlockStorageDriver` counters (may include external or virtual disks). First sample after attaching a device is excluded.

---

## Privacy & Uninstall

- Curves stay in memory only; settings and today's SSD baseline are stored in local `UserDefaults`.
- **No monitoring data is ever uploaded.** Only manual or opted-in update checks contact GitHub.
- **Uninstall**: Uncheck **Launch at Login** if enabled, quit MenuLite from the menu bar, and delete `/Applications/MenuLite.app`.

---

## Release Signing

The release machine stores the Ed25519 signing key outside this repository. Run `SIGN_RELEASE=1 ./package.sh` to build, sign, and verify the Universal ZIP and run update-tamper checks. Publish the `.zip` and its matching `.zip.sig` together (rebuilding changes the ZIP bytes). Update signature verification is independent from Apple notarization.

---

## Compatibility

- Requires **macOS 12+**.
- Ships both **`x86_64`** and **`arm64`** slices in one Universal binary.
- Runtime tested on Intel macOS 12.7.6. Apple Silicon may omit certain battery or NVMe metrics; SmartFan temperature/fan readings require a compatible daemon.
- Builds are ad-hoc signed and not notarized.

## License

[MIT](LICENSE)
