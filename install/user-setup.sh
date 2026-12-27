#!/bin/bash
# Sets up one user: theme, fonts, shortcuts, app settings. denchu-setup runs this as that user. Safe to run again.
set -u
shipped=/usr/share/denchu/dotfiles

# set_in FILE GROUP KEY VALUE [KEY VALUE ...]   changes settings in one of KDE's files in ~/.config
set_in() {
    local file=$1 group=$2
    shift 2
    while [ $# -gt 0 ]; do
        kwriteconfig6 --file "$file" --group "$group" --key "$1" "$2"
        shift 2
    done
}

# ---- look
set_in kdeglobals KDE \
    LookAndFeelPackage org.denchu.desktop \
    AutomaticLookAndFeel false \
    DefaultLightLookAndFeel org.denchu.desktop \
    DefaultDarkLookAndFeel org.denchu.desktop \
    widgetStyle Union \
    unionStyle denchu \
    SingleClick false
set_in kdeglobals Sounds Theme denchu
set_in ksplashrc KSplash Theme org.denchu.desktop
set_in kscreenlockerrc Greeter WallpaperPlugin org.denchu.town

# font FAMILY SIZE   in the format that Qt stores fonts in
font() { echo "$1,$2,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"; }
set_in kdeglobals General \
    font "$(font 'IBM Plex Sans' 10)" \
    menuFont "$(font 'IBM Plex Sans' 10)" \
    toolBarFont "$(font 'IBM Plex Sans' 10)" \
    smallestReadableFont "$(font 'IBM Plex Sans' 8)" \
    fixed "$(font 'IBM Plex Mono' 10)"
set_in kdeglobals WM activeFont "$(font 'IBM Plex Sans SmBld' 11)"

# ---- windows
set_in kwinrc Desktops Number 4 Rows 4 \
    Name_1 "Wire 1" Name_2 "Wire 2" Name_3 "Wire 3" Name_4 "Wire 4"
set_in kwinrc org.kde.kdecoration2 \
    library org.denchu.decoration \
    theme denchu \
    ButtonsOnLeft M \
    ButtonsOnRight IAX \
    BorderSizeAuto false \
    BorderSize None
set_in kwinrc Plugins \
    denchu_exposureEnabled true \
    scaleEnabled false \
    slidingpopupsEnabled false \
    blurEnabled false \
    contrastEnabled false
set_in kwinrc Effect-overview BorderActivate 9          # 9 = no screen edge opens the overview
set_in kwinrc TabBox HighlightWindows false
set_in kwinrc EdgeBarrier EdgeBarrier 0 CornerBarrier false
set_in ksmserverrc General loginMode emptySession

# ---- keyboard: Caps Lock is another Super
set_in kxkbrc Layout Options caps:super ResetOldOptions true

# ---- shortcuts
tab=$'\t'       # goes between two shortcuts for the same thing

# shortcut COMPONENT ACTION KEYS DEFAULT DESCRIPTION
shortcut() { set_in kglobalshortcutsrc "$1" "$2" "$3,$4,$5"; }
shortcut kwin "Window Close" "Alt+F4${tab}Meta+C" Alt+F4 "Close Window"
shortcut kwin "Window Maximize" "Meta+F${tab}Meta+PgUp" Meta+PgUp "Maximize Window"
for n in 1 2 3 4; do
    shifted=$(cut -d' ' -f$n <<< '! @ # $')             # what Shift+1 to Shift+4 type
    shortcut kwin "Switch to Desktop $n" "Ctrl+F$n${tab}Meta+$n" "Ctrl+F$n" "Switch to Desktop $n"
    shortcut kwin "Window to Desktop $n" "Meta+$shifted" none "Window to Desktop $n"
done

# These would be in the way of the ones above and below.
for n in 1 2 3 4; do
    shortcut plasmashell "activate task manager entry $n" none "Meta+$n" "Activate Task Manager Entry $n"
done
shortcut kwin "Edit Tiles" none Meta+T "Toggle Tiles Editor"
shortcut plasmashell show-on-mouse-pos none Meta+V "Show Clipboard Items at Mouse Position"
shortcut plasmashell "manage activities" none Meta+Q "Show Activity Switcher"

# opens APP KEYS
opens() { kwriteconfig6 --file kglobalshortcutsrc --group services --group "$1.desktop" --key _launch "$2"; }
opens Alacritty Meta+T
opens firefox Meta+V
opens org.kde.dolphin Meta+H
opens systemsettings "Tools${tab}Meta+E"
opens org.kde.krunner "Search${tab}Alt+Space${tab}Alt+F2${tab}Meta+Space"

# ---- the bar: its menus open at the size they were designed for, not at one that Plasma remembers
panels=~/.config/plasma-org.kde.plasma.desktop-appletsrc
if [ -f $panels ]; then
    sed -i '/^popup\(Height\|Width\)=/d' $panels

    # A bar from before layout.js set up the tray still has KDE's music player in it. Do here what layout.js does.
    if grep -q '^extraItems=.*mediacontroller' $panels; then
        unwanted='plasma\.mediacontroller|plasma\.weather|plasma\.dwellclicker|kdeconnect|kscreen'
        compgen -G '/sys/class/power_supply/BAT*' >/dev/null || unwanted+='|plasma\.battery'
        always=org.kde.plasma.notifications,org.kde.plasma.clipboard,org.kde.plasma.devicenotifier
        sed -Ei "/^extraItems=/{s/org\.kde\.($unwanted)(,|\$)//g; s/,\$//; s/\$/\nshownItems=$always/}" $panels
    fi
fi

# ---- apps
# Files of yours that differ are kept as NAME.before-denchu.
rsync -rl --checksum --backup --suffix=.before-denchu $shipped/home/ ~/

set_in kdeglobals General TerminalApplication alacritty TerminalService Alacritty.desktop
set_in konsolerc "Desktop Entry" DefaultProfile denchu.profile
set_in konsolerc MainWindow MenuBar Disabled
set_in konsolerc KonsoleWindow RememberWindowSize false
set_in kwalletrc Wallet "First Use" false

# VS Code: only if you have no settings of your own
vscode=~/.config/Code/User/settings.json
[ -e $vscode ] || install -Dm644 $shipped/vscode-settings.json $vscode

# Print Screen saves straight away. In the VM, ~/Shared is a folder of the real computer.
if [ -d ~/Shared ]; then
    set_in spectaclerc ImageSave imageSaveLocation "file://$HOME/Shared/"
    set_in spectaclerc General autoSaveImage true
fi

for version in 3 4; do
    css=~/.config/gtk-$version.0/gtk.css
    touch "$css"
    grep -q denchu.css "$css" || echo "@import 'denchu.css';" >> "$css"
done

# Firefox: a profile, if there is none yet
if [ ! -e ~/.mozilla/firefox/profiles.ini ] && [ ! -e ~/.config/mozilla/firefox/profiles.ini ]; then
    mkdir -p ~/.mozilla/firefox/denchu.default
    cp $shipped/firefox/profiles.ini ~/.mozilla/firefox/
fi
if [ -d ~/.mozilla/firefox/denchu.default ]; then
    cp -r $shipped/firefox/{chrome,user.js} ~/.mozilla/firefox/denchu.default/
fi

# LibreOffice: only if it has never been started
libreoffice=~/.config/libreoffice/4/user/registrymodifications.xcu
if [ ! -e "$libreoffice" ] && command -v soffice >/dev/null; then
    version=$(pacman -Q libreoffice-fresh 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -1)
    mkdir -p "$(dirname "$libreoffice")"
    sed "s/@VERSION@/${version:-26.2}/" $shipped/libreoffice.xcu > "$libreoffice"
fi

# ---- keep developers' tools that came along with something else out of the app menu
hidden=(
    assistant designer linguist qdbusviewer cmake-gui lstopo electron*
    qv4l2 qvidcap vkcube vkcubepp vkcube-wayland bssh bvnc avahi-discover
    octopi-cachecleaner octopi-notifier octopi-repoeditor
    org.kde.kwrite org.kde.kdeconnect.sms org.kde.kuserfeedback-console
)
mkdir -p ~/.local/share/applications
for name in "${hidden[@]}"; do
    for entry in /usr/share/applications/$name.desktop; do       # not quoted, because of electron*
        [ -f "$entry" ] || continue
        sed -e '/^NoDisplay/d' -e 's/^\[Desktop Entry\]/&\nNoDisplay=true/' "$entry" \
            > ~/.local/share/applications/"$(basename "$entry")"
    done
done
