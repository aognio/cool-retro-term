#!/usr/bin/env python3
"""Reject incomplete, unsigned, or non-relocatable macOS release bundles."""

import argparse
import platform
import re
import subprocess
from pathlib import Path


MACHO_MAGICS = {
    b"\xcf\xfa\xed\xfe", b"\xce\xfa\xed\xfe",  # thin Mach-O
    b"\xca\xfe\xba\xbe", b"\xca\xfe\xba\xbf",  # universal Mach-O
}
DYLIB_COMMANDS = {
    "LC_LOAD_DYLIB", "LC_LOAD_WEAK_DYLIB", "LC_REEXPORT_DYLIB",
    "LC_LOAD_UPWARD_DYLIB", "LC_LAZY_LOAD_DYLIB",
}


def load_commands(binary, arch):
    output = subprocess.check_output(["otool", "-arch", arch, "-l", binary], text=True)
    return re.findall(r"\bcmd (LC_\w+)\n\s+cmdsize \d+\n\s+(?:path|name) (.+) \(offset \d+\)", output)


def verify(bundle, arch, finalize):
    contents = bundle / "Contents"
    executable = contents / "MacOS/cool-retro-term"
    module = contents / "Resources/qml/QMLTermWidget"
    plugin = contents / "PlugIns/quick/libqmltermwidget.dylib"
    link = module / plugin.name
    for asset in ("qmldir", "QMLTermScrollbar.qml", "color-schemes", "kb-layouts"):
        if not (module / asset).exists():
            raise ValueError(f"Missing QMLTermWidget asset: {asset}")
    if not link.is_symlink() or link.readlink().is_absolute() or link.resolve() != plugin:
        raise ValueError(f"Expected a relative QML plugin symlink: {link} -> {plugin}")

    def expand(path, loader):
        for token, base in (("@executable_path/", executable.parent), ("@loader_path/", loader.parent)):
            if path.startswith(token):
                return (base / path[len(token):]).resolve()
        raise ValueError(f"{loader}: unexpected runtime path {path}")

    def runpaths(commands, loader):
        paths = []
        stale = []
        for cmd, path in commands:
            if cmd != "LC_RPATH":
                continue
            resolved = expand(path, loader)
            if resolved.is_relative_to(bundle) and resolved.is_dir():
                paths.append(resolved)
            elif finalize and path.startswith("@loader_path/"):
                # Some Qt plugins retain relative SDK runpaths after macdeployqt.
                stale.extend(["-delete_rpath", path])
            else:
                raise ValueError(f"{loader}: invalid bundle runpath {path}")
        if stale:
            subprocess.run(["install_name_tool", *stale, loader], check=True)
        return paths

    main_commands = load_commands(executable, arch)
    if ("LC_RPATH", "@executable_path/../Frameworks") not in main_commands:
        raise ValueError(f"{executable}: missing bundle Frameworks runpath")
    if ("LC_ID_DYLIB", f"@rpath/{plugin.name}") not in load_commands(plugin, arch):
        raise ValueError(f"{plugin}: incorrect install name")
    main_paths = runpaths(main_commands, executable)

    count = 0
    for binary in contents.rglob("*"):
        if binary.is_symlink() or not binary.is_file():
            continue
        with binary.open("rb") as stream:
            if stream.read(4) not in MACHO_MAGICS:
                continue
        subprocess.run(["lipo", binary, "-verify_arch", arch], check=True)
        commands = load_commands(binary, arch)
        paths = runpaths(commands, binary) + main_paths
        for cmd, dependency in commands:
            if cmd not in DYLIB_COMMANDS or dependency.startswith(("/usr/lib/", "/System/Library/")):
                continue
            if dependency.startswith("@rpath/"):
                candidates = [path / dependency[len("@rpath/"):] for path in paths]
            else:
                candidates = [expand(dependency, binary)]
            if not any(path.is_file() and path.resolve().is_relative_to(bundle) for path in candidates):
                raise ValueError(f"{binary}: unresolved dependency {dependency}")
        count += 1

    if finalize:
        # Re-sign nested code and the outer bundle after Mach-O edits.
        subprocess.run(["codesign", "--force", "--deep", "--sign", "-", bundle], check=True)
    subprocess.run(["codesign", "--verify", "--deep", "--strict", bundle], check=True)
    print(f"Verified {count} {arch} Mach-O files, QMLTermWidget layout and bundle signature.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bundle", type=Path)
    parser.add_argument("--arch", default=platform.machine())
    parser.add_argument("--finalize", action="store_true", help="remove stale Qt runpaths and ad-hoc sign")
    args = parser.parse_args()
    try:
        verify(args.bundle.resolve(strict=True), args.arch, args.finalize)
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
