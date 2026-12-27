#!/bin/bash
# Runs a command inside the VM's desktop session, so that it can use the screen and the session bus.   vm/dev/sess.sh COMMAND
session=(
    XDG_RUNTIME_DIR=/run/user/1000
    DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
    WAYLAND_DISPLAY=wayland-1
    XDG_CONFIG_DIRS=/home/lain/.config/kdedefaults:/etc/xdg     # the icon theme is set there
    XDG_SESSION_TYPE=wayland
    XDG_CURRENT_DESKTOP=KDE
    KDE_FULL_SESSION=true
    KDE_SESSION_VERSION=6
    QT_QPA_PLATFORM=wayland
)
"$(dirname "$0")/ssh.sh" "env ${session[*]} bash -s" <<< "$1"
