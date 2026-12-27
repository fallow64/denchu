#!/bin/bash
# The part of build.sh that runs inside the container: installs CachyOS into a folder and turns that into a disk image.
# The file systems are made from folders, so nothing has to be mounted.
set -euo pipefail

root=/work/root
disk_gb=${SIZE_G:-40}
boot_gb=1
root_gb=$((disk_gb - 2))

# ---- install the packages
mkdir -p $root /pkgcache /hostcache
sed 's|^\[options\]|&\nCacheDir = /pkgcache\nCacheDir = /hostcache|' /etc/pacman.conf > /tmp/pacman.conf
mapfile -t packages < <(grep -v '^#' /image/packages.txt)
pacstrap -C /tmp/pacman.conf -c -M -G $root "${packages[@]}"

# ---- configure the system, from the inside
install -m644 /etc/pacman.conf $root/etc/pacman.conf
install -m644 /image/mirrorlist $root/etc/pacman.d/mirrorlist
setup=$root/root/setup
mkdir $setup
cp -r /denchu /aurpkg /image/configure-chroot.sh $setup/
[ -z "${DEV:-}" ] || cp /vmkey.pub $setup/
arch-chroot $root bash /root/setup/configure-chroot.sh
rm -r $setup

# ---- the boot partition
boot_image=/work/boot.img
truncate -s ${boot_gb}G $boot_image
mkfs.fat -F32 -n DENCHU $boot_image >/dev/null
(cd $root/boot && mcopy -i $boot_image -s ./* ::/)
mkdir /work/boot-files
mv $root/boot/* /work/boot-files/                  # or they would be on the root partition as well

# ---- the root partition
root_image=/work/root.img
truncate -s ${root_gb}G $root_image
mkfs.btrfs -q -L denchu --rootdir $root --compress zstd:3 $root_image

# ---- both together
disk=/out/$OUT.raw
rm -f "$disk"
truncate -s "${disk_gb}G" "$disk"
sgdisk --new=1:1M:+${boot_gb}G --typecode=1:ef00 --change-name=1:boot \
       --new=2:0:+${root_gb}G --typecode=2:8304 --change-name=2:denchu "$disk" >/dev/null
dd if=$boot_image of="$disk" bs=1M seek=1 conv=notrunc,sparse status=none
dd if=$root_image of="$disk" bs=1M seek=$((1 + boot_gb * 1024)) conv=notrunc,sparse status=none
qemu-img convert -O qcow2 "$disk" "/out/$OUT"
rm "$disk"
chown "$OWNER" "/out/$OUT"
echo "vm/$OUT is ready"
