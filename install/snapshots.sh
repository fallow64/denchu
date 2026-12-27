#!/bin/bash
# Offers to take btrfs snapshots of the system and of /home. ../install.sh runs this before the first install, and before an
# update of the boot screen or the login screen.
#
# They go next to the original subvolumes: @ gets @-before-denchu-DATE. denchu-remove does not need them. They are for when it is
# not enough, and how to use them is written to denchu-undo-DATE.txt in your home folder.
set -euo pipefail

device_of() { findmnt -no SOURCE --nofsroot "$1"; }
suffix=-before-denchu-$(date +%Y-%m-%d-%H%M)
subvolume_of() { findmnt -no FSROOT "$1"; }         # like /@

# A system that is not in a subvolume of its own cannot be swapped for a snapshot.
[ "$(findmnt -no FSTYPE /)" = btrfs ] && [ "$(subvolume_of /)" != / ] || exit 0

places=(/)
if mountpoint -q /home && [ "$(device_of /home)" = "$(device_of /)" ]; then
    places+=(/home)
fi

read -rp "Take a snapshot of your system and home folders first? It takes a second. [Y/n] " answer
[[ $answer = [nN]* ]] && exit 0

mount_point=$(mktemp -d)
mount -o subvolid=5 "$(device_of /)" "$mount_point"
trap 'umount "$mount_point" && rmdir "$mount_point"' EXIT

# /boot is usually not on btrfs. A copy of it goes along with the snapshot of the system, and is not kept outside of it.
boot_copy=/var/lib/boot-before-denchu
if mountpoint -q /boot; then
    rm -rf "$boot_copy"
    mkdir -m700 "$boot_copy"
    cp -r /boot/. "$boot_copy"
fi
for place in "${places[@]}"; do
    subvolume=$(subvolume_of "$place")
    snapshot=$subvolume$suffix
    btrfs subvolume snapshot -r "$place" "$mount_point$snapshot" >/dev/null
    echo "Snapshot of $place: $snapshot"
done
rm -rf "$boot_copy"

# ---- how to use them
owner=${SUDO_USER:-root}
manual=$(getent passwd "$owner" | cut -d: -f6)/denchu-undo${suffix#-before-denchu}.txt
uuid=$(findmnt -no UUID /)
system=$(subvolume_of /)
boot_device=$(findmnt -no UUID /boot || true)
is_update=false          # then the snapshot has an older denchū in it, and your settings have to stay the way they are
[ ! -d /usr/lib/denchu ] || is_update=true
{
    cat <<TEXT
HOW TO UNDO DENCHU

Keep a copy of this on your phone.


1. THE NORMAL WAY

    denchu-remove

Also works without a desktop: press Ctrl+Alt+F3, log in, type it there.


2. ONE FILE FROM BEFORE

    sudo mount -o subvolid=5 UUID=$uuid /mnt

The old files are in these folders. Copy out what you need, then: sudo umount /mnt

TEXT
    for place in "${places[@]}"; do
        echo "    /mnt$(subvolume_of "$place")$suffix      $place"
    done
    cat <<TEXT


3. THE WHOLE SYSTEM, AS IT WAS

Only if 1 did not help. This also undoes every update and every program that you installed since. Your home folder stays as
it is. From the text console, or from a live USB:

    sudo mount -o subvolid=5 UUID=$uuid /mnt
    sudo mv /mnt$system /mnt$system-broken
    sudo btrfs subvolume snapshot /mnt$system$suffix /mnt$system
TEXT
    if [ -n "$boot_device" ]; then
        cat <<TEXT
    sudo mkdir -p /tmp/boot
    sudo mount UUID=$boot_device /tmp/boot
    sudo cp -r /mnt$system$boot_copy/. /tmp/boot
TEXT
    fi
    echo "    sync"
    if $is_update; then
        cat <<TEXT
    sudo reboot

This goes back to the denchu from before the update. To remove it completely, run denchu-remove afterwards.
TEXT
    else
        cat <<TEXT
    cp -a ~/.local/state/denchu/before/. ~/
    rm -r ~/.local/state/denchu ~/.local/state/denchu-setup-done
    sudo reboot

The lines with "cp -a" and "rm -r" put back your old Plasma settings. From a live USB, leave them out: run them later, after
you log in on the text console, and restart again.
TEXT
    fi
    cat <<TEXT

The replaced system stays in $system-broken. Subvolumes inside of it, such as those of Docker, are still there. Move them
back if you have any, then delete it like the snapshots below.


4. WHEN YOU ARE HAPPY: DELETE THE SNAPSHOTS

They keep everything that you delete or change on the disk, so do not keep them for more than a few weeks.

    sudo mount -o subvolid=5 UUID=$uuid /mnt
TEXT
    for place in "${places[@]}"; do
        echo "    sudo btrfs subvolume delete /mnt$(subvolume_of "$place")$suffix"
    done
    echo "    sudo umount /mnt"
} > "$manual"
chown "$owner:" "$manual"
echo "How to go back to them is in $manual. Keep a copy on your phone."
