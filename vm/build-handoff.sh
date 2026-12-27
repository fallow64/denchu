#!/bin/bash
# Builds build/handoff.so from vm/handoff.c, if it is missing or out of date.
set -euo pipefail
cd "$(dirname "$0")/.."

library=build/handoff.so
[ "$library" -nt vm/handoff.c ] && exit 0

mkdir -p build
protocol=/usr/share/wayland-protocols/unstable/pointer-constraints/pointer-constraints-unstable-v1.xml
wayland-scanner client-header "$protocol" build/pointer-constraints.h
wayland-scanner private-code "$protocol" build/pointer-constraints.c

gcc -shared -fPIC -O2 -Ibuild -o "$library" vm/handoff.c build/pointer-constraints.c \
    $(pkg-config --cflags --libs gtk+-3.0 gdk-wayland-3.0 wayland-client) -ldl -lpthread
