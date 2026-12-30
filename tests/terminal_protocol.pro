QT += testlib widgets quick
CONFIG += testcase c++17
TEMPLATE = app
TARGET = terminal_protocol

isEmpty(TERMWIDGET_BUILD): error(Set TERMWIDGET_BUILD to the QMLTermWidget plugin directory in the build tree.)
INCLUDEPATH += $$PWD/../qmltermwidget/lib
LIBS += -L$$TERMWIDGET_BUILD -lqmltermwidget
QMAKE_RPATHDIR += $$TERMWIDGET_BUILD
SOURCES += terminal_protocol.cpp
