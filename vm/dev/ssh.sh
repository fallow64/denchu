#!/bin/bash
# Runs a command in the VM as lain, or opens a shell there.   vm/dev/ssh.sh [COMMAND]
# Only works with an image that was built with DEV=1.
key=$(dirname "$(readlink -f "$0")")/../../build/vmkey
exec ssh -q -i "$key" -p 2222 -o ConnectTimeout=5 \
    -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
    lain@127.0.0.1 "$@"
