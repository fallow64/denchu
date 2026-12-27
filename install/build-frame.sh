#!/bin/bash
# Compiles the window frames. They run inside KWin, so they have to match the installed version of KDecoration.
#
#   build-frame.sh SOURCE_FOLDER OUTPUT_FILE
#   build-frame.sh --after-update      what pacman runs, as root, when KDecoration was updated
set -euo pipefail

work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT

build() {
    if ! {
        cmake -S "$1" -B "$work/build" -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_BUILD_TYPE=Release &&
        cmake --build "$work/build" -j"$(nproc)" &&
        DESTDIR=$work/result cmake --install "$work/build"
    } > "$work/log" 2>&1; then
        cat "$work/log"
        return 1
    fi
    find "$work/result" -name '*.so' -exec install -Dm755 {} "$2" \;
}

if [ "$1" = --after-update ]; then
    source /usr/lib/denchu/files.sh
    if ! build /usr/share/denchu/window-frame "$frame_plugin"; then
        rm -f "$frame_plugin"          # an old one could crash KWin. Without it, KWin uses Breeze
        echo "denchū's window frames could not be compiled, so windows have KDE's until ./install.sh works again."
    fi
else
    build "$1" "$2"
fi
