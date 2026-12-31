# Changes in this fork

This file summarizes changes made in the `wip` fork since the upstream baseline at `1394ce8` (`Update qmltermwidget submodule`). It is a feature overview, not a release-by-release history.

## Terminal sessions and profiles

- Scope terminal profiles and their appearance settings to individual tabs; changing one tab no longer changes the others. New tabs start from the configured default profile.
- Add 12 modern Terminal.app and GNOME-inspired presets, with CRT effects disabled by default and more varied foreground/background colors.
- Add Preferences and Profiles-menu actions to make the current or selected profile the default for newly created tabs.
- Add ⌘⇧D on macOS and Ctrl+Shift+D on Linux to set the current tab's profile as the default, and ⌘⇧F / Ctrl+Shift+F to save its current font size as a profile default. Both actions show transient in-window confirmation messages.
- Preserve terminal-provided ANSI colors in modern profiles while applying profile colors to the default foreground and background.
- Start terminal sessions in the user's home directory by default. `--workdir` can supply a different initial directory.

## Local interaction and remote clipboard

- Add per-tab Local Selection Mode so local drag, word, and line selection can be used even when a remote application requests mouse reporting. Shift provides temporary local selection.
- Add per-tab policy controls for remote OSC 52 clipboard writes. Requests are bounded, can be allowed once or for a session, and are denied by default pending consent. Clipboard reads and unsupported targets are ignored.
- Keep terminal output processing in background tabs while pausing display updates and CRT effect work until a tab becomes visible.

## macOS, build, and verification

- Add a repeatable macOS DMG build that applies the QMLTermWidget patches, packages the QML module and Qt dependencies, verifies the bundle, and checks the resulting disk image.
- Add native terminal protocol and QML profile tests, plus a manual probe for mouse-reporting and redraw scenarios.
- Preserve terminal color behavior and improve native handling of mouse selection and terminal input through the fork's QMLTermWidget integration patches.

See [Remote terminal sessions](docs/remote-terminal.md) for behavior details and build/test instructions.
