#!/bin/bash
# Restarts the VM's desktop session and logs in again.   vm/dev/relog.sh [COMMAND]   runs a command in the new session
cd "$(dirname "$0")/../.."

wait_for() {
    for attempt in $(seq 60); do
        vm/dev/ssh.sh "pgrep $1" >/dev/null && return
        sleep .3
    done
}

vm/dev/ssh.sh 'sudo systemctl restart sddm'
wait_for sddm-greeter
python3 vm/dev/ctl.py sleep 2 type lain key ret
wait_for '-x plasmashell'
[ -z "${1:-}" ] || vm/dev/sess.sh "$1"
