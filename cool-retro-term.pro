TEMPLATE = subdirs

CONFIG += ordered

SUBDIRS += qmltermwidget
SUBDIRS += app

terminal_tests {
    SUBDIRS += terminal_protocol
    terminal_protocol.file = tests/terminal_protocol.pro
    terminal_protocol.depends = qmltermwidget
    terminal_protocol.CONFIG += no_install
}

desktop.files += cool-retro-term.desktop
desktop.path += /usr/share/applications

INSTALLS += desktop
