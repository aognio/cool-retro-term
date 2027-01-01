#include <QApplication>
#include <QClipboard>
#include <QDir>
#include <QElapsedTimer>
#include <QQuickWindow>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include <algorithm>
#include <ctime>
#include <memory>
#include <vector>

#include "ScreenWindow.h"
#include "TerminalDisplay.h"
#include "Vt102Emulation.h"
#include "ksession.h"

using namespace Konsole;

class TerminalProtocolTest : public QObject
{
    Q_OBJECT

private slots:
    void themeDefaultsLeaveExplicitColorsAlone()
    {
        TerminalDisplay terminal;
        terminal.setColorScheme(QStringLiteral("cool-retro-term"));
        const auto *table = terminal.colorTable();
        const auto systemRed = CharacterColor(COLOR_SPACE_SYSTEM, 1);
        const auto indexedBlue = CharacterColor(COLOR_SPACE_256, 33);
        const auto truecolor = CharacterColor(COLOR_SPACE_RGB, 0x123456);
        const QColor red = systemRed.color(table);
        const QColor blue = indexedBlue.color(table);
        const QColor foreground(QStringLiteral("#839496"));
        const QColor background(QStringLiteral("#002b36"));

        terminal.setDefaultForegroundColor(foreground);
        terminal.setDefaultBackgroundColor(background);
        QCOMPARE(table[DEFAULT_FORE_COLOR].color, foreground);
        QCOMPARE(table[DEFAULT_BACK_COLOR].color, background);
        QCOMPARE(table[DEFAULT_FORE_COLOR + BASE_COLORS].color, foreground);
        QCOMPARE(table[DEFAULT_BACK_COLOR + BASE_COLORS].color, background);
        QCOMPARE(systemRed.color(table), red);
        QCOMPARE(indexedBlue.color(table), blue);
        QCOMPARE(truecolor.color(table), QColor(QStringLiteral("#123456")));

        terminal.setColorScheme(QStringLiteral("BlackOnWhite"));
        QCOMPARE(table[DEFAULT_FORE_COLOR].color, foreground);
        QCOMPARE(table[DEFAULT_BACK_COLOR].color, background);
        QCOMPARE(terminal.fillColor(), background);
    }

    void mouseReports_data()
    {
        QTest::addColumn<int>("mode");
        QTest::newRow("press-release") << 1000;
        QTest::newRow("button-motion") << 1002;
        QTest::newRow("all-motion") << 1003;
    }

    void mouseReports()
    {
        QFETCH(int, mode);
        Vt102Emulation emulation;
        TerminalDisplay terminal;
        terminal.setWidth(640);
        terminal.setHeight(480);
        terminal.setScreenWindow(emulation.createWindow());
        terminal.setUsesMouse(emulation.programUsesMouse());
        connect(&emulation, &Emulation::programUsesMouseChanged, &terminal, &TerminalDisplay::setUsesMouse);
        connect(&terminal, &TerminalDisplay::mouseSignal, &emulation, &Vt102Emulation::sendMouseEvent);
        QByteArray reports;
        connect(&emulation, &Emulation::sendData, this, [&](const char *data, int size) {
            reports.append(data, size);
        });
        const auto feed = [&](const QByteArray &bytes) { emulation.receiveData(bytes.constData(), bytes.size()); };
        const QByteArray prefix = "\033[?" + QByteArray::number(mode);
        const auto press = [&](int modifiers = 0) {
            terminal.simulateMousePress(10, 12, Qt::LeftButton, Qt::LeftButton, modifiers);
        };
        const auto release = [&](int modifiers = 0) {
            terminal.simulateMouseRelease(10, 12, Qt::LeftButton, Qt::NoButton, modifiers);
        };
        const auto move = [&](int buttons = Qt::LeftButton) {
            terminal.simulateMouseMove(25, 12, Qt::NoButton, buttons, 0);
        };

        feed(prefix + "h\033[?1006h");
        QVERIFY(terminal.shouldForwardMouse(0));
        move(Qt::NoButton);
        QCOMPARE(reports.contains("\033[<35;"), mode == 1003);
        reports.clear();
        press();
        QVERIFY(reports.startsWith("\033[<0;"));
        move();
        QCOMPARE(reports.contains("\033[<32;"), mode != 1000);
        terminal.setForceLocalSelection(true);
        release(Qt::ShiftModifier);
        QVERIFY(reports.endsWith('m')); // Finish the already-forwarded gesture.

        reports.clear();
        feed(prefix + "h");
        QVERIFY(!terminal.shouldForwardMouse(0));
        press();
        terminal.setForceLocalSelection(false);
        move();
        release();
        QVERIFY(reports.isEmpty()); // A locally owned gesture cannot turn remote.
        QVERIFY(terminal.shouldForwardMouse(0));

        press(Qt::ShiftModifier);
        move();
        release();
        QVERIFY(reports.isEmpty());
        press();
        terminal.cancelMouseGesture();
        const auto canceled = reports;
        QVERIFY(canceled.endsWith('m'));
        release();
        QCOMPARE(reports, canceled); // Ignore an unmatched physical release.

        reports.clear();
        terminal.setForceLocalSelection(true);
        terminal.simulateWheel(20, 20, Qt::NoButton, 0, QPointF(0, 120));
        QVERIFY(reports.startsWith("\033[<64;"));
        reports.clear();
        terminal.setProperty("localScrollbackOnly", true);
        terminal.simulateWheel(20, 20, Qt::NoButton, 0, QPointF(0, 120));
        QVERIFY(reports.isEmpty());
        terminal.setForceLocalSelection(false);
        feed(prefix + "l");
        QVERIFY(!terminal.shouldForwardMouse(0));
    }

    void osc52Payloads()
    {
        Vt102Emulation emulation;
        QSignalSpy writes(&emulation, &Vt102Emulation::osc52WriteRequested);
        QSignalSpy titles(&emulation, &Emulation::titleChanged);
        int replies = 0;
        connect(&emulation, &Emulation::sendData, this, [&](const char *, int) { ++replies; });
        const auto feed = [&](const QByteArray &bytes) { emulation.receiveData(bytes.constData(), bytes.size()); };
        const auto write = [&](const QByteArray &data) { feed("\033]52;c;" + data.toBase64() + '\a'); };

        write("https://example.org");
        QCOMPARE(writes.count(), 1);
        QCOMPARE(writes.takeFirst().at(1).toString(), QStringLiteral("https://example.org"));
        const QByteArray multiline = QStringLiteral("line one\n雪 🌈\n").toUtf8().repeated(500);
        const QByteArray framed = "\033]52;c;" + multiline.toBase64() + "\033\\";
        for (qsizetype i = 0; i < framed.size(); ++i)
            feed(framed.mid(i, 1));
        QCOMPARE(writes.count(), 1);
        QCOMPARE(writes.takeFirst().at(1).toString(), QString::fromUtf8(multiline));
        feed("\xc2\x9d" "52;p;YQ==" "\xc2\x9c");
        QCOMPARE(writes.count(), 1);
        const auto primary = writes.takeFirst();
        QCOMPARE(primary.at(0).toBool(), true);
        QCOMPARE(primary.at(1).toString(), QStringLiteral("a"));

        write({});
        QCOMPARE(writes.count(), 1);
        QVERIFY(writes.takeFirst().at(1).toString().isEmpty());
        feed("\033]52;c;?\a\033]52;c;YQ=\a\033]52;c;YR==\a\033]52;c;d 2F0\a\033]52;s;YQ==\a");
        write(QByteArray(1, char(0xff)));
        write(QByteArray(1, char(0xe2)));
        QVERIFY(writes.isEmpty());
        QCOMPARE(replies, 0);
        emulation.setOsc52MaxBytes(3);
        write("over the limit");
        QVERIFY(writes.isEmpty());
        emulation.setOsc52Enabled(false);
        write("abc");
        QVERIFY(writes.isEmpty());
        emulation.setOsc52Enabled(true);
        write("abc");
        QCOMPARE(writes.count(), 1);
        QCOMPARE(writes.takeFirst().at(1).toString(), QStringLiteral("abc"));
        feed("\033]0;title after OSC 52\033\\");
        QTRY_COMPARE(titles.count(), 1);
        QCOMPARE(titles.takeFirst().at(1).toString(), QStringLiteral("title after OSC 52"));
    }

    void osc52SessionPermissions()
    {
        auto *clipboard = QApplication::clipboard();
        clipboard->setText(QStringLiteral("baseline"));
        KSession blocked, asking, allowed;
        const auto configure = [](KSession &session) {
            session.setShellProgram(QStringLiteral("/usr/bin/printf"));
            session.setArgs({QStringLiteral("\\033]52;c;cGVybWl0dGVk\\007")});
        };
        configure(blocked);
        configure(asking);
        configure(allowed);
        blocked.setClipboardPolicy(KSession::Deny);
        allowed.setClipboardPolicy(KSession::AllowWrites);
        QSignalSpy blockedFinished(&blocked, &KSession::finished);
        blocked.startShellProgram();
        QTRY_COMPARE(blockedFinished.count(), 1);
        QCOMPARE(clipboard->text(), QStringLiteral("baseline"));

        QSignalSpy prompt(&asking, &KSession::clipboardConsentRequested);
        asking.startShellProgram();
        QTRY_COMPARE(prompt.count(), 1);
        QCOMPARE(clipboard->text(), QStringLiteral("baseline"));
        asking.resolveClipboardWrite(false, false);
        QCOMPARE(clipboard->text(), QStringLiteral("baseline"));

        KSession askOnce;
        configure(askOnce);
        askOnce.startShellProgram();
        QTRY_VERIFY(askOnce.clipboardWritePending());
        askOnce.resolveClipboardWrite(true, false);
        QCOMPARE(clipboard->text(), QStringLiteral("permitted"));
        clipboard->setText(QStringLiteral("baseline"));

        allowed.startShellProgram();
        QTRY_COMPARE(clipboard->text(), QStringLiteral("permitted"));
    }

    void reportsLiveWorkingDirectory()
    {
#if defined(Q_OS_MACOS) || defined(Q_OS_LINUX)
        QTemporaryDir target(QDir::temp().filePath(QStringLiteral("crt cwd-XXXXXX")));
        QVERIFY(target.isValid());
        KSession session;
        session.setInitialWorkingDirectory(QDir::rootPath());
        session.setShellProgram(QStringLiteral("/bin/sh"));
        session.setArgs({QStringLiteral("-c"), QStringLiteral("cd \"$1\" && exec sleep 10"),
                         QStringLiteral("sh"), target.path()});
        session.startShellProgram();
        QTRY_COMPARE(session.currentDir(), QDir(target.path()).canonicalPath());
#else
        QSKIP("Requires the Linux or macOS process-info backend");
#endif
    }

    void backgroundVisuals_data()
    {
        QTest::addColumn<int>("count");
        QTest::addColumn<bool>("gate");
        for (int count : {8, 12, 16}) {
            QTest::addRow("%d-all-visuals", count) << count << false;
            QTest::addRow("%d-active-visuals", count) << count << true;
        }
    }

    void backgroundVisuals()
    {
        QFETCH(int, count);
        QFETCH(bool, gate);
        struct Tab {
            Vt102Emulation emulation;
            TerminalDisplay display;
            ScreenWindow *screen = emulation.createWindow();
        };
        QQuickWindow window;
        std::vector<std::unique_ptr<Tab>> tabs;
        window.resize(640, 480);
        for (int i = 0; i < count; ++i) {
            auto tab = std::make_unique<Tab>();
            tab->display.setParentItem(window.contentItem());
            tab->display.setVTFont(QFont(QStringLiteral("Menlo")));
            tab->display.setWidth(640);
            tab->display.setHeight(480);
            tab->display.setScreenWindow(tab->screen);
            tab->emulation.setImageSize(24, 80);
            tab->screen->setWindowLines(24);
            tab->display.setVisible(i == 0);
            tab->display.setVisualUpdatesEnabled(!gate || i == 0);
            tabs.push_back(std::move(tab));
        }
        window.show();
        QElapsedTimer total, lap;
        std::vector<qint64> ticks;
        qint64 maxSwitchUs = 0;
        int step = 0;
        int active = 0;
        const int duration = qEnvironmentVariableIntValue("CRT_STRESS_MS");
        const auto cpuStart = std::clock();
        total.start();
        while (total.elapsed() < (duration > 0 ? duration : 1000)) {
            lap.start();
            for (int i = 0; i < count; ++i) {
                if (i % 4 == 3 || (i % 4 == 2 && step % 6 != 0))
                    continue; // idle and burst sessions alongside sustained output
                QByteArray data = i % 4 == 1 ? "\033[H" : "";
                data += (QByteArray("\033[32mWorking on line ") + QByteArray::number(step) + "\033[0m\r\n").repeated(18);
                tabs[i]->emulation.receiveData(data.constData(), data.size());
            }
            if (step++ % 8 == 0) {
                tabs[active]->display.setVisible(false);
                if (gate)
                    tabs[active]->display.setVisualUpdatesEnabled(false);
                active = (active + 1) % count;
                QElapsedTimer switching;
                switching.start();
                tabs[active]->display.setVisualUpdatesEnabled(true);
                tabs[active]->display.setVisible(true);
                maxSwitchUs = std::max(maxSwitchUs, switching.nsecsElapsed() / 1000);
            }
            QTest::qWait(20);
            ticks.push_back(lap.nsecsElapsed() / 1000);
        }
        const int cpuMs = 1000.0 * (std::clock() - cpuStart) / CLOCKS_PER_SEC;
        std::sort(ticks.begin(), ticks.end());
        qInfo() << "tabs" << count << "gated" << gate << "wall-ms" << total.elapsed()
                << "cpu-ms" << cpuMs << "p95-tick-us" << ticks[ticks.size() * 95 / 100]
                << "max-switch-us" << maxSwitchUs;

        for (auto &tab : tabs) {
            const QByteArray marker("\033[H\033[2Jfinal output");
            tab->emulation.receiveData(marker.constData(), marker.size());
        }
        QTest::qWait(50);
        for (auto &tab : tabs) {
            tab->display.setVisualUpdatesEnabled(true);
            tab->screen->scrollToEnd();
            const int row = tab->screen->cursorPosition().y();
            tab->screen->setSelectionStart(0, row, false);
            tab->screen->setSelectionEnd(11, row);
            QCOMPARE(tab->screen->selectedText(false), QStringLiteral("final output"));
        }
    }

    void selectTextWhileRemoteReportsMouse()
    {
        Vt102Emulation emulation;
        TerminalDisplay terminal;
        terminal.setWidth(640);
        terminal.setHeight(480);
        terminal.setVTFont(QFont(QStringLiteral("Menlo")));
        auto *screen = emulation.createWindow();
        terminal.setScreenWindow(screen);
        emulation.setImageSize(24, 80);
        screen->setWindowLines(24);
        terminal.setForceLocalSelection(true);
        connect(&emulation, &Emulation::programUsesMouseChanged, &terminal, &TerminalDisplay::setUsesMouse);
        QSignalSpy mouseReports(&terminal, &TerminalDisplay::mouseSignal);
        const QByteArray contents("\033[?1003h\033[?1006hhello world");
        emulation.receiveData(contents.constData(), contents.size());
        QTest::qWait(30);
        const QSize cell = terminal.property("fontMetrics").toSize();
        const int x = 2 * cell.width();
        const int y = cell.height() / 2;
        terminal.simulateMouseDoubleClick(x, y, Qt::LeftButton, Qt::LeftButton, Qt::NoModifier);
        terminal.simulateMouseRelease(x, y, Qt::LeftButton, Qt::NoButton, Qt::NoModifier);
        QCOMPARE(screen->selectedText(false), QStringLiteral("hello"));
        terminal.simulateMousePress(x, y, Qt::LeftButton, Qt::LeftButton, Qt::NoModifier);
        terminal.simulateMouseRelease(x, y, Qt::LeftButton, Qt::NoButton, Qt::NoModifier);
        QCOMPARE(screen->selectedText(false).trimmed(), QStringLiteral("hello world"));
        terminal.cancelMouseGesture();
        screen->clearSelection();
        terminal.simulateMousePress(2, y, Qt::LeftButton, Qt::LeftButton, Qt::NoModifier);
        terminal.simulateMouseMove(5 * cell.width(), y, Qt::NoButton, Qt::LeftButton, Qt::NoModifier);
        terminal.simulateMouseRelease(5 * cell.width(), y, Qt::LeftButton, Qt::NoButton, Qt::NoModifier);
        terminal.copyClipboard();
        QCOMPARE(QApplication::clipboard()->text().trimmed(), QStringLiteral("hello"));
        QVERIFY(mouseReports.isEmpty());
    }

    void copySelectedText()
    {
        Vt102Emulation emulation;
        TerminalDisplay terminal;
        auto *screen = emulation.createWindow();
        terminal.setScreenWindow(screen);
        terminal.setForceLocalSelection(true);
        const QByteArray text("Local clipboard text");
        emulation.receiveData(text.constData(), text.size());
        screen->setSelectionStart(0, 0, false);
        screen->setSelectionEnd(text.size() - 1, 0);
        int forwarded = 0;
        connect(&terminal, &TerminalDisplay::keyPressedSignal, this, [&](QKeyEvent *, bool) { ++forwarded; });
#ifdef Q_OS_MAC
        const auto copyModifiers = Qt::MetaModifier;
#else
        const auto copyModifiers = Qt::ControlModifier | Qt::ShiftModifier;
#endif
        QKeyEvent copy(QEvent::KeyPress, Qt::Key_C, copyModifiers, QStringLiteral("c"));
        QCoreApplication::sendEvent(&terminal, &copy);
        QCOMPARE(QApplication::clipboard()->text(), QString::fromUtf8(text));
        QCOMPARE(forwarded, 0);
        QKeyEvent interrupt(QEvent::KeyPress, Qt::Key_C, Qt::ControlModifier, QString(QChar(3)));
        QCoreApplication::sendEvent(&terminal, &interrupt);
        QCOMPARE(forwarded, 1);
    }
};

int main(int argc, char **argv)
{
    qputenv("QT_QPA_PLATFORM", "offscreen");
    QQuickWindow::setGraphicsApi(QSGRendererInterface::Software);
#ifdef Q_OS_MAC
    QCoreApplication::setAttribute(Qt::AA_MacDontSwapCtrlAndMeta);
#endif
    QApplication app(argc, argv);
    TerminalProtocolTest tests;
    return QTest::qExec(&tests, argc, argv);
}
#include "terminal_protocol.moc"
