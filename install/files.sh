# Everything that install.sh puts on the system, for denchu-remove. Add new places here.

folders=(          # only have things of ours in them
    /usr/lib/denchu
    /usr/lib/qt6/qml/org/denchu
    /usr/share/denchu
    /usr/share/fonts/denchu
    /usr/share/icons/Denchu
    /usr/share/kwin/effects/denchu_exposure
    /usr/share/licenses/denchu-fonts
    /usr/share/plasma/desktoptheme/denchu
    /usr/share/plasma/look-and-feel/org.denchu.desktop
    /usr/share/plasma/plasmoids/org.denchu.address
    /usr/share/plasma/plasmoids/org.denchu.crossarm
    /usr/share/plasma/plasmoids/org.denchu.plates
    /usr/share/plasma/shells/org.denchu.shell
    /usr/share/plasma/wallpapers/org.denchu.town
    /usr/share/plymouth/themes/denchu
    /usr/share/sddm/themes/denchu
    /usr/share/sounds/denchu
    /usr/share/union/styles/denchu
    /usr/share/code/resources/app/extensions/denchu-theme
)
files=(            # in folders that others use too. install.sh saves what was there before
    /etc/firefox/policies/policies.json
    /etc/sddm.conf.d/10-denchu.conf
    /etc/xdg/autostart/denchu-first-run.desktop
    /usr/bin/denchu-remove
    /usr/bin/denchu-setup
    /usr/lib/firefox/defaults/pref/denchu.js
    /usr/lib/firefox/denchu.cfg
    /usr/lib/qt6/plugins/org.kde.kdecoration3/liborg.denchu.decoration.so
    /usr/lib/systemd/user/plasma-kwin_wayland.service.d/denchu.conf
    /usr/share/color-schemes/Denchu.colors
)
saved=/var/lib/denchu          # the files that were there before, and the settings of the boot screen
boot_settings=/etc/plymouth/plymouthd.conf
