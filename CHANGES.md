# Changes in this fork

This file summarizes changes made in the `wip` fork since the upstream baseline at `1394ce8` (`Update qmltermwidget submodule`). It is a feature overview, not a release-by-release history.

## Terminal sessions and profiles

- Scope terminal profiles and their appearance settings to individual tabs; changing one tab no longer changes the others. Preferences names the selected profile on controls that apply to it when the name fits, and labels global font scaling separately.
- Add 12 modern presets with CRT effects disabled by default. The Terminal.app-inspired presets are Basico, Grassy, Homegrown, Novelty, Oceanic, and Pro Mode. The GNOME-inspired presets use unprefixed names: Dark, Light, Solarized Dark, Solarized Light, Tango Dark, and Ubuntu. Existing `--profile` names, saved font sizes, and defaults continue to work.
- Move profile management to its own **Profiles** tab in Preferences, with a live count of built-in and custom profiles. Set the selected profile as the default there, or set the current tab's profile as the default with ⌘⇧D on macOS or Ctrl+Shift+D on Linux.
- Open a named profile directly from **File → New Window** or **File → New Tab**. Both menus list recent profiles first and offer a searchable **More Profiles…** picker. Adjust the menu limit in **Preferences → Advanced**.
- Configure new windows and new tabs independently in **Preferences → General**. Each can use the default or last-used named profile, and the default directory or last working directory. Selecting a named profile from the menu overrides the profile preference for that launch.
- Start in the user's home directory by default. `--workdir` can specify a different initial directory. **Last working directory** uses the current terminal's local directory when available, then falls back to the last valid directory or the default.
- Save the current font size for a built-in or custom profile with ⌘⇧F on macOS or Ctrl+Shift+F on Linux. New windows and tabs using that profile start at its saved size, even after restarting. Other open sessions keep their current size.
- Preserve terminal-provided ANSI colors in modern profiles while applying profile colors to the default foreground and background.
- Hover over a name in **Preferences → Profiles** or the **More Profiles…** picker for three seconds to see a live CRT preview with fixed, colored sample text. Move the pointer to fade it out. Previews do not launch a shell or change the active profile.

## Local interaction and remote clipboard

- Add per-tab Local Selection Mode so local drag, word, and line selection can be used even when a remote application requests mouse reporting. Shift provides temporary local selection.
- Add per-tab policy controls for remote OSC 52 clipboard writes. Requests are bounded, can be allowed once or for a session, and are denied by default pending consent. Clipboard reads and unsupported targets are ignored.
- Keep terminal output processing in background tabs while pausing display updates and CRT effect work until a tab becomes visible.

## macOS, build, and verification

- Add a repeatable macOS DMG build that applies the QMLTermWidget patches, packages the QML module and Qt dependencies, verifies the bundle, and checks the resulting disk image.
- Add native terminal protocol and QML profile tests, plus a manual probe for mouse-reporting and redraw scenarios.
- Preserve terminal color behavior and improve native handling of mouse selection and terminal input through the fork's QMLTermWidget integration patches.

See [Remote terminal sessions](docs/remote-terminal.md) for behavior details and build/test instructions.
