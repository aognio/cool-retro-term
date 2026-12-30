#include <QApplication>
#include <QClipboard>
#include <QTest>

#include "ScreenWindow.h"
#include "TerminalDisplay.h"
#include "Vt102Emulation.h"

using namespace Konsole;

class TerminalProtocolTest : public QObject
{
    Q_OBJECT

private slots:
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
        terminal.copyClipboard();
        QCOMPARE(QApplication::clipboard()->text(), QString::fromUtf8(text));
    }
};

QTEST_MAIN(TerminalProtocolTest)
#include "terminal_protocol.moc"
