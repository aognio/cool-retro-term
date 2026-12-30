# Remote terminal sessions

## Select and copy locally

Local Selection Mode starts enabled in new tabs. Drag to select text, double-click for a word, triple-click for a line, or right-click for the terminal’s context menu. An SSH client, multiplexer, or remote program cannot turn off this local override.

Toggle it for the current tab under **Edit**, in the context menu, or with **⌘⇧M** on macOS and **Ctrl+Shift+M** on Linux. Turning it off restores the application's requested mouse mode. Hold **Shift** to select locally without changing the tab’s mode.

Use **⌘C / ⌘V** on macOS or **Ctrl+Shift+C / Ctrl+Shift+V** on Linux. Physical **Ctrl+C** still reaches the terminal. Copy-on-select is off by default. The wheel still reaches applications that request mouse reporting; turn on **Always scroll local history with the mouse wheel** in **Settings → Advanced** to keep it local. The same settings page controls the shortcut and the default for new tabs.

## Allow a remote clipboard write

1. In an SSH session, run:

   ```sh
   printf '\033]52;c;%s\a' "$(printf '%s' 'Hello from SSH' | base64 | tr -d '\n')"
   ```

2. In the same tab, choose **Allow Once** or **Allow for Session** in the clipboard prompt.
3. Paste into a local editor to confirm the write.

**Ask** is the default. Under **Settings → Advanced → Remote Clipboard**, choose **Deny** or **Allow Writes Only** for the current tab. Save that tab as a custom profile to keep the setting in your local profile library. Imported profiles never grant clipboard permission. A prompt holds at most one request per tab, expires after 30 seconds, and cannot interrupt another tab with a modal dialog.

OSC 52 accepts padded Base64 UTF-8 text, up to 1 MiB decoded by default. `c` writes to the clipboard. `p` writes to the primary selection only on platforms where Qt supports it; on macOS it is ignored. Other targets and all read requests are ignored. An authorized empty write clears the selected clipboard. OSC 52 does not start local commands or log clipboard contents.

## Build and verify the fork

On macOS, install the Xcode command-line tools and Qt 6.10 (including **Qt 5 Compatibility** and **Qt Shader Tools**). Put Qt’s `bin` directory on `PATH`, then run from the checkout:

```sh
git submodule update --init --recursive
bash scripts/build-dmg.sh
```

The script applies the checked-in patch to the pinned QMLTermWidget checkout and puts an ad-hoc-signed DMG in the directory where you ran the command. It does not install the app. The bundle is not notarized. If you already run the installed Cool Retro Term, save your work and quit it before opening the new bundle; both builds use the same single-instance identifier.

For Linux packaging, run `bash scripts/build-appimage.sh` with Qt and the existing AppImage build dependencies available. A manual `qmake` build needs `bash scripts/apply-qmltermwidget-patches.sh` first. The patch can be applied repeatedly to the pinned dependency and does not require a private fork.

Run `python3 tests/test_tab_profiles.py` with PySide6 installed to test the QML routing. Build `tests/terminal_protocol.pro` with `TERMWIDGET_BUILD` pointing to the absolute directory of the built QMLTermWidget library. Run the resulting QtTest executable with `QT_QPA_PLATFORM=offscreen` and `QT_QUICK_BACKEND=software`. On macOS, set `DYLD_LIBRARY_PATH` to the same plugin directory. On Apple Silicon with recent Apple Clang and Qt 6.10, pass `QMAKE_APPLE_DEVICE_ARCHS=arm64 'QMAKE_CXXFLAGS+=-include arm_acle.h'` to the test’s `qmake`, as the DMG build does.

For an end-to-end check, run `python3 tests/manual_terminal_probe.py mouse --mode 1003` in a local or SSH tab. Toggle Local Selection Mode and compare the reported input. Run `python3 tests/manual_terminal_probe.py redraw --seconds 1800` in multiple tabs to generate a sustained redraw load.

## Changes in this fork

- Appearance settings apply to the current tab. New tabs retain the startup default, and the saved profile library stays shared.
- Shells start in the user's home directory unless `--workdir` is supplied.
- Added 12 modern, opaque profiles with configurable CRT effects disabled.
- Native mouse gesture ownership prevents a local press from becoming a remote drag or release. Clipboard writes are parsed separately from ordinary title sequences and require per-tab permission.
- Hidden tabs keep processing terminal output but skip display updates and CRT effect work until shown again.

Upstream QMLTermWidget [PR #53](https://github.com/Swordfish90/qmltermwidget/pull/53) by Joshua Witt informed the OSC 52 review; this fork uses a dedicated bounded parser rather than the upstream proposal’s larger general token buffer and global permission. [PR #50](https://github.com/Swordfish90/qmltermwidget/pull/50) by yokotoka identified repeated display allocations and font metrics work; this patch removes unused scratch work without assuming fixed glyph widths.
