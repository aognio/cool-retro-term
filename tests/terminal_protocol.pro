QT += testlib widgets quick
CONFIG += testcase c++17
TEMPLATE = app
TARGET = terminal_protocol

isEmpty(TERMWIDGET_BUILD): TERMWIDGET_BUILD = ../qmltermwidget/QMLTermWidget
TERMWIDGET_BUILD = $$absolute_path($$TERMWIDGET_BUILD, $$OUT_PWD)
INCLUDEPATH += $$PWD/../qmltermwidget/lib
LIBS += -L$$quote($$TERMWIDGET_BUILD) -lqmltermwidget
macx {
    CONFIG -= app_bundle
    PRE_TARGETDEPS += $$TERMWIDGET_BUILD/libqmltermwidget.dylib
    QMAKE_RPATHDIR += @executable_path/$$relative_path($$TERMWIDGET_BUILD, $$OUT_PWD)
} else {
    PRE_TARGETDEPS += $$TERMWIDGET_BUILD/libqmltermwidget.so
    QMAKE_RPATHDIR += $$TERMWIDGET_BUILD
}
SOURCES += terminal_protocol.cpp
