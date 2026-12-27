#!/bin/bash
# Brings an installed system up to date with the project. Run as root, before anyone is logged in.
#   update-vm.sh VERSION    VERSION names the state of the project; nothing is installed if it is already the current one
set -uo pipefail
here=$(dirname "$(readlink -f "$0")")
version=$1
installed=/usr/lib/denchu/version

for home in /home/*/; do
    user=$(basename "$home")
    id "$user" >/dev/null 2>&1 || continue
    runuser -u "$user" -- mkdir -p "$home/Shared"
    # the folder shared with the host, if there is one
    mountpoint -q "$home/Shared" || mount -t 9p -o trans=virtio,version=9p2000.L,msize=262144 shared "$home/Shared" 2>/dev/null
    break   # it can only be mounted once, and belongs to the first user
done

[ "$(cat $installed 2>/dev/null)" = "$version" ] && exit 0
plymouth display-message --text="Installing" 2>/dev/null

if "$here/system.sh"; then
    echo "$version" > $installed
else
    echo "The update did not install completely. It tries again at the next start."
    exit 1
fi

for home in /home/*/; do
    user=$(basename "$home")
    [ -e "$home/.local/state/denchu-setup-done" ] || continue       # denchu-setup will do it at the first login
    runuser -u "$user" -- env HOME="${home%/}" bash /usr/lib/denchu/user-setup.sh
done
exit 0
