#!/bin/bash
# Installs denchū on a CachyOS or Arch machine with Plasma 6.8.
#
#   sudo install/install.sh      then log in as yourself and run:  denchu-setup
#   denchu-remove                undoes both
#
# Safe to run again after changing anything here.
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

# True if something changed since the last install; use mark_done afterwards.   changed NAME FINGERPRINT
changed() { [ "$(cat "$library/$1.version" 2>/dev/null)" != "$2" ]; }
mark_done() { mkdir -p "$library"; echo "$2" > "$library/$1.version"; }

# ---- the first time: save what was there before, for denchu-remove
source install/files.sh
if [ ! -d $saved ]; then
    if [ ! -d $library ]; then       # or denchū is already here, from before denchu-remove existed
        [ ! -t 0 ] || bash install/snapshots.sh
        for file in "${files[@]}" $boot_settings; do
            [ ! -e "$file" ] || install -D --preserve-timestamps -m"$(stat -c %a "$file")" "$file" "$saved/before$file"
        done
    fi
    mkdir -p $saved
fi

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
install -Dm644 desktop/login-screen/sddm.conf /etc/sddm.conf.d/10-denchu.conf
put desktop/lock-screen/shell/ $plasma/shells/org.denchu.shell/
install -Dm644 desktop/lock-screen/kwin.conf /usr/lib/systemd/user/plasma-kwin_wayland.service.d/denchu.conf
put desktop/boot-screen/ $share/plymouth/themes/denchu/
boot_version=$(cat desktop/boot-screen/* | sha256sum | cut -c1-8)
if changed boot "$boot_version" && command -v plymouth-set-default-theme >/dev/null; then
    plymouth-set-default-theme -R denchu >/dev/null 2>&1 || true      # -R puts it into the initramfs, where it runs
    mark_done boot "$boot_version"
fi

# ---- window frames, compiled here so that they always match the installed KWin
frame=desktop/window-frame
frame_version=$(pacman -Q kdecoration | cut -d' ' -f2)-$(cat $frame/{deco.cpp,cursor.h,CMakeLists.txt} | sha256sum | cut -c1-8)
if changed deco "$frame_version"; then
    build_frame() {
        cmake -S $frame -B "$work/frame" -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_BUILD_TYPE=Release &&
        cmake --build "$work/frame" -j"$(nproc)" &&
        cmake --install "$work/frame"
    }
    build_frame > "$work/frame.log" 2>&1 || { cat "$work/frame.log"; exit 1; }
    mark_done deco "$frame_version"
fi

# ---- colours, Plasma theme, widget style, global theme
install -Dm644 -t $share/color-schemes theme/colours/Denchu.colors
plasma_theme=$plasma/desktoptheme/denchu
put --delete theme/plasma/ $plasma_theme/
install -m644 theme/colours/Denchu.colors $plasma_theme/colors
cp $plasma_theme/widgets/listitem.svg $plasma_theme/widgets/viewitem.svg
for variant in solid opaque translucent; do          # Plasma asks for these by name; here they all look the same
    mkdir -p $plasma_theme/$variant/{dialogs,widgets}
    cp $plasma_theme/dialogs/background.svg $plasma_theme/$variant/dialogs/
    cp $plasma_theme/widgets/{tooltip,panel-background}.svg $plasma_theme/$variant/widgets/
done
python3 theme/widgets/build.py $share/union/styles/denchu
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
icons_version=$(pacman -Q papirus-icon-theme | cut -d' ' -f2)-$(sha256sum theme/icons/recolour.py | cut -c1-8)
if changed icons "$icons_version"; then
    echo "Recolouring the icons, about ten seconds"
    python3 theme/icons/recolour.py "$work/icons"
    put --delete --exclude=/cursors "$work/icons/Denchu/" $share/icons/Denchu/
    mark_done icons "$icons_version"
fi

# ---- app settings. what belongs in home folders waits in /usr/share/denchu until denchu-setup copies it
put --delete dotfiles/ $share/denchu/dotfiles/
install -Dm644 desktop/layout.js $share/denchu/layout.js
install -Dm755 install/user-setup.sh $library/user-setup.sh
install -Dm644 install/files.sh $library/files.sh
install -Dm755 -t /usr/bin install/denchu-setup install/denchu-remove
install -Dm644 -t /etc/xdg/autostart install/denchu-first-run.desktop
put dotfiles/vscode/ /usr/share/code/resources/app/extensions/denchu-theme/     # also works if VS Code is installed later
if [ -d /usr/lib/firefox ]; then
    install -Dm644 dotfiles/firefox/policies.json /etc/firefox/policies/policies.json
    install -Dm644 dotfiles/firefox/autoconfig.js /usr/lib/firefox/defaults/pref/denchu.js
    install -Dm644 dotfiles/firefox/denchu.cfg /usr/lib/firefox/denchu.cfg
fi

# ---- a virtual graphics card forgets everything when the VM sleeps, and the desktop never comes back from it
if systemd-detect-virt -q; then
    systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target suspend-then-hibernate.target >/dev/null 2>&1
fi

echo "denchū installed"
