#!/bin/bash
# Installs the system's part of denchū: everything outside of home folders. ../install.sh runs this, and so does the VM.
# Run it as root. Safe to run again after changing anything here.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")/.."
[ $EUID = 0 ] || { echo "Run this with sudo."; exit 1; }

share=/usr/share
plasma=$share/plasma
library=/usr/lib/denchu          # scripts and build stamps
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
umask 022

# Copies files without ever carrying this folder's owners, permissions or times onto system folders.
put() { rsync -rl --mkpath --no-perms --no-owner --no-group --omit-dir-times --chmod=D755,Fu=rw,Fgo=r,Fa+X "$@"; }

# Copies one file to a folder that others use too. What was there before is saved for denchu-remove.
# own MODE SOURCE TARGET
own() {
    save_original "$3" "$2"
    install -Dm"$1" "$2" "$3"
}
# save_original TARGET [SOURCE]   call this before changing TARGET. If it is the same as SOURCE already, there is nothing to save.
save_original() {
    local copy=$saved/before$1
    ! grep -qxF "$1" $saved/files || return 0
    if [ -e "$1" ] || [ -L "$1" ]; then
        if [ $# = 1 ] || ! cmp -s "$1" "$2"; then
            mkdir -p "$(dirname "$copy")"
            cp -aT "$1" "$copy"
        fi
    fi
    echo "$1" >> $saved/files          # last, so that an interrupted copy is made again
}

# True if something changed since the last install; use mark_done afterwards.   changed NAME FINGERPRINT
changed() { [ "$(cat "$library/$1.version" 2>/dev/null)" != "$2" ]; }
mark_done() { mkdir -p "$library"; echo "$2" > "$library/$1.version"; }

# ---- what denchu-remove needs. This comes first, so that an install that fails halfway can be undone
source install/files.sh
mkdir -p $saved/before $library
chmod 700 $saved
touch $saved/files
install -m644 install/files.sh $library/files.sh
install -m644 install/shortcuts.sh $library/shortcuts.sh
own 755 install/denchu-remove /usr/bin/denchu-remove

# ---- build everything, before changing anything that you see. If a part cannot be built, this stops here
frame=desktop/window-frame
frame_version=$(pacman -Q kdecoration | cut -d' ' -f2)-$(cat $frame/{deco.cpp,cursor.h,CMakeLists.txt} | sha256sum | cut -c1-8)
frame_changed=false
if changed deco "$frame_version" || [ ! -e "$frame_plugin" ]; then
    frame_changed=true
    bash install/build-frame.sh $frame "$work/frame.so"
fi
icons_version=$(pacman -Q papirus-icon-theme | cut -d' ' -f2)-$(sha256sum theme/icons/recolour.py | cut -c1-8)
icons_changed=false
if changed icons "$icons_version"; then
    icons_changed=true
    echo "Recolouring the icons, about ten seconds"
    python3 theme/icons/recolour.py "$work/icons"
fi
python3 theme/widgets/build.py "$work/widget-style"

# ---- the desktop itself
put --delete desktop/components/ /usr/lib/qt6/qml/org/denchu/
put --delete desktop/app-menu/ $plasma/plasmoids/org.denchu.crossarm/
put --delete desktop/window-bar/ $plasma/plasmoids/org.denchu.plates/
put --delete desktop/clock/ $plasma/plasmoids/org.denchu.address/
put --delete desktop/wallpaper/ $plasma/wallpapers/org.denchu.town/
put --delete desktop/window-effect/ $share/kwin/effects/denchu_exposure/
put --delete desktop/start-page/ $share/denchu/start/
install -Dm755 desktop/wired $library/wired

# ---- login screen, lock screen, boot screen
put desktop/login-screen/theme/ $share/sddm/themes/denchu/
own 644 desktop/login-screen/sddm.conf /etc/sddm.conf.d/10-denchu.conf
put desktop/lock-screen/shell/ $plasma/shells/org.denchu.shell/
own 644 desktop/lock-screen/kwin.conf /usr/lib/systemd/user/plasma-kwin_wayland.service.d/denchu.conf
put desktop/boot-screen/ $share/plymouth/themes/denchu/

# ---- window frames. KWin runs this code, so it is compiled here and again after every update of KDecoration
if $frame_changed; then
    own 755 "$work/frame.so" "$frame_plugin"
    mark_done deco "$frame_version"
fi
put --delete $frame/ $share/denchu/window-frame/
install -m755 install/build-frame.sh $library/build-frame.sh
own 644 install/denchu-window-frame.hook /usr/share/libalpm/hooks/denchu-window-frame.hook

# ---- colours, Plasma theme, widget style, global theme
own 644 theme/colours/Denchu.colors $share/color-schemes/Denchu.colors
plasma_theme=$plasma/desktoptheme/denchu
put --delete theme/plasma/ $plasma_theme/
install -m644 theme/colours/Denchu.colors $plasma_theme/colors
cp $plasma_theme/widgets/listitem.svg $plasma_theme/widgets/viewitem.svg
for variant in solid opaque translucent; do          # Plasma asks for these by name; here they all look the same
    mkdir -p $plasma_theme/$variant/{dialogs,widgets}
    cp $plasma_theme/dialogs/background.svg $plasma_theme/$variant/dialogs/
    cp $plasma_theme/widgets/{tooltip,panel-background}.svg $plasma_theme/$variant/widgets/
done
put --delete "$work/widget-style/" $share/union/styles/denchu/
global_theme=$plasma/look-and-feel/org.denchu.desktop
put theme/global-theme/ $global_theme/
install -Dm644 desktop/layout.js $global_theme/contents/layouts/org.kde.plasma.desktop-layout.js

# ---- fonts, sounds, cursors, icons
put --delete --exclude="OFL*" theme/fonts/ $share/fonts/denchu/
rm -f $share/licenses/denchu-fonts/OFL*
install -Dm644 -t $share/licenses/denchu-fonts theme/fonts/OFL*
fc-cache -f >/dev/null
put theme/sounds/denchu/ $share/sounds/denchu/
put theme/cursors/denchu/ $share/icons/Denchu/cursors/
if $icons_changed; then
    put --delete --exclude=/cursors "$work/icons/Denchu/" $share/icons/Denchu/
    mark_done icons "$icons_version"
fi

# ---- app settings. what belongs in home folders waits in /usr/share/denchu until denchu-setup copies it
put --delete dotfiles/ $share/denchu/dotfiles/
install -Dm644 desktop/layout.js $share/denchu/layout.js
install -Dm755 install/user-setup.sh $library/user-setup.sh
install -Dm644 install/denchu-first-run.desktop $share/denchu/denchu-first-run.desktop
own 755 install/denchu-setup /usr/bin/denchu-setup
put dotfiles/vscode/ /usr/share/code/resources/app/extensions/denchu-theme/     # also works if VS Code is installed later
if [ -d /usr/lib/firefox ]; then
    own 644 dotfiles/firefox/policies.json /etc/firefox/policies/policies.json
    own 644 dotfiles/firefox/autoconfig.js /usr/lib/firefox/defaults/pref/denchu.js
    own 644 dotfiles/firefox/denchu.cfg /usr/lib/firefox/denchu.cfg
fi

# ---- the boot screen. It runs from the initramfs, so that has to be made again. This is last: nothing else can fail after it
boot_version=$(cat desktop/boot-screen/* | sha256sum | cut -c1-8)
if changed boot "$boot_version" && command -v plymouth-set-default-theme >/dev/null; then
    echo "Setting up the boot screen, about half a minute"
    save_original $boot_settings
    plymouth-set-default-theme denchu
    rm -f ${boot_settings}e                              # that command leaves a copy with this name
    if ! /usr/lib/plymouth/plymouth-update-initrd > "$work/boot.log" 2>&1; then
        cat "$work/boot.log"
        echo
        echo "DO NOT RESTART YET. The files that start this computer could not be made again; the reason is above."
        echo "Fix that, then run this again. Or try: sudo mkinitcpio -P"
        exit 1
    fi
    mark_done boot "$boot_version"
fi

echo "The system part is installed"
