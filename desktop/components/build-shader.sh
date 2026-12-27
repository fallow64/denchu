#!/bin/bash
# Compiles town.frag into town.frag.qsb, which is what the desktop loads.
set -euo pipefail
cd "$(dirname "$0")"
/usr/lib/qt6/bin/qsb --glsl "300 es,120,150" --hlsl 50 --msl 12 -o town.frag.qsb town.frag
