#!/bin/bash
# Puts windows in the VM exactly where a screenshot wants them. The last one gets the focus.
#
#   vm/dev/place.sh NAME=X,Y,WIDTH,HEIGHT ...      NAME is a part of the window's class; NAME#1 is the second such window
set -euo pipefail
here=$(dirname "$0")

places=
for argument in "$@"; do
    window=${argument%%=*}
    name=${window%#*}
    nth=0
    [ "$window" = "$name" ] || nth=${window#*#}
    IFS=, read -r x y width height <<< "${argument#*=}"
    places+="{ name: '$name', nth: $nth, x: $x, y: $y, width: $width, height: $height }, "
done
{ echo "const PLACES = [$places];"; cat "$here/place.js"; } | "$here/ssh.sh" 'cat > /tmp/place.js'

"$here/sess.sh" '
    scripting="gdbus call --session -d org.kde.KWin -o /Scripting -m org.kde.kwin.Scripting"
    name=place$RANDOM
    id=$($scripting.loadScript /tmp/place.js $name | tr -dc 0-9)
    gdbus call --session -d org.kde.KWin -o /Scripting/Script$id -m org.kde.kwin.Script.run
    sleep .3
    $scripting.unloadScript $name
' > /dev/null
