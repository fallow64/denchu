#!/bin/bash
# The part of the build that runs inside the new system. /root/setup has what build-in-container.sh put there.
set -euo pipefail
setup=/root/setup

# ---- language, time, name
ln -sf /usr/share/zoneinfo/America/Chicago /etc/localtime
sed -i 's/^#\(en_US.UTF-8\)/\1/' /etc/locale.gen
locale-gen >/dev/null
echo LANG=en_US.UTF-8 > /etc/locale.conf
echo KEYMAP=us > /etc/vconsole.conf
echo denchu > /etc/hostname

# ---- the user: lain, password lain
useradd -m -G wheel,video,audio,input -s /usr/bin/fish -c lain lain
echo lain:lain | chpasswd
passwd -l root >/dev/null
echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/wheel
as_lain() { runuser -u lain -- env HOME=/home/lain XDG_CONFIG_HOME=/home/lain/.config "$@"; }

# ---- packages
pacman-key --init
pacman-key --populate archlinux cachyos
if compgen -G "$setup/aurpkg/*.pkg.tar.zst" >/dev/null; then
    pacman -U --noconfirm $setup/aurpkg/*.pkg.tar.zst
fi

# ---- the initramfs. Installing the boot screen makes it
cat > /etc/mkinitcpio.conf <<'MKINITCPIO'
MODULES=(virtio_gpu virtio_pci virtio_blk btrfs)
BINARIES=()
FILES=()
HOOKS=(base systemd plymouth modconf keyboard sd-vconsole block filesystems)
COMPRESSION="zstd"
MKINITCPIO

# ---- the desktop, installed just as on a real machine
$setup/denchu/install/system.sh
as_lain bash /usr/lib/denchu/user-setup.sh
as_lain mkdir -p /home/lain/.local/state
as_lain install -Dm644 -t /home/lain/.config/autostart /usr/share/denchu/denchu-first-run.desktop
as_lain touch /home/lain/.local/state/denchu-user-ready             # so that denchu-setup does not do it again at the first login

# ---- booting
cat > /etc/fstab <<'FSTAB'
LABEL=denchu / btrfs rw,noatime,compress=zstd:3 0 0
LABEL=DENCHU /boot vfat rw,noatime,umask=0077 0 2
FSTAB

if ! bootctl install --esp-path=/boot --no-variables; then          # it is picky about not being on a real partition
    mkdir -p /boot/EFI/{BOOT,systemd}
    cp /usr/lib/systemd/boot/efi/systemd-bootx64.efi /boot/EFI/BOOT/BOOTX64.EFI
fi
mkdir -p /boot/loader/entries
cat > /boot/loader/loader.conf <<'LOADER'
default denchu.conf
timeout 0
console-mode max
LOADER
cat > /boot/loader/entries/denchu.conf <<'ENTRY'
title denchu
linux /vmlinuz-linux-cachyos
initrd /initramfs-linux-cachyos.img
options root=LABEL=denchu rw quiet splash loglevel=3 systemd.show_status=false rd.udev.log_level=3 vt.global_cursor_default=0
ENTRY

# ---- services
systemctl enable NetworkManager sddm bluetooth fstrim.timer systemd-timesyncd qemu-guest-agent || true
systemctl set-default graphical.target
# A virtual graphics card forgets everything when the VM sleeps, and the desktop never comes back from it.
systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target suspend-then-hibernate.target

if [ -f $setup/vmkey.pub ]; then                                    # DEV=1, see build.sh
    systemctl enable sshd
    install -d -m700 -o lain -g lain /home/lain/.ssh
    install -m600 -o lain -g lain $setup/vmkey.pub /home/lain/.ssh/authorized_keys
    echo 'PasswordAuthentication no' > /etc/ssh/sshd_config.d/10-key-only.conf          # the password is in the README
    echo 'lain ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/z-dev
fi

# ---- pacman-key leaves these behind
rm -f /etc/pacman.d/gnupg/S.*
pkill gpg-agent || true
