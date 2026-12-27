#!/bin/bash
# Builds and installs a package from the AUR in the VM, and keeps it in build/aurpkg for new images.
#
#   vm/dev/aur.sh visual-studio-code-bin
#
# The first time it only downloads the build files to ~/aur in the VM. Read them, then run it again.
set -euo pipefail
cd "$(dirname "$0")/../.."
package=$1
mkdir -p build/aurpkg

vm/dev/ssh.sh bash -s "$package" >&2 <<'IN_THE_VM'
set -euo pipefail
folder=~/aur/$1
if [ ! -d "$folder" ]; then
    git clone -q "https://aur.archlinux.org/$1.git" "$folder"
    echo "Read the files in $folder in the VM, then run this again."
    exit 1
fi
cd "$folder"
if compgen -G "keys/pgp/*.asc" >/dev/null; then
    gpg --import keys/pgp/*.asc
fi
if pacman -Q code >/dev/null 2>&1 && [ "$1" = visual-studio-code-bin ]; then
    sudo pacman -R --noconfirm code          # they cannot be installed together
fi
makepkg -si --noconfirm --needed
IN_THE_VM

vm/dev/ssh.sh "cd ~/aur/$package && tar -c *.pkg.tar.zst" | tar -x -C build/aurpkg
