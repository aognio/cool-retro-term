"""Run with PySide6: python3 tests/test_tab_profiles.py.

Use Qt offscreen with test doubles for the native font manager and PTY widget.
"""

import os
import sys
import tempfile
from pathlib import Path

os.environ['QT_QPA_PLATFORM'] = 'offscreen'
os.environ['QT_QUICK_BACKEND'] = 'software'
os.environ['QT_QUICK_CONTROLS_STYLE'] = 'Fusion'
from PySide6.QtCore import QUrl, qInstallMessageHandler
from PySide6.QtGui import QKeySequence, QWindow
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication
from PySide6.QtQml import QQmlApplicationEngine, QQmlExpression, QQmlIncubationController, qmlContext

app = QApplication(['test_profiles', '--default-settings'])
with tempfile.TemporaryDirectory() as tmp:
    tmp = Path(tmp)
    modules = {
        'CoolRetroTerm': {
            'FontManager': '''import QtQuick
QtObject {
    property real baseFontScaling: 0.75
    property real fontScaling: 1
    property int rasterization: 0
    property int fontSource: 0
    property real fontWidth: 1
    property real lineSpacing: 0.1
    property bool lowResolutionFont: rasterization !== 4
    property string fontName: "TERMINESS_SCALED"
    property ListModel filteredFontList: ListModel {}
    signal terminalFontChanged(string family, int pixelSize, int lineSpacing, real screenScaling, real fontWidth, string fallback, bool lowResolutionFont)
    function refresh() { terminalFontChanged("Monospace", 14, 0, 1, fontWidth, "", lowResolutionFont) }
}''',
        },
        'QMLTermWidget': {
            'QMLTermWidget': '''import QtQuick
Item {
    property size textureSize
    property bool fullCursorHeight
    property bool blinkingCursor
    property string colorScheme
    property color defaultForegroundColor
    property color defaultBackgroundColor
    property QtObject session
    property size terminalSize: Qt.size(80, 24)
    property size fontMetrics: Qt.size(8, 16)
    property bool terminalUsesMouse: false
    property bool forceLocalSelection
    property bool localScrollbackOnly
    property bool copyOnSelect
    property bool visualUpdatesEnabled
    function cancelMouseGesture() {}
    property int lineSpacing
    property bool antialiasText
    property bool smooth
    property bool enableBold
    property bool enableItalic
    property font font
    signal imagePainted()
    function update() {}
}''',
            'QMLTermSession': '''import QtQuick
QtObject {
    property string title
    property string initialWorkingDirectory
    property int clipboardPolicy
    property int osc52MaxBytes
    property bool clipboardWritePending: false
    signal clipboardConsentRequested(bool primarySelection, int byteCount)
    function resolveClipboardWrite(allow, rememberForSession) {}
    signal finished()
    function setArgs(args) {}
    function startShellProgram() {}
}''',
            'QMLTermScrollbar': '''import QtQuick
Item { property Item terminal }''',
        },
    }
    for module, types in modules.items():
        directory = tmp / module
        directory.mkdir()
        version = '1.0' if module == 'CoolRetroTerm' else '2.0'
        (directory / 'qmldir').write_text(f'module {module}\n' + ''.join(f'{t} {version} {t}.qml\n' for t in types))
        for name, source in types.items():
            (directory / (name + '.qml')).write_text(source)

    errors = []
    def message_handler(kind, ctx, message):
        if not any(x in message for x in ('deprecated', 'qrc:/shaders/', 'non-optimal', 'Populating font family aliases', 'This plugin does not support raise()')):
            errors.append(message)
            print(message, file=sys.stderr)
    qInstallMessageHandler(message_handler)
    engine = QQmlApplicationEngine()
    engine.addImportPath(str(tmp))
    engine.setOfflineStoragePath(str(tmp / 'storage'))
    for name, value in dict(appVersion='test', defaultCmd='', defaultCmdArgs=[], workdir='/tmp').items():
        engine.rootContext().setContextProperty(name, value)
    engine.load(QUrl.fromLocalFile(str(Path(__file__).resolve().parents[1] / 'app/qml/main.qml')))
    assert engine.rootObjects(), 'QML could not launch'
    root = engine.rootObjects()[0]
    controller = QQmlIncubationController()
    engine.setIncubationController(controller)
    def flush():
        for _ in range(100):
            controller.incubateFor(30)
            QTest.qWait(10)
            if not controller.incubatingObjectCount():
                return
        assert controller.incubatingObjectCount() == 0
    flush()

    def evaluate(source):
        expression = QQmlExpression(qmlContext(root), root, source)
        value, undefined = expression.evaluate()
        assert not expression.hasError(), expression.error().toString()
        return value

    assert evaluate('''(() => {
        windowsModel.get(0).window.contentItem.children.find(item => item.addTab !== undefined).addTab()
        createWindow()
        return true
    })()''')
    flush()
    assert evaluate('''(() => {
        const assert = (ok, msg) => { if (!ok) throw Error(msg) }
        const profile = name => appSettings.profilesList.get(appSettings.getProfileIndexByName(name)).obj_string
        const w1 = windowsModel.get(0).window
        const tabs = w => w.contentItem.children.find(item => item.addTab !== undefined)
        const a = tabs(w1)
        const initial = JSON.stringify(appSettings.defaultProfile.snapshot())
        assert(JSON.stringify(a.currentProfile.snapshot()) === initial, 'new tab starts with default')
        assert(a.currentIndex === 1, 'new tab is active')
        const w2 = windowsModel.get(1).window
        const b = tabs(w2)
        const a2 = a.currentProfile
        const b1 = b.currentProfile
        w1.showSettings()
        assert(w1.settingsWindow.terminalProfile === a2, 'settings target the current tab')
        w1.applyProfile(profile('GNOME Solarized Dark'))
        assert(a2._backgroundColor === '#002b36' && a2.burnIn === 0 && a2.rasterization === 4, 'new profile applied to active tab')
        assert(a2.fontName === 'JETBRAINS_MONO', 'font manager received the profile')
        assert(a2.snapshot().preserveTerminalColors && !b1.preserveTerminalColors,
               'the modern profile enables native colors on its own tab only')
        const shader = a.children[0].children.find(item => item.currentIndex === a.currentIndex).children
            .find(item => item.terminalProfile === a2)
        assert(shader && shader.backgroundColor.toString() === '#002b36', 'active renderer uses the tab profile')
        const terminal = shader.children.find(item => item.mainTerminal !== undefined).mainTerminal
        assert(terminal.defaultForegroundColor.toString() === '#839496' &&
               terminal.defaultBackgroundColor.toString() === '#002b36', 'native default colors match the profile')
        assert(shader.chromaColor < 0 && shader.dynamicFragmentPath().endsWith('_chroma1.frag.qsb'),
               'modern profile uses the native color path, even at zero phosphor chroma')
        w1.applyProfile(profile('Monochrome Green'))
        assert(!a2.preserveTerminalColors && terminal.defaultForegroundColor.toString() === '#ffffff' &&
               terminal.defaultBackgroundColor.toString() === '#000000', 'retro profiles restore phosphor tint')
        w1.applyProfile(profile('GNOME Solarized Dark'))
        assert(shader.renderingActive && shader.localSelectionMode, 'active tab renders and defaults to local selection')
        shader.localSelectionMode = false
        assert(JSON.stringify(b1.snapshot()) === initial, 'another window did not change')
        a.currentIndex = 0
        const a1 = a.currentProfile
        assert(w1.settingsWindow.terminalProfile === a1, 'settings follow a tab switch')
        assert(!shader.renderingActive && !shader.localSelectionMode && a.currentTerminal.localSelectionMode,
               'inactive rendering stalls without changing either tab interaction mode')
        w2.showSettings()
        assert(w2.settingsWindow.terminalProfile === b1 && w1.settingsWindow.terminalProfile === a1, 'settings are bound to the originating window')
        assert(JSON.stringify(a1.snapshot()) === initial, 'another tab did not change')
        assert(a1.fontManager !== a2.fontManager, 'different tabs have different font managers')
        w2.applyProfile('{"fontColor":"#112233","fontWidth":1.15,"brightness":0.75}')
        assert(b1.fontWidth === 1.15 && b1._fontColor === '#112233' && b1.brightness === 0.75 && b1.burnIn === a1.burnIn, 'partial profile preserves unrelated settings')
        w1.applyProfile('{"fontColor":"#445566"}')
        assert(a1._fontColor === '#445566' && b1._fontColor === '#112233' && a2._fontColor === '#839496', 'tab switching routes to the new target')
        a.addTab()
        assert(JSON.stringify(a.currentProfile.snapshot()) === initial, 'new tab still uses unchanged default')
        return true
    })()''')
    flush()
    assert evaluate('''(() => {
        const assert = (ok, msg) => { if (!ok) throw Error(msg) }
        const a = windowsModel.get(0).window.contentItem.children.find(item => item.addTab !== undefined)
        const initial = JSON.stringify(appSettings.defaultProfile.snapshot())
        a.closeTab(0)
        assert(a.currentIndex === 1 && JSON.stringify(a.currentProfile.snapshot()) === initial, 'closing a preceding tab does not select a different session')
        a.currentIndex = 0
        assert(a.currentProfile._backgroundColor === '#002b36', 'retained tab keeps its profile after reindexing')
        return true
    })()''')
    flush()
    w1 = evaluate('windowsModel.get(0).window')
    w2 = evaluate('windowsModel.get(1).window')
    assert isinstance(w1, QWindow) and isinstance(w2, QWindow)
    evaluate('windowsModel.get(0).window.settingsWindow.hide(); windowsModel.get(1).window.settingsWindow.hide()')
    w1.requestActivate()
    flush()
    assert w1.isActive(), 'first window must have keyboard focus'
    baseline = evaluate('appSettings.fontScaling')
    zoom_in = QKeySequence.keyBindings(QKeySequence.StandardKey.ZoomIn)[0]
    zoom_out = QKeySequence.keyBindings(QKeySequence.StandardKey.ZoomOut)[0]

    def scaling(window):
        return evaluate(f'windowsModel.get({window}).window.contentItem.children'
                        '.find(item => item.addTab !== undefined).currentProfile.fontScaling')

    QTest.keySequence(w1, zoom_in)
    assert abs(scaling(0) - (baseline + 0.05)) < 1e-9, 'keyboard zoom affects the focused tab'
    assert scaling(1) == baseline and evaluate('appSettings.fontScaling') == baseline
    evaluate('windowsModel.get(0).window.contentItem.children.find(item => item.addTab !== undefined).currentIndex = 1')
    assert scaling(0) == baseline, 'another tab in the same window keeps its size'
    evaluate('windowsModel.get(0).window.contentItem.children.find(item => item.addTab !== undefined).currentIndex = 0')
    assert abs(scaling(0) - (baseline + 0.05)) < 1e-9, 'returning to the tab restores its zoom'
    w2.requestActivate()
    flush()
    assert w2.isActive(), 'second window must have keyboard focus'
    QTest.keySequence(w2, zoom_out)
    assert abs(scaling(1) - (baseline - 0.05)) < 1e-9
    assert abs(scaling(0) - (baseline + 0.05)) < 1e-9, 'the previously focused window keeps its zoom'
    assert not errors, errors
    print('Verified profile, color, and keyboard zoom isolation across two Qt windows')
