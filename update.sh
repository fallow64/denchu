#!/bin/bash
# Installs what you changed in this folder on this computer, and restarts only what needs it.
#
#   ./update.sh
#
# It leaves the bar as you arranged it. App settings and KDE settings from dotfiles/ and install/user-setup.sh are only
# applied again if something in them changed.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
[ $EUID != 0 ] || { echo "Run this as yourself, not with sudo."; exit 1; }

state=~/.local/state/denchu
if [ ! -e $state/changed ]; then
    echo "denchū is not set up yet. The README says how: \"Install it on a real computer\"."
    exit 1
fi

# One number for everything in some files and folders, to see whether an install changed them
fingerprint() { find "$@" -type f -exec sha256sum {} + 2>/dev/null | sort | sha256sum; }

desktop_parts() {
    fingerprint /usr/lib/qt6/qml/org/denchu \
        /usr/share/plasma/{plasmoids/org.denchu.*,wallpapers/org.denchu.town,desktoptheme/denchu}
}
session_parts() {
    fingerprint /usr/share/{union/styles/denchu,color-schemes/Denchu.colors,icons/Denchu/cursors,kwin/effects/denchu_exposure} \
        /usr/lib/qt6/plugins/org.kde.kdecoration3 /usr/lib/systemd/user/plasma-kwin_wayland.service.d
}
bar_layout() { fingerprint /usr/share/denchu/layout.js; }

old_desktop=$(desktop_parts)
old_session=$(session_parts)
old_layout=$(bar_layout)
sudo install/install.sh

user_setup=/usr/lib/denchu/user-setup.sh
settings=$(cat $user_setup $(find /usr/share/denchu/dotfiles -type f | sort) | sha256sum)
settings_changed=false
[ "$settings" = "$(cat $state/version 2>/dev/null)" ] || settings_changed=true

if $settings_changed || [ "$old_desktop" != "$(desktop_parts)" ]; then
    is_running=false
    ! systemctl --user --quiet is-active plasma-plasmashell || is_running=true
    ! $is_running || systemctl --user stop plasma-plasmashell
    if $settings_changed; then
        echo "Applying the settings"
        bash $user_setup
    fi
    if $is_running; then
        echo "Restarting the bar and the wallpaper"
        systemctl --user start plasma-plasmashell
    fi
fi

if $settings_changed || [ "$old_session" != "$(session_parts)" ]; then
    echo "Log out and in again to see all of it."
fi
if [ "$old_layout" != "$(bar_layout)" ]; then
    echo "desktop/layout.js changed. To arrange the bar like that, run denchu-setup."
fi
