TEMPLATE = app
TARGET = linpixel
QT += core gui widgets quick qml quickcontrols2 dbus network svg multimedia
CONFIG += c++20 release
CONFIG -= debug_and_release

DESTDIR = $$PWD/build
OBJECTS_DIR = $$PWD/build/obj
MOC_DIR = $$PWD/build/moc
RCC_DIR = $$PWD/build/rcc

INCLUDEPATH += \
    /usr/include/KF6/KGlobalAccel \
    /usr/include/KF6/KWindowSystem \
    /usr/include/KF6/KGuiAddons \
    /usr/include/KF6/KF6PulseAudioQt \
    /usr/include/LayerShellQt

# libdbus include paths differ between distros: ask pkg-config.
CONFIG += link_pkgconfig
PKGCONFIG += dbus-1

LIBS += -lKF6GlobalAccel -lKF6WindowSystem -lKF6GuiAddons -lKF6PulseAudioQt \
        -lLayerShellQtInterface

HEADERS += $$files(src/*.h)
SOURCES += $$files(src/*.cpp)
RESOURCES += linpixel.qrc

target.path = $$(HOME)/.local/bin
INSTALLS += target

desktop.files = linpixel.desktop
desktop.path = $$(HOME)/.local/share/applications
icon.files = assets/linpixel.svg
icon.path = $$(HOME)/.local/share/icons/hicolor/scalable/apps
INSTALLS += desktop icon

# Invisible panel widget that keeps KDE's clipboard (Klipper, Super+V) running without the tray icon.
plasmoid.files = plasma/io.linpixel.clipboardhost
plasmoid.path = $$(HOME)/.local/share/plasma/plasmoids
INSTALLS += plasmoid
