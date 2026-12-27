# For user-setup.sh and denchu-remove.
#
# KWin reads kglobalshortcutsrc only when it starts, and later writes what it remembers over whatever is in that file. So new
# shortcuts wait in a second file, and systemd puts that in place the next time, just before KWin starts.

use_shortcuts_at_next_login() {          # use_shortcuts_at_next_login FILE
    local waiting=~/.config/kglobalshortcutsrc.denchu-next
    local folder=~/.config/systemd/user/plasma-kwin_wayland.service.d
    cp -L "$1" "$waiting"
    mkdir -p "$folder"
    cat > "$folder/denchu-shortcuts.conf" <<'UNIT'
# Puts new shortcuts in place, once, and deletes itself.
[Service]
ExecStartPre=-/bin/sh -c 'cd "%h/.config" && mv kglobalshortcutsrc.denchu-next kglobalshortcutsrc; \
    cd systemd/user && rm -f plasma-kwin_wayland.service.d/denchu-shortcuts.conf; rmdir plasma-kwin_wayland.service.d'
UNIT
    systemctl --user daemon-reload 2>/dev/null || true
}
