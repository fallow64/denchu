#!/bin/bash
# Installs denchū on this computer, or updates it if it is already there. For CachyOS or Arch with Plasma 6.8.
#
#   ./install.sh         as yourself, not with sudo
#   denchu-remove        undoes it
#
# An update installs what changed in this folder and restarts only what needs it. Your bar, and settings that you changed
# yourself, stay as they are.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
[ $EUID != 0 ] || { echo "Run this as yourself, not with sudo. It asks for your password when it needs it."; exit 1; }

state=~/.local/state/denchu
is_plasma_running() { systemctl --user --quiet is-active plasma-plasmashell; }

is_first_time=false
if [ ! -d /usr/lib/denchu ] || [ ! -e ~/.local/state/denchu-setup-done ]; then
    is_first_time=true
    plasma=$(pacman -Q plasma-workspace 2>/dev/null | cut -d' ' -f2) || true
    if [[ $plasma != 6.8.* ]]; then
        echo "This is made for Plasma 6.8, and you have ${plasma:-no Plasma}. Parts of it may not work."
        read -rp "Continue? [y/N] " answer
        [[ $answer = [yY]* ]] || exit 1
    fi
    echo "Installing denchū. It replaces your bar, theme, shortcuts, login screen and boot screen, and Firefox's policies."
    echo "denchu-remove puts them back."
fi

# ---- a snapshot, unless there is something of denchū already, from an install that did not finish
if $is_first_time && [ ! -d /var/lib/denchu ] && [ -t 0 ]; then
    sudo install/snapshots.sh
fi

# ---- the packages that it needs
needed=(base-devel cmake extra-cmake-modules kcoreaddons kdecoration papirus-icon-theme plymouth python rsync sddm)
if ! missing=$(pacman -T "${needed[@]}"); then
    echo "These packages are needed first:" $missing
    sudo pacman -S --needed $missing
fi

# ---- the first time
if $is_first_time; then
    sudo install/system.sh
    if is_plasma_running && [ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]; then      # not over SSH or on a text console
        denchu-setup
        echo "Restart the computer to see all of it."
    else
        bash /usr/lib/denchu/user-setup.sh
        install -Dm644 -t ~/.config/autostart /usr/share/denchu/denchu-first-run.desktop
        echo "Restart the computer. The rest happens when you log in."
    fi
    exit
fi

# ---- an update
# One number for everything in some files and folders, to see whether an install changed them
fingerprint() { { find "$@" -type f -exec sha256sum {} + 2>/dev/null || true; } | sort | sha256sum; }

desktop_parts() {
    fingerprint /usr/lib/qt6/qml/org/denchu \
        /usr/share/plasma/{plasmoids/org.denchu.*,wallpapers/org.denchu.town,desktoptheme/denchu}
}
session_parts() {
    fingerprint /usr/share/{union/styles/denchu,color-schemes/Denchu.colors,icons/Denchu/cursors,kwin/effects/denchu_exposure} \
        /usr/lib/qt6/plugins/org.kde.kdecoration3 /usr/lib/systemd/user/plasma-kwin_wayland.service.d
}
bar_layout() { fingerprint /usr/share/denchu/layout.js; }

# These are what could keep you out of your computer, so then it offers a snapshot too.
differs() { [ -n "$(rsync -rcn --out-format=%n "$@")" ]; }          # differs FOLDER/ INSTALLED_FOLDER/
if [ -t 0 ] && { differs desktop/boot-screen/ /usr/share/plymouth/themes/denchu/ ||
                 differs desktop/login-screen/theme/ /usr/share/sddm/themes/denchu/; }; then
    echo "This update changes the boot screen or the login screen."
    sudo install/snapshots.sh
fi

old_desktop=$(desktop_parts)
old_session=$(session_parts)
old_layout=$(bar_layout)
sudo install/system.sh

user_setup=/usr/lib/denchu/user-setup.sh
settings=$(cat $user_setup $(find /usr/share/denchu/dotfiles -type f | sort) | sha256sum)
settings_changed=false
[ "$settings" = "$(cat $state/version 2>/dev/null)" ] || settings_changed=true

if $settings_changed || [ "$old_desktop" != "$(desktop_parts)" ]; then
    if is_plasma_running; then
        echo "Restarting the bar and the wallpaper"
        trap 'systemctl --user start plasma-plasmashell' EXIT          # even if something below fails
        systemctl --user stop plasma-plasmashell
    fi
    if $settings_changed; then
        echo "Applying the settings that are new"
        bash $user_setup
    fi
fi

if $settings_changed || [ "$old_session" != "$(session_parts)" ]; then
    echo "Log out and in again to see all of it."
fi
if [ "$old_layout" != "$(bar_layout)" ]; then
    echo "desktop/layout.js changed. To arrange the bar like that, run denchu-setup."
fi
echo "denchū is up to date"
