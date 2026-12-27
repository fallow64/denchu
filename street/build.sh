#!/bin/bash
# Draws the street again, into desktop/components/art. Takes about half a minute.
# street/build.sh FOLDER 720 makes a quick preview of noon in FOLDER instead.
set -euo pipefail
cd "$(dirname "$0")"

mkdir -p ../build
g++ -O3 -march=native -ffast-math -std=c++20 *.cpp -o ../build/street -lpthread

../build/street "${1:-../desktop/components/art}" "${2:--1}" road-text.pgm
