# WorkBuddy for Linux (unofficial)

Run the **WorkBuddy AI Agent desktop app** on Linux by repackaging the official
Windows build for the stock Electron runtime.

> **This is an unofficial community project.** It is not affiliated with,
> endorsed by, or supported by Tencent. It does not contain or redistribute any
> Tencent binaries. You must download the official Windows installer yourself.
> Use at your own risk and make sure this is permitted where you live.

---

## Why does this exist?

WorkBuddy ships desktop builds for Windows and macOS. The application itself is
an Electron app, and its JavaScript already contains Linux code paths (AppImage
self-update, Linux update service, Linux `node-pty` prebuilds). However, the
official Linux download channel is currently stale/unavailable, so there is no
working Linux package to install.

This project takes the official Windows installer, extracts the Electron
payload, and rebuilds it against a stock Linux Electron runtime. A small,
length-preserving patch to `app.asar` is applied so the app no longer depends on
a Tencent-patched Electron native binding.

Tested with **WorkBuddy 5.11.7** on Ubuntu (GNOME, X11), x86_64.

## Requirements

- Linux **x86_64**
- `curl`, `7z` (p7zip), `unzip`, `tar`, `xz`
- ~6 GB of free disk space during the build
- The official **Windows** installer, e.g.
  `WorkBuddy-win32-x64-user-5.11.7.xxxxx-xxxxxxxx.exe`

Install the build tools on Debian/Ubuntu:

```bash
sudo apt install p7zip-full curl unzip tar xz-utils
```

## Install from a prebuilt release

If a release archive is available on the
[Releases](https://github.com/DeepSpaceGo/workbuddy-linux/releases) page:

```bash
tar -xf workbuddy-linux-5.11.7-x86_64.tar.zst
./run.sh
```

Or, if a `.AppImage` is attached to the release:

```bash
chmod +x WorkBuddy-5.11.7-x86_64.AppImage
./WorkBuddy-5.11.7-x86_64.AppImage
```

> A release archive contains Tencent's WorkBuddy binaries. If you prefer not to
> rely on redistributed binaries, build from the official installer instead.

## One-command build

`bootstrap.sh` resolves the latest official Windows installer through the
WorkBuddy update API, verifies its SHA-256, downloads it, and builds everything:

```bash
chmod +x bootstrap.sh build.sh run.sh install.sh
./bootstrap.sh
```

## Build from the installer manually

1. Download the Windows installer from the official WorkBuddy website and place
   it in this directory (or anywhere you like).
2. Run:

```bash
chmod +x build.sh run.sh install.sh
./build.sh ./WorkBuddy-win32-x64-user-5.11.7.xxxxx-xxxxxxxx.exe
```

If the installer is in the repository root, `./build.sh` will find it
automatically.

The script will:

1. Unpack the NSIS installer and the inner `app-64.7z`.
2. Download the matching stock **Electron 37.10.3** Linux runtime.
3. Copy `app.asar` and `app.asar.unpacked` from the Windows build.
4. Download bundled **Node 22.22.2** and **Python 3.13.12** runtimes.
5. Patch `app.asar` (see [How it works](#how-it-works)).
6. Add the Linux **koffi** native prebuild.
7. Produce a ready-to-run app in `dist/`.

## Run

```bash
./run.sh
```

The app stores its data in `~/.workbuddy-ai` (same as the official builds).

### Desktop entry

```bash
./install.sh
```

This writes `~/.local/share/applications/workbuddy.desktop` so WorkBuddy appears
in your application menu.

## Build an AppImage

```bash
./make-appimage.sh
# -> WorkBuddy-5.11.7-x86_64.AppImage
```

The AppImage bundles everything (including the Node and Python runtimes) into a
single file and passes `--no-sandbox` to Chromium via its `AppRun`. If FUSE is
not available on the target machine, run it with
`--appimage-extract-and-run`.

## How it works

The Windows installer is an NSIS self-extracting archive containing
`$PLUGINSDIR/app-64.7z`, which holds a normal Electron application:

```
WorkBuddyAI.exe        # Electron binary
resources/app.asar     # the application (JavaScript)
resources/app.asar.unpacked/  # native modules
```

The rebuild swaps `WorkBuddyAI.exe` for a stock Linux Electron binary and keeps
the application payload. Two things need fixing:

### 1. Missing native binding

WorkBuddy is compiled against a **Tencent-patched Electron** (`37.10.3-43`) that
adds a native `electron.workbuddyStorage` binding. Stock Electron does not have
it, and the credential/storage bootstrap aborts with:

> Workbuddy failed to load a critical component

`scripts/patch-asar.mjs` replaces the single call site with an inline key
payload and relaxes two local key-validation helpers. All edits are
**length-preserving**, so the asar container remains structurally valid.

### 2. Bundled runtimes

The app expects Linux Node and Python runtimes under `resources/runtime/`. The
Windows installer only ships Windows runtimes, so the build downloads the
official Linux builds and places them at:

```
dist/resources/runtime/node/bin/node
dist/resources/runtime/python/bin/python3
```

The app links these into `~/.workbuddy-ai/binaries` on first start.

## What works

- Application starts and renders the full UI
- Sign-in flow (opens the system browser; a "copy login link" fallback exists)
- Main workspace, task composer, experts/library views
- Local Node/Python tool runtime

## Known limitations

- **Windows-only native modules** have no Linux builds, so some integrations are
  unavailable:
  - Enterprise IM / WeCom (`im-napi`, `im_channels_native`, `wwapi-electron`)
  - WeChat local-data decoder (`wechat-copydata-decoder`)
- Qimei/Turing device fingerprinting is disabled on Linux by the app itself.
- The Chromium sandbox is disabled (`--no-sandbox`) because the bundled
  `chrome-sandbox` helper is not setuid on most systems.
- Auto-update is effectively disabled: the app points at the official Linux
  channel, which is stale/unavailable.
- The patch is pinned to the **5.11.7** payload. Other versions may move the
  patched code; `patch-asar.mjs` will fail loudly if a pattern is missing.

## Troubleshooting

**"Workbuddy failed to load a critical component"**
The asar patch did not apply. Make sure you built from the expected version and
that `scripts/patch-asar.mjs` printed three `patched ...` lines.

**Blank window / GPU crash**
Try:

```bash
./run.sh --disable-gpu
```

**Wayland issues**
Force X11:

```bash
./run.sh --ozone-platform=x11
```

**Sign-in browser does not open**
The app uses `xdg-open`. On headless systems, click **Copy Login Link** and open
it in a browser manually.

**Build fails at `7z`**
Install `p7zip-full`.

## Uninstall

```bash
rm -rf dist .build
rm -f ~/.local/share/applications/workbuddy.desktop
# optional: remove app data
rm -rf ~/.workbuddy-ai
```

## Publishing a release

Maintainers can package a built app and attach it to a GitHub Release:

```bash
./build.sh <installer.exe>
./release.sh          # tar.zst
./make-appimage.sh    # AppImage
gh release create v5.11.7 \
  workbuddy-linux-5.11.7-x86_64.tar.zst \
  workbuddy-linux-5.11.7-x86_64.tar.zst.sha256 \
  WorkBuddy-5.11.7-x86_64.AppImage \
  WorkBuddy-5.11.7-x86_64.AppImage.sha256 \
  --title "WorkBuddy 5.11.7 for Linux" \
  --notes "Unofficial Linux build. See README for details."
```

`release.sh` uses zstd if available, otherwise xz.

> Publishing a release archive redistributes Tencent's WorkBuddy binaries and
> may violate the upstream license. Do this only if you accept that risk.

## Legal

WorkBuddy, CodeBuddy, and related marks are trademarks of Tencent. This
repository itself contains only build scripts and documentation (MIT licensed).
It does not include the WorkBuddy application, the Windows installer, or any
Tencent binaries. Release archives, if published by maintainers, are a separate
matter and may redistribute Tencent binaries. You are responsible for obtaining
the installer lawfully and for complying with the applicable license terms. This
project is provided "as is", without warranty of any kind.
