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
from PySide6.QtCore import QObject, QPoint, Qt, QUrl, Slot, qInstallMessageHandler
from PySide6.QtGui import QKeySequence, QWindow
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication
from PySide6.QtQml import QQmlApplicationEngine, QQmlExpression, QQmlIncubationController, qmlContext

class FileIO(QObject):
    @Slot(str, result=bool)
    def isReadableDirectory(self, path):
        directory = Path(path)
        return directory.is_absolute() and directory.is_dir()


app = QApplication(['test_profiles', '--default-settings'])
file_io = FileIO()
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
    property string currentDir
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
    def launch_engine():
        engine = QQmlApplicationEngine()
        engine.addImportPath(str(tmp))
        engine.setOfflineStoragePath(str(tmp / 'storage'))
        controller = QQmlIncubationController()
        engine.setIncubationController(controller)
        for name, value in dict(appVersion='test', defaultCmd='', defaultCmdArgs=[], workdir='/tmp', fileIO=file_io).items():
            engine.rootContext().setContextProperty(name, value)
        engine.load(QUrl.fromLocalFile(str(Path(__file__).resolve().parents[1] / 'app/qml/main.qml')))
        assert engine.rootObjects(), 'QML could not launch'
        return engine, controller

    engine, controller = launch_engine()
    root = engine.rootObjects()[0]
    def flush(controller=controller):
        for _ in range(100):
            controller.incubateFor(30)
            QTest.qWait(10)
            if not controller.incubatingObjectCount():
                return
        assert controller.incubatingObjectCount() == 0
    flush()

    def evaluate(source, scope=root):
        expression = QQmlExpression(qmlContext(scope), scope, source)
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
        const renamed = {
            'Terminal.app Basic': 'Basico', 'Terminal.app Grass': 'Grassy', 'Terminal.app Homebrew': 'Homegrown',
            'Terminal.app Novel': 'Novelty', 'Terminal.app Ocean': 'Oceanic', 'Terminal.app Pro': 'Pro Mode',
            'GNOME Dark': 'Dark', 'GNOME Light': 'Light', 'GNOME Solarized Dark': 'Solarized Dark',
            'GNOME Solarized Light': 'Solarized Light', 'GNOME Tango Dark': 'Tango Dark', 'GNOME Ubuntu': 'Ubuntu'
        }
        for (const [legacy, name] of Object.entries(renamed)) {
            const entry = appSettings.savedProfiles[profileIndex(name)]
            assert(entry && entry.name === name && entry.id === 'builtin:' + legacy &&
                   profileIndex(legacy) === profileIndex(name), 'renamed preset keeps its ID and old command-line name: ' + name)
        }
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
        w1.applySavedProfile(profileIndex('Solarized Dark'))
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
        w1.applySavedProfile(profileIndex('Solarized Dark'))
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
    # The overflow launch above opened a built-in profile. Save via the real shortcut.
    w1.requestActivate()
    flush()
    assert w1.isActive()
    evaluate('appSettings.fontScaling = 1.15')
    QTest.keySequence(w1, zoom_in)
    builtin_size = scaling(0)
    save_size = QKeySequence('Meta+Shift+F' if evaluate('appSettings.isMacOS') else 'Ctrl+Shift+F')
    QTest.keySequence(w1, save_size)
    assert evaluate(tabs_path + '.currentProfile.fontZoomOffset') == 0
    assert abs(scaling(0) - builtin_size) < 1e-9
    assert evaluate('''(() => {
        const assert = (ok, msg) => { if (!ok) throw Error(msg) }
        const w = windowsModel.get(0).window
        const tabs = w => w.contentItem.children.find(item => item.addTab !== undefined)
        const a = tabs(w)
        const builtinId = a.currentProfile.savedProfileId
        const builtinSize = a.currentProfile.fontScaling
        const file = w.menuBar.menuAt(0)
        file.menuAt(1).itemAt(2).triggered()
        const earlierTab = a.currentProfile
        assert(earlierTab.savedProfileId === builtinId && earlierTab.fontZoomOffset === 0 &&
               Math.abs(earlierTab.fontScaling - builtinSize) < 1e-9, 'built-in menu entry uses saved size')
        const builtinSaved = JSON.parse(appSettings.storage.getSetting('_BUILTIN_PROFILE_FONT_SCALES'))
        assert(builtinSaved[builtinId] === a.currentProfile.profileFontScale, 'built-in override was persisted')
        const grassIndex = appSettings.getProfileIndexByName('Grassy')
        assert(JSON.parse(appSettings.profilesList.get(grassIndex).obj_string).profileFontScale === undefined,
               'built-in preset was not changed')
        appSettings.loadSavedProfile(grassIndex, appSettings.defaultProfile)
        a.addTab()
        assert(Math.abs(a.currentProfile.fontScaling - builtinSize) < 1e-9, 'default launch uses linked saved size')
        a.zoomCurrentTab(0.15)
        assert(appSettings.saveProfileFontSize(a.currentProfile), 'save from linked default')
        const updatedSize = a.currentProfile.fontScaling
        a.addTab()
        assert(Math.abs(a.currentProfile.fontScaling - updatedSize) < 1e-9,
               'new default tabs pick up the latest named size')
        assert(Math.abs(updatedSize - builtinSize - 0.15) < 1e-9 &&
               Math.abs(earlierTab.fontScaling - builtinSize) < 1e-9 &&
               tabs(windowsModel.get(1).window).currentProfile.fontZoomOffset < 0,
               'existing sessions keep their zoom')

        const [first, second] = appSettings.savedProfiles.filter(profile => profile.name === 'Duplicate')
        w.applySavedProfile(appSettings.savedProfiles.findIndex(entry => entry.id === first.id))
        a.currentProfile._fontColor = '#abcdef'
        a.zoomCurrentTab(-0.2)
        const customSize = a.currentProfile.fontScaling
        assert(appSettings.saveProfileFontSize(a.currentProfile), 'save custom profile size')
        assert(file.menuAt(0).itemAt(2).profile.id === first.id, 'window menu selects the right duplicate')
        file.menuAt(0).itemAt(2).triggered()
        const fresh = tabs(windowsModel.get(windowsModel.count - 1).window).currentProfile
        assert(fresh.savedProfileId === first.id && fresh.fontZoomOffset === 0 &&
               Math.abs(fresh.fontScaling - customSize) < 1e-9, 'custom menu entry uses saved size in a new window')
        assert(fresh._fontColor === '#123456', 'saving size does not overwrite other profile settings')
        const onDisk = JSON.parse(appSettings.storage.getSetting('_CUSTOM_PROFILES'))
        const persisted = id => JSON.parse(onDisk.find(entry => 'custom:' + entry.customId === id).obj_string)
        assert(persisted(first.id).profileFontScale === fresh.profileFontScale && persisted(second.id).profileFontScale === 1.2,
               'the exact custom profile is persisted without changing its namesake')

        appSettings.defaultProfile.savedProfileId = ''
        appSettings.defaultProfile.profileFontScale = 1.0
        a.addTab()
        a.zoomCurrentTab(0.25)
        const defaultSize = a.currentProfile.fontScaling
        assert(appSettings.saveProfileFontSize(a.currentProfile), 'save unlinked default size')
        createWindow()
        const defaultWindow = tabs(windowsModel.get(windowsModel.count - 1).window).currentProfile
        assert(Math.abs(defaultWindow.fontScaling - defaultSize) < 1e-9 && defaultWindow.fontZoomOffset === 0,
               'new default windows use the saved size')
        assert(JSON.parse(appSettings.storage.getSetting('_CURRENT_PROFILE')).profileFontScale === defaultWindow.profileFontScale,
               'unlinked default size was persisted')
        return true
    })()''')
    flush()
    reloaded_engine, reloaded_controller = launch_engine()
    reloaded = reloaded_engine.rootObjects()[0]
    # The test process uses --default-settings, so read the ordinary startup settings explicitly.
    evaluate('appSettings.loadSettings(); createWindow()', reloaded)
    assert evaluate('''(() => {
        const w = windowsModel.get(1).window
        const tabs = w.contentItem.children.find(item => item.addTab !== undefined)
        const matches = (actual, expected) => Math.abs(actual - expected) < 1e-9
        if (!matches(tabs.currentProfile.fontScaling, 1.4)) return false
        tabs.addTab(appSettings.savedProfiles.find(entry => entry.name === 'Grassy'))
        if (!matches(tabs.currentProfile.fontScaling, 1.35)) return false
        tabs.addTab(appSettings.savedProfiles.find(entry => entry.name === 'Duplicate'))
        return matches(tabs.currentProfile.fontScaling, 0.95)
    })()''', reloaded), 'fresh QML engine restores default, built-in, and custom font sizes'
    flush(reloaded_controller)
    assert evaluate('''(() => {
        const assert = (ok, msg) => { if (!ok) throw Error(msg) }
        const settings = JSON.parse(appSettings.composeSettingsString())
        const preset = appSettings.savedProfiles.find(entry => entry.name === 'Ubuntu')
        const legacyDefault = JSON.parse(preset.settings)
        legacyDefault.profileFontScale = 0.8
        settings.defaultProfileId = '' // Previous builds persisted the size but lost the source ID.
        settings.profileMenuLimit = appSettings.maximumProfileMenuLimit
        appSettings.storage.setSetting('_CURRENT_SETTINGS', JSON.stringify(settings))
        appSettings.storage.setSetting('_CURRENT_PROFILE', JSON.stringify(legacyDefault))
        appSettings.loadSettings()
        const tabs = w => w.contentItem.children.find(item => item.addTab !== undefined)
        createWindow()
        const w = windowsModel.get(windowsModel.count - 1).window
        const current = tabs(w)
        assert(current.currentProfile.savedProfileId === preset.id && current.currentProfile.profileFontScale === 0.8,
               'legacy Default recovers the named source and retains the saved size')
        assert(JSON.parse(appSettings.savedProfiles.find(entry => entry.id === preset.id).settings).profileFontScale === 0.8,
               'legacy size is recovered for named launches without requiring another save')
        current.zoomCurrentTab(0.15)
        const expected = current.currentProfile.fontScaling
        assert(appSettings.saveProfileFontSize(current.currentProfile), 'saving from the recovered Default updates the preset')
        const menu = w.menuBar.menuAt(0).menuAt(0)
        const item = Array.from({length: menu.count}, (_, i) => menu.itemAt(i))
            .find(item => item.profile?.id === preset.id)
        item.triggered()
        const fresh = tabs(windowsModel.get(windowsModel.count - 1).window).currentProfile
        assert(fresh.savedProfileId === preset.id && Math.abs(fresh.fontScaling - expected) < 1e-9,
               'launching the same profile by name uses the size saved from the legacy Default window')

        legacyDefault.backgroundColor = '#4a4a4a'
        appSettings.appendCustomProfile('One match', JSON.stringify(legacyDefault))
        appSettings.appendCustomProfile('Another match', JSON.stringify(legacyDefault))
        appSettings.storage.setSetting('_CURRENT_PROFILE', JSON.stringify(legacyDefault))
        appSettings.loadSettings()
        assert(appSettings.defaultProfile.savedProfileId === '', 'ambiguous legacy defaults remain independent')
        return true
    })()''', reloaded)
    flush(reloaded_controller)
    evaluate('windowsModel.get(windowsModel.count - 1).window.showSettings()', reloaded)
    flush(reloaded_controller)
    assert evaluate('''(() => {
        const assert = (ok, msg) => { if (!ok) throw Error(msg) }
        const tabs = w => w.contentItem.children.find(item => item.addTab !== undefined)
        const session = w => tabs(w).currentTerminal.children
            .find(item => item.mainTerminal !== undefined).mainTerminal.session
        const newest = () => windowsModel.get(windowsModel.count - 1).window
        const byName = name => appSettings.savedProfiles.find(profile => profile.name === name)
        const w = newest()
        w.showSettings()
        const descendants = item => {
            let items = [item]
            for (let i = 0; i < (item.children?.length ?? 0); ++i)
                items = items.concat(descendants(item.children[i]))
            return items
        }
        const settingsItems = descendants(w.settingsWindow.contentItem)
        const profileGroup = settingsItems.find(item => item.title?.startsWith('Current Tab Profiles'))
        const titles = ['Screen', 'Font', 'Colors', 'Effects']
        const labels = ['Blinking Cursor', 'Policy']
        const checkScope = note => {
            for (const title of titles)
                assert(settingsItems.some(item => item.title === title + note), title + ' shows ' + note)
            for (const label of labels)
                assert(settingsItems.some(item => item.text === label + note), label + ' shows ' + note)
        }
        checkScope(' (Applies to “Ubuntu”, the selected profile)')
        const longIndex = appSettings.profilesList.count
        appSettings.appendCustomProfile('A very long profile name '.repeat(20), '{}')
        w.applySavedProfile(longIndex)
        checkScope(' (Applies to the selected profile)')
        w.applySavedProfile(appSettings.getProfileIndexByName('Dark'))
        checkScope(' (Applies to “Dark”, the selected profile)')
        appSettings.removeCustomProfile(longIndex)
        assert(settingsItems.some(item => item.title === 'Font Scaling (Applies to all profiles)'),
               'global font scaling is labeled separately')
        assert(settingsItems.some(item => item.text === 'Profiles') && profileGroup, 'profile management has its own tab')
        const count = appSettings.profilesList.count
        const title = total => 'Current Tab Profiles — ' + total + ' and counting…'
        assert(profileGroup.title === title(count), 'the heading shows the current total')
        appSettings.appendCustomProfile('Tally test profile', '{}')
        assert(profileGroup.title === title(count + 1), 'the tally increases when a profile is added')
        appSettings.removeCustomProfile(count)
        assert(profileGroup.title === title(count), 'the tally decreases when a profile is removed')
        const field = (group, option) => descendants(settingsItems.find(item => item.title === group))
            .find(item => typeof item.textAt === 'function' && item.textAt(1) === option)
        const windowProfile = field('New windows open with', 'Last used profile')
        const windowFolder = field('New windows open with', 'Last working directory')
        const tabProfile = field('New tabs open with', 'Last used profile')
        const tabFolder = field('New tabs open with', 'Last working directory')
        assert([windowProfile, windowFolder, tabProfile, tabFolder].every(item => item.currentIndex === 0),
               'legacy settings preserve the four defaults')
        windowProfile.activated(1)
        tabFolder.activated(1)
        assert(appSettings.newWindowUsesLastProfile && appSettings.newTabUsesLastDirectory &&
               !appSettings.newTabUsesLastProfile && !appSettings.newWindowUsesLastDirectory,
               'window and tab preferences can be changed independently')
        w.settingsWindow.hide()

        const named = byName('Dark')
        w.applySavedProfile(appSettings.savedProfiles.findIndex(profile => profile.id === named.id))
        const defaultAppearance = JSON.stringify(appSettings.defaultProfileSnapshot())
        session(w).currentDir = '/'
        tabs(w).addTab()
        assert(JSON.stringify(tabs(w).currentProfile.snapshot()) === defaultAppearance &&
               session(w).initialWorkingDirectory === '/', 'a tab can use the default profile and live folder')
        createWindowFrom(w)
        const next = newest()
        assert(tabs(next).currentProfile.savedProfileId === named.id && session(next).initialWorkingDirectory === '/tmp',
               'a window can use the last named profile and default directory')
        assert(w.menuBar.menuAt(0).menuAt(0).itemAt(0).text === 'Last Used Profile' &&
               w.menuBar.menuAt(0).menuAt(1).itemAt(0).text === 'Default', 'launch menus show the current shortcut behavior')

        windowFolder.activated(1)
        tabProfile.activated(1)
        const explicit = byName('Monochrome Green')
        session(w).currentDir = '/tmp'
        createWindowFrom(w, explicit)
        assert(tabs(newest()).currentProfile.savedProfileId === explicit.id &&
               session(newest()).initialWorkingDirectory === '/tmp', 'an explicit profile overrides the window preference')
        session(w).currentDir = '/'
        tabs(w).addTab()
        assert(tabs(w).currentProfile.savedProfileId === explicit.id &&
               session(w).initialWorkingDirectory === '/', 'the last profile is shared and the folder is read at launch')
        w.createTabWithProfile(named)
        assert(tabs(w).currentProfile.savedProfileId === named.id && session(w).initialWorkingDirectory === '/',
               'an explicit tab profile also overrides the preference')
        session(w).currentDir = '/does-not-exist-crt-test'
        createWindowFrom(w)
        assert(session(newest()).initialWorkingDirectory === '/', 'unavailable live folder falls back to the remembered folder')
        appSettings.lastWorkingDirectory = '/does-not-exist-crt-test'
        createWindowFrom(w)
        assert(session(newest()).initialWorkingDirectory === '/tmp', 'an unavailable remembered folder falls back to default')

        appSettings.lastWorkingDirectory = '/'
        appSettings.storeSettings()
        return true
    })()''', reloaded)
    flush(reloaded_controller)
    settings_path = ('Array.from({length: windowsModel.count}, (_, i) => windowsModel.get(i).window)'
                     '.find(window => window.settingsWindow).settingsWindow')
    evaluate(settings_path + '.show()', reloaded)
    screen_caption = '''(item => {
        const pending = [item]
        while (pending.length) {
            const next = pending.pop()
            if (next.title?.startsWith('Screen (')) return next.title
            for (let i = 0; i < (next.children?.length ?? 0); ++i) pending.push(next.children[i])
        }
    })(''' + settings_path + '.contentItem)'
    evaluate(settings_path + '.width = 280', reloaded)
    flush(reloaded_controller)
    assert evaluate(screen_caption, reloaded) == 'Screen (Applies to the selected profile)'
    evaluate(settings_path + '.width = 640', reloaded)
    flush(reloaded_controller)
    assert evaluate(screen_caption, reloaded) == 'Screen (Applies to “Dark”, the selected profile)'
    evaluate(settings_path + '.hide()', reloaded)
    preferences_engine, preferences_controller = launch_engine()
    preferences_root = preferences_engine.rootObjects()[0]
    assert evaluate('''(() => {
        appSettings.loadSettings()
        createStartupWindow(false)
        const w = windowsModel.get(1).window
        const tabs = w.contentItem.children.find(item => item.addTab !== undefined)
        return appSettings.newWindowUsesLastProfile && appSettings.newWindowUsesLastDirectory &&
               appSettings.newTabUsesLastProfile && appSettings.newTabUsesLastDirectory &&
               tabs.currentProfile.savedProfileId === 'builtin:GNOME Dark' &&
               tabs.currentTerminal.children.find(item => item.mainTerminal !== undefined)
                    .mainTerminal.session.initialWorkingDirectory === '/'
    })()''', preferences_root), 'startup applies the persisted window preferences and last working directory'
    flush(preferences_controller)

    preview_window = evaluate('''Qt.createQmlObject(`
        import QtQuick
        import QtQuick.Window
        import "." as CRT
        Window {
            width: 320; height: 200; visible: true
            property var sampleProfile: CRT.TerminalProfile {}
            property alias miniature: preview
            CRT.ProfilePreview { id: preview; anchors.fill: parent; terminalProfile: sampleProfile }
        }
    `, appRoot, 'TestProfilePreview.qml')''')
    flush()
    assert evaluate('''(() => {
        sampleProfile.apply({ preserveTerminalColors: true, backgroundColor: '#102030', fontColor: '#ddeeff',
                              ambientLight: 0, frameSize: 0, screenCurvature: 0, rasterization: 4,
                              bloom: 0, burnIn: 0, flickering: 0, horizontalSync: 0, glowingLine: 0,
                              jitter: 0, staticNoise: 0, frameShininess: 0 })
        const sample = miniature.source.sourceItem
        return sample.color.toString() === '#102030' && sample.children[0].color.toString() === '#ddeeff' &&
               sample.children[0].text.includes('#ff2b2b') &&
               miniature.dynamicFragmentPath().endsWith('raster4_burn0_frame0_chroma1.frag.qsb') &&
               !miniature.bloomActive && !miniature.burnInEffect.active
    })()''', preview_window), 'modern preview uses the fixed sample colors and the native RGB shader'
    assert evaluate('''(() => {
        sampleProfile.apply({ preserveTerminalColors: false, chromaColor: 0, ambientLight: 0.3,
                              rasterization: 1, bloom: 0.4, burnIn: 0.4, staticNoise: 0.25 })
        return miniature.source.sourceItem.color.toString() === '#000000' &&
               miniature.dynamicFragmentPath().endsWith('raster1_burn1_frame1_chroma0.frag.qsb') &&
               miniature.bloomActive && miniature.burnInEffect.active
    })()''', preview_window), 'retro preview uses the phosphor shader and enables the CRT passes'
    QTest.qWait(750)
    assert evaluate('miniature.effectsTime > 0 && !miniature.cursorLit', preview_window), 'live effects and cursor advance'
    evaluate('miniature.active = false', preview_window)
    stopped = evaluate('miniature.effectsTime', preview_window)
    QTest.qWait(150)
    assert evaluate('miniature.effectsTime', preview_window) == stopped
    assert evaluate('!miniature.renderingActive && !miniature.source.live && !miniature.burnInEffect.active', preview_window)
    preview_window.hide()
    evaluate('miniature.active = true', preview_window)
    flush()
    assert evaluate('!miniature.renderingActive && !miniature.source.live', preview_window), 'a hidden window pauses its preview'

    settings_window = evaluate('''(() => {
        const window = windowsModel.get(1).window
        window.showSettings()
        return window.settingsWindow
    })()''', preferences_root)
    assert isinstance(settings_window, QWindow)
    flush(preferences_controller)
    assert settings_window.isActive()
    evaluate('''(() => {
        const items = Array.from(contentItem.children)
        while (items.length) {
            const item = items.pop()
            if (item.addItem && item.itemAt(1)?.text === 'Profiles') {
                item.currentIndex = 1
                return
            }
            items.push(...Array.from(item.children))
        }
        throw Error('Profiles tab not found')
    })()''', settings_window)
    flush(preferences_controller)
    hover_preview = evaluate('''(() => {
        const items = Array.from(contentItem.children)
        while (items.length) {
            const item = items.pop()
            if (item.profileAt !== undefined) return item
            items.push(...Array.from(item.children))
        }
        throw Error('Profile hover preview not found')
    })()''', settings_window)
    row = evaluate('list.itemAtIndex(0).mapToItem(null, 20, list.itemAtIndex(0).height / 2)',
                   hover_preview).toPoint()
    recent = evaluate('JSON.stringify(appSettings.recentProfileIds)', preferences_root)
    QTest.mouseMove(settings_window, row)
    QTest.qWait(2600)
    assert not evaluate('showing', hover_preview), 'the preview waits three seconds'
    QTest.qWait(550)
    assert evaluate('showing && previewLoaded', hover_preview), 'a stationary pointer opens the preview'
    assert evaluate('JSON.stringify(appSettings.recentProfileIds)', preferences_root) == recent, 'hovering does not use the profile'
    QTest.mouseMove(settings_window, row + QPoint(7, 0))
    assert evaluate('!showing && previewLoaded', hover_preview), 'movement within the same row starts the fade immediately'
    QTest.qWait(160)
    assert not evaluate('previewLoaded', hover_preview), 'the fade releases the live renderer'
    QTest.qWait(3000)
    assert evaluate('showing', hover_preview), 'the delay restarts when the pointer settles'
    QTest.mouseMove(settings_window, QPoint(4, 4))
    assert not evaluate('showing', hover_preview), 'leaving the row dismisses the preview'
    second_row = evaluate('list.itemAtIndex(1).mapToItem(null, 20, list.itemAtIndex(1).height / 2)',
                          hover_preview).toPoint()
    QTest.mouseClick(settings_window, Qt.MouseButton.LeftButton, pos=second_row)
    assert evaluate('list.currentIndex', hover_preview) == 1, 'the hover handler does not intercept profile selection'
    settings_window.hide()
    flush(preferences_controller)
    assert not errors, errors
    print('Verified profile persistence, launch options, and live hover previews')
