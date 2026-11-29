#!/bin/bash
# Screenshot idle / hover close / hover maximize / press maximize in the
# browser started by `harness.sh start`, stacked into one image.
# Coordinates are device pixels (1.5x); the defaults fit the restored window.
#
# usage: states.sh PREFIX [CLOSE_X MAX_X Y]
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
H=$HERE/harness.sh
O=${GLASS_TEST_DIR:-/tmp/glass-titlebuttons-test}/shots
export DISPLAY=:99
P=$1; CX=${2:-43}; MX=${3:-80}; Y=${4:-34}
CROP=200x64+0+2
AWAY="1300 700"

xdotool mousemove $AWAY; sleep 0.6; $H shot "$P-1idle" $CROP >/dev/null
xdotool mousemove $CX $Y; sleep 0.6; $H shot "$P-2hover-close" $CROP >/dev/null
xdotool mousemove $MX $Y; sleep 0.6; $H shot "$P-3hover-max" $CROP >/dev/null
xdotool mousedown 1; sleep 0.4; $H shot "$P-4press-max" $CROP >/dev/null
# Release away from the button so nothing gets clicked.
xdotool mousemove $AWAY; sleep 0.2; xdotool mouseup 1; sleep 0.4

magick "$O/$P-1idle.png" "$O/$P-2hover-close.png" "$O/$P-3hover-max.png" "$O/$P-4press-max.png" \
  -filter point -resize 300% -bordercolor '#ff00ff' -border 2 -append "$O/$P-states.png"
echo "$O/$P-states.png"
