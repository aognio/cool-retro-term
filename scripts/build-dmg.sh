#!/usr/bin/env bash
set -euo pipefail
set -x

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
OLD_CWD="$(pwd -P)"
APP="cool-retro-term.app"
QML_DIR="$REPO_ROOT/app/qml"
JOBS="${JOBS:-$(sysctl -n hw.ncpu 2>/dev/null || echo 4)}"
VERSION="$(git -C "$REPO_ROOT" describe --tags --always --dirty=-dirty 2>/dev/null || true)"
if [ -z "$VERSION" ]; then
    VERSION="unknown"
fi

if [[ -n ${QT_DIR:-} ]]; then
    QT_BIN="${QT_DIR%/}/bin"
else
    if ! command -v qmake >/dev/null; then
        echo "Set QT_DIR to the Qt SDK prefix or put qmake on PATH." >&2
        exit 1
    fi
    QT_BIN="$(qmake -query QT_HOST_BINS)"
fi
QT_BIN="$(cd "$QT_BIN" && pwd -P)"

# Never deploy over a previously populated bundle.
mkdir -p "$REPO_ROOT/build"
BUILD_DIR="$(mktemp -d "$REPO_ROOT/build/dmg.XXXXXX")"
bash "$REPO_ROOT/scripts/apply-qmltermwidget-patches.sh"
pushd "$BUILD_DIR"
unset DYLD_LIBRARY_PATH DYLD_FALLBACK_LIBRARY_PATH DYLD_FRAMEWORK_PATH DYLD_FALLBACK_FRAMEWORK_PATH
unset QML_IMPORT_PATH QML2_IMPORT_PATH QT_PLUGIN_PATH

QMAKE_ARGS=(CONFIG+=release CONFIG+=terminal_tests)
if [[ $(uname -m) == arm64 ]]; then
    # Qt 6.10's qyieldcpu.h needs this declaration with newer Apple Clang.
    QMAKE_ARGS+=(QMAKE_APPLE_DEVICE_ARCHS=arm64 'QMAKE_CXXFLAGS+=-include arm_acle.h')
fi
"$QT_BIN/qmake" "${QMAKE_ARGS[@]}" "$REPO_ROOT/cool-retro-term.pro"
make -j"$JOBS"

# Run the native suite from outside the build tree to catch dyld/CWD regressions.
(cd / && "$BUILD_DIR/tests/terminal_protocol")

# Deploy the custom module like Qt's own QML modules: resources under Resources/qml,
# a relative symlink to the plugin under PlugIns/quick, and frameworks under Frameworks.
"$QT_BIN/macdeployqt" "$APP" -qmldir="$QML_DIR" -qmlimport="$BUILD_DIR/qmltermwidget" \
    -appstore-compliant

# Cool Retro Term uses SQLite; the optional Mimer driver requires a separate client.
MIMER_PLUGIN="$APP/Contents/PlugIns/sqldrivers/libqsqlmimer.dylib"
if [[ -f "$MIMER_PLUGIN" ]]; then
    mv "$MIMER_PLUGIN" "$BUILD_DIR/"
fi
python3 "$REPO_ROOT/scripts/verify-macos-bundle.py" --finalize "$APP"
DMG_OUT="${APP%.app}-${VERSION}.dmg"
hdiutil create -volname "${APP%.app}" -srcfolder "$APP" -ov -format UDZO "$DMG_OUT"
hdiutil verify "$DMG_OUT"
mv "$BUILD_DIR/$DMG_OUT" "$OLD_CWD/$DMG_OUT"
popd
