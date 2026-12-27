#!/bin/bash
# Builds vm/denchu.qcow2 from scratch. Needs Docker, but no root on this computer. Takes about ten minutes.
#
#   vm/image/build.sh
#   OUT=test.qcow2 vm/image/build.sh    another file name. It never overwrites an image that exists.
#   DEV=1 vm/image/build.sh             adds an SSH server that accepts build/vmkey, and sudo without a password, for the scripts
#                                 in vm/dev/. Do not give such an image to anyone.
#
# VS Code and Spotify are not in the official repositories. Packages of them in build/aurpkg are installed as well;
# vm/dev/aur.sh makes those.
set -euo pipefail
cd "$(dirname "$0")/../.."

image=${OUT:-denchu.qcow2}
if [ -e "vm/$image" ]; then
    echo "vm/$image already exists, with everything that is on it. Move it away first, or choose another name with OUT=."
    exit 1
fi

mkdir -p build/aurpkg vm
[ -f build/vmkey ] || ssh-keygen -q -t ed25519 -N '' -f build/vmkey

docker build -q -t denchu-builder vm/image
docker volume create denchu-pkg >/dev/null         # downloaded packages, kept for the next time
docker volume create denchu-work >/dev/null
docker run --rm -v denchu-work:/work alpine sh -c 'rm -rf /work/*'

options=(
    --rm --privileged
    -e DEV="${DEV:-}" -e OUT="$image" -e OWNER="$(id -u):$(id -g)"
    -v "$PWD/vm/image:/image:ro"
    -v "$PWD/desktop:/denchu/desktop:ro"
    -v "$PWD/theme:/denchu/theme:ro"
    -v "$PWD/dotfiles:/denchu/dotfiles:ro"
    -v "$PWD/install:/denchu/install:ro"
    -v "$PWD/vm:/out"
    -v "$PWD/build/aurpkg:/aurpkg:ro"
    -v "$PWD/build/vmkey.pub:/vmkey.pub:ro"
    -v denchu-pkg:/pkgcache
    -v denchu-work:/work
)
if [ -d /var/cache/pacman/pkg ]; then              # this computer has some of the packages already
    options+=(-v /var/cache/pacman/pkg:/hostcache:ro)
fi
docker run "${options[@]}" denchu-builder bash /image/build-in-container.sh
