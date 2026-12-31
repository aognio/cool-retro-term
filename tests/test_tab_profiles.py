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
        const profileIndex = name => appSettings.getProfileIndexByName(name)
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
        w1.applySavedProfile(profileIndex('GNOME Solarized Dark'))
        assert(a2._backgroundColor === '#002b36' && a2.burnIn === 0 && a2.rasterization === 4, 'new profile applied to active tab')
        assert(a2.fontName === 'JETBRAINS_MONO', 'font manager received the profile')
        assert(a2.snapshot().preserveTerminalColors && !b1.preserveTerminalColors,
               'the modern profile enables native colors on its own tab only')
        const shader = a.children[0].children.find(item => item.currentIndex === a.currentIndex).children
            .find(item => item.terminalProfile === a2)
        assert(shader && shader.backgroundColor.toString() === '#002b36', 'active renderer uses the tab profile')
        const terminal = shader.children.find(item => item.mainTerminal !== undefined).mainTerminal
        assert(terminal.defaultForegroundColor.toString() === '#93d7c8' &&
               terminal.defaultBackgroundColor.toString() === '#002b36', 'native default colors match the profile')
        assert(shader.chromaColor < 0 && shader.dynamicFragmentPath().endsWith('_chroma1.frag.qsb'),
               'modern profile uses the native color path, even at zero phosphor chroma')
        w1.applySavedProfile(profileIndex('Monochrome Green'))
        assert(!a2.preserveTerminalColors && terminal.defaultForegroundColor.toString() === '#ffffff' &&
               terminal.defaultBackgroundColor.toString() === '#000000', 'retro profiles restore phosphor tint')
        w1.applySavedProfile(profileIndex('GNOME Solarized Dark'))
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
        b.currentProfile.applyString('{"fontColor":"#112233","fontWidth":1.15,"brightness":0.75}')
        assert(b1.fontWidth === 1.15 && b1._fontColor === '#112233' && b1.brightness === 0.75 && b1.burnIn === a1.burnIn, 'partial profile preserves unrelated settings')
        a.currentProfile.applyString('{"fontColor":"#445566"}')
        assert(a1._fontColor === '#445566' && b1._fontColor === '#112233' && a2._fontColor === '#93d7c8', 'tab switching routes to the new target')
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
    assert evaluate('''(() => {
        const assert = (ok, msg) => { if (!ok) throw Error(msg) }
        const w1 = windowsModel.get(0).window
        const tabs = w => w.contentItem.children.find(item => item.addTab !== undefined)
        const file = w1.menuBar.menuAt(0)
        const newWindow = file.menuAt(0)
        const newTab = file.menuAt(1)
        const defaultState = JSON.stringify(appSettings.defaultProfile.snapshot())
        assert(newWindow.title === 'New Window' && newTab.title === 'New Tab', 'File has both launch submenus')
        assert(newTab.itemAt(0).text === 'Default' && newTab.itemAt(0).action.shortcut,
               'Default retains the new-tab shortcut')
        assert(appSettings.profileMenuLimit === 20 && appSettings.launchProfiles.length === 20,
               'the first-run list fills the default limit from the profile library')

        // Migrate an old profile and distinguish two custom profiles with the same name.
        appSettings.loadCustomProfilesString(JSON.stringify([
            { text: 'Duplicate', obj_string: JSON.stringify({ fontColor: '#123456' }) }
        ]))
        appSettings.appendCustomProfile('Duplicate', '{"fontColor":"#654321","profileFontScale":1.2}')
        const [first, second] = appSettings.savedProfiles.filter(profile => profile.name === 'Duplicate')
        assert(first.id !== second.id, 'duplicate profile names have independent IDs')
        appSettings.profileMenuLimit = 2
        appSettings.loadSavedProfile(appSettings.savedProfiles.length - 2, tabs(w1).currentProfile)
        appSettings.loadSavedProfile(appSettings.savedProfiles.length - 1, tabs(w1).currentProfile)
        assert(newTab.itemAt(2).profile.id === second.id && newTab.itemAt(3).profile.id === first.id,
               'the menus use the configured cap and most recent ordering')
        assert(newTab.itemAt(5).text === 'More Profiles…', 'the overflow picker is available')

        const before = tabs(w1).count
        newTab.itemAt(3).triggered()
        assert(tabs(w1).count === before + 1 && tabs(w1).currentProfile._fontColor === '#123456',
               'direct entry starts a tab with the chosen profile')
        assert(tabs(w1).currentProfile.fontZoomOffset === 0, 'named launch does not copy zoom')
        assert(newWindow.itemAt(2).profile.id === first.id, 'recent use is shared between menus')
        newWindow.itemAt(3).triggered()
        const namedWindow = windowsModel.get(2).window
        assert(tabs(namedWindow).count === 1 && tabs(namedWindow).currentProfile._fontColor === '#654321',
               'direct entry starts a window with exactly one tab and the chosen profile')
        assert(tabs(namedWindow).currentProfile.profileFontScale === 1.2, 'named launch preserves profile font scale')
        assert(JSON.stringify(appSettings.defaultProfile.snapshot()) === defaultState, 'named launches do not change the default')

        const settings = appSettings.composeSettingsString()
        const custom = appSettings.composeCustomProfilesString()
        appSettings.removeCustomProfile(appSettings.savedProfiles.length - 1)
        assert(!appSettings.launchProfiles.some(profile => profile.id === second.id), 'deleted profiles leave the menus')
        appSettings.removeCustomProfile(appSettings.savedProfiles.length - 1)
        appSettings.loadCustomProfilesString(custom)
        appSettings.loadSettingsString(settings)
        assert(appSettings.profileMenuLimit === 2 && appSettings.launchProfiles[0].id === second.id &&
               appSettings.launchProfiles[1].id === first.id, 'menu limit and recent IDs survive serialization')
        return true
    })()''')
    flush()
    w1.requestActivate()
    flush()
    tabs_path = 'windowsModel.get(0).window.contentItem.children.find(item => item.addTab !== undefined)'
    count = evaluate(tabs_path + '.count')
    new_tab_shortcut = evaluate('windowsModel.get(0).window.menuBar.menuAt(0).menuAt(1).itemAt(0).action.shortcut')
    QTest.keySequence(w1, QKeySequence(new_tab_shortcut))
    flush()
    assert evaluate(tabs_path + '.count') == count + 1, 'the shortcut opens a default tab'
    assert evaluate('JSON.stringify(' + tabs_path + '.currentProfile.snapshot()) === JSON.stringify(appSettings.defaultProfile.snapshot())')
    new_window_shortcut = evaluate('windowsModel.get(0).window.menuBar.menuAt(0).menuAt(0).itemAt(0).action.shortcut')
    QTest.keySequence(w1, QKeySequence(new_window_shortcut))
    flush()
    assert evaluate('windowsModel.count') == 4, 'the shortcut opens a default window'
    w1.requestActivate()
    flush()
    count = evaluate(tabs_path + '.count')
    evaluate('windowsModel.get(0).window.menuBar.menuAt(0).menuAt(1).itemAt(5).triggered()')
    flush()
    for key in 'grass':
        QTest.keySequence(w1, QKeySequence(key))
    QTest.keySequence(w1, QKeySequence('Return'))
    flush()
    assert evaluate(tabs_path + '.count') == count + 1, 'search and Enter open a profile from overflow'
    assert evaluate(tabs_path + '.currentProfile._backgroundColor') == '#13773d'
    assert not errors, errors
    print('Verified profile isolation, keyboard shortcuts, and recent-profile launch menus')
