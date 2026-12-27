#!/bin/bash
# Installs the desktop in the running VM, without restarting it. For development: needs an image built with DEV=1.
#
#   vm/dev/deploy.sh           install
#   vm/dev/deploy.sh --fresh   also put the user's settings back to the defaults
set -euo pipefail
cd "$(dirname "$0")/../.."

ssh_command="ssh -q -i build/vmkey -p 2222 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null"
rsync -a --delete -e "$ssh_command" desktop theme dotfiles install lain@127.0.0.1:denchu/
vm/dev/ssh.sh 'sudo ~/denchu/install/install.sh'
if [ "${1:-}" = --fresh ]; then
    vm/dev/ssh.sh 'bash /usr/lib/denchu/user-setup.sh'
fi
