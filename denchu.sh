#!/bin/bash
# Starts the denchu VM.
#
#   ./denchu.sh            in a window
#   ./denchu.sh full       full screen
#   ./denchu.sh headless   without any window, for development
#
# Keys, while the VM has the pointer:
#   Ctrl+Alt+G   minimise the VM and give the keyboard back
#   Ctrl+Alt+F   full screen on and off
#
# Settings come from the environment: MEM=8G CPUS=6 RES=2560x1440 DISK=other.qcow2 ./denchu.sh
#
# If desktop/, theme/, dotfiles/ or install/ changed since the last start, the VM installs them before the login screen
# appears. shared/ is ~/Shared inside the VM; screenshots taken there land in it.
set -euo pipefail
cd "$(dirname "$0")"

mode=${1:-window}
disk=${DISK:-vm/denchu.qcow2}
memory=${MEM:-6G}
cpus=${CPUS:-$(($(nproc) / 2))}
resolution=${RES:-1920x1080}
firmware=/usr/share/edk2/x64

[ -f "$disk" ] || { echo "There is no $disk yet. Build it with vm/image/build.sh"; exit 1; }
[ -f vm/vars.fd ] || cp "$firmware/OVMF_VARS.4m.fd" vm/vars.fd
mkdir -p shared

# ---- the window
if [ "$mode" = headless ]; then
    display=(-display egl-headless,rendernode=/dev/dri/renderD128 -vnc unix:vm/vnc.sock)
    audio=none
else
    full_screen=off
    [ "$mode" = full ] && full_screen=on
    display=(-display "gtk,gl=on,zoom-to-fit=on,show-menubar=off,grab-on-hover=on,full-screen=$full_screen")
    audio=pipewire
    # Ctrl+Alt+G, Super+drag and the real refresh rate. The VM also runs without it, just without those.
    if vm/build-handoff.sh; then
        export LD_PRELOAD=$PWD/build/handoff.so${LD_PRELOAD:+:$LD_PRELOAD}
    else
        echo "Could not build vm/handoff.c, carrying on without it."
    fi
fi

# ---- what the VM installs. It gets a copy, because the rest of this folder is none of its business
sources=build/for-vm
rm -rf "$sources"
mkdir -p "$sources"
cp -r desktop theme dotfiles install "$sources/"
version=$(cd "$sources" && find . -type f -print0 | sort -z | xargs -0 sha256sum | sha256sum | cut -c1-16)

# ---- the shared folders, and the systemd units that use them (handed to the VM as systemd credentials)
credential() { echo "type=11,value=io.systemd.credential.binary:$1=$(sed "s/@VERSION@/$version/" "$2" | base64 -w0)"; }
shares=(
    -virtfs "local,path=$sources,mount_tag=denchu,security_model=none,readonly=on"
    -virtfs local,path=shared,mount_tag=shared,security_model=mapped-xattr
    -smbios "$(credential systemd.extra-unit.denchu-update.service vm/guest/denchu-update.service)"
    -smbios "$(credential systemd.unit-dropin.sddm.service vm/guest/sddm-dropin.conf)"
)

exec qemu-system-x86_64 \
    -name denchu,process=denchu \
    -machine q35,accel=kvm -cpu host -smp "$cpus" -m "$memory" \
    -global ICH9-LPC.disable_s3=1 -global ICH9-LPC.disable_s4=1 \
    -drive "if=pflash,format=raw,readonly=on,file=$firmware/OVMF_CODE.4m.fd" \
    -drive if=pflash,format=raw,file=vm/vars.fd \
    -drive "file=$disk,if=none,id=disk,format=qcow2,discard=unmap,cache=writeback" \
    -device virtio-blk-pci,drive=disk,bootindex=0 \
    -device "virtio-vga-gl,xres=${resolution%x*},yres=${resolution#*x}" "${display[@]}" \
    -device virtio-keyboard-pci -device virtio-tablet-pci \
    -audiodev "$audio,id=sound" -device intel-hda -device hda-duplex,audiodev=sound \
    -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:2222-:22 \
    -device virtio-rng-pci \
    "${shares[@]}" \
    -qmp unix:vm/qmp.sock,server,nowait \
    -serial file:vm/serial.log
