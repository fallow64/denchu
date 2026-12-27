# Where system.sh puts things, for denchu-remove. Add new folders here. Single files are remembered by `own` in system.sh.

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
saved=/var/lib/denchu          # `files` lists what we put into folders that others use too, `before` has what was there before
boot_settings=/etc/plymouth/plymouthd.conf
frame_plugin=/usr/lib/qt6/plugins/org.kde.kdecoration3/liborg.denchu.decoration.so
