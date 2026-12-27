#!/bin/bash
# Builds Spotify in the VM, from its AUR folder in ~/aur/spotify there. Read the PKGBUILD first.
"$(dirname "$0")/ssh.sh" bash -s <<'IN_THE_VM'
set -euo pipefail
cd ~/aur/spotify
gpg --import keys/pgp/*.asc
makepkg -si --noconfirm --needed
IN_THE_VM
