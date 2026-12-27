#!/bin/bash
# Opens apps in the VM, the way the desktop itself would.   vm/dev/open.sh dolphin konsole ...
for app in "$@"; do
    "$(dirname "$0")/ssh.sh" "env XDG_RUNTIME_DIR=/run/user/1000 systemd-run --user --quiet --collect -p ExitType=cgroup $app"
    sleep .3
done
