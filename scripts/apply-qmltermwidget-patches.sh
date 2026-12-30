#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd -P)
checkout="$root/qmltermwidget"
if [[ $(git -C "$checkout" rev-parse --show-toplevel 2>/dev/null || true) != "$checkout" ]]; then
    printf '%s\n' 'Initialize QMLTermWidget with git submodule update --init --recursive.' >&2
    exit 1
fi

for patch in "$root"/patches/qmltermwidget/*.patch; do
    if git -C "$checkout" apply --reverse --check "$patch" 2>/dev/null; then
        continue
    fi
    git -C "$checkout" apply --check "$patch"
    git -C "$checkout" apply "$patch"
done
