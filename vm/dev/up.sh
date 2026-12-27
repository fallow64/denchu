#!/bin/bash
# Starts the VM without a window, and waits until vm/dev/ssh.sh works.
cd "$(dirname "$0")/../.."
./denchu.sh headless > build/qemu.log 2>&1 &
for attempt in $(seq 80); do
    vm/dev/ssh.sh true 2>/dev/null && exit 0
    sleep .5
done
cat build/qemu.log
exit 1
