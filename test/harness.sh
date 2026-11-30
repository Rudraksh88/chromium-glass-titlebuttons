#!/bin/bash
# Throwaway Xvfb display to check the buttons without touching the live
# session. Uses this repo's CSS/artwork plus the live KDE files from
# ~/.config/gtk-3.0 (colors, KDE's generated decoration CSS and assets).
#
# usage: harness.sh sheet OUT.png [SCALE [PREWARM]]  all 36 states via GTK3
#                                          (test/gtkrender.py), no browser
#        harness.sh start [brave|chrome|helium]  browser on Xvfb :99, fresh profile,
#                                          GTK theme, 1.5x scale
#        harness.sh shot NAME [WxH+X+Y]    screenshot into $T/shots
#        harness.sh stop
#   NOGLASS=1        KDE's stock buttons instead (the "before" state)
#   GLASS_TEST_DIR   work dir (default /tmp/glass-titlebuttons-test)
#   PREFS            Preferences JSON for the fresh profile
#   GTK_THEME_NAME   run the browser with GTK_THEME=<name>:dark from themes/
#
# Brave Origin shows an onboarding dialog on a fresh profile; with the
# default geometry, `xdotool mousemove 700 716 click 1` dismisses it.
# No window manager runs (kwin_x11 is broken here), so maximize does nothing
# in the browser; use `sheet` for the maximized states.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(dirname "$HERE")
T=${GLASS_TEST_DIR:-/tmp/glass-titlebuttons-test}
G=$HOME/.config/gtk-3.0
D=:99
export DISPLAY=$D
IMPORT='@import url("glass-titlebuttons.css");'
DEFAULT_PREFS='{"extensions":{"theme":{"system_theme":1}},"browser":{"custom_chrome_frame":true}}'
# Helium's vertical-tabs layout (toolbar shares the row with the buttons):
HELIUM_PREFS='{"extensions":{"theme":{"system_theme":1}},"browser":{"custom_chrome_frame":true},"helium":{"browser":{"layout":2}}}'

setup_xdg() {
  rm -rf "$T/xdg"
  mkdir -p "$T/xdg/gtk-3.0" "$T/cache" "$T/shots"
  cp -r "$G"/{colors.css,gtk.css,assets} "$T/xdg/gtk-3.0/"
  # The live file may already carry the import; start from KDE's own.
  grep -vxF "$IMPORT" "$G/window_decorations.css" > "$T/xdg/gtk-3.0/window_decorations.css"
  if [ -z "${NOGLASS:-}" ]; then
    cp "$REPO/gtk-3.0/glass-titlebuttons.css" "$T/xdg/gtk-3.0/"
    cp -r "$REPO/gtk-3.0/glass-titlebuttons" "$T/xdg/gtk-3.0/"
    XDG_CONFIG_HOME="$T/xdg" "$REPO/gtk-3.0/glass-titlebuttons/inject.sh"
  fi
  # Only KDE's decoration module: appmenu and friends crash Chromium on X11.
  sed 's/^gtk-modules=.*/gtk-modules=window-decorations-gtk-module/' \
    "$G/settings.ini" > "$T/xdg/gtk-3.0/settings.ini"
}

start_x() {
  pgrep -f "Xvfb $D" >/dev/null && return
  Xvfb $D -screen 0 1400x800x24 -nolisten tcp >"$T/xvfb.log" 2>&1 &
  sleep 1
}

case "${1:-}" in
sheet)
  setup_xdg
  start_x
  # GTK_MODULES: python doesn't pick the module up from settings.ini, and
  # it's the module that puts window_decorations.css at priority 801.
  env -i PATH=/usr/bin HOME="$HOME" DISPLAY=$D XDG_CONFIG_HOME="$T/xdg" \
    GTK_MODULES=window-decorations-gtk-module \
    python3 "$HERE/gtkrender.py" "${2:-$T/shots/sheet.png}" "${@:3}" 2>&1 | grep -v "no size field"
  ;;
start)
  browser=${2:-brave}
  [ $# -ge 2 ] && shift 2 || shift $#
  case $browser in
    brave)  BIN=/opt/brave-origin-bin/brave ;;
    chrome) BIN=/opt/google/chrome/chrome ;;
    helium) BIN=/opt/helium-browser-bin/helium; PREFS=${PREFS:-$HELIUM_PREFS} ;;
    *)      BIN=$browser ;;
  esac
  "$0" stop >/dev/null 2>&1
  setup_xdg
  rm -rf "$T/profile"
  mkdir -p "$T/profile/Default"
  echo "${PREFS:-$DEFAULT_PREFS}" > "$T/profile/Default/Preferences"
  touch "$T/profile/First Run"
  start_x
  # GTK_THEME_NAME=<theme>: run like bin/brave-origin, with themes from this
  # repo (plus any in $T/data/themes) instead of the installed ones.
  EXTRA_ENV=
  if [ -n "${GTK_THEME_NAME:-}" ]; then
    [ -L "$T/data/themes" ] && rm "$T/data/themes"
    mkdir -p "$T/data/themes"
    ln -sfn "$HOME/.local/share/icons" "$T/data/icons"
    for th in "$REPO"/themes/*; do ln -sfn "$th" "$T/data/themes/"; done
    EXTRA_ENV="GTK_THEME=$GTK_THEME_NAME:dark XDG_DATA_HOME=$T/data"
  fi
  # shellcheck disable=SC2086
  setsid env -i PATH=/usr/bin HOME="$HOME" DISPLAY=$D LANG=en_US.UTF-8 \
    XDG_CONFIG_HOME="$T/xdg" XDG_CACHE_HOME="$T/cache" $EXTRA_ENV \
    dbus-run-session -- "$BIN" --user-data-dir="$T/profile" --no-first-run \
      --no-default-browser-check --ozone-platform=x11 --password-store=basic \
      --force-device-scale-factor=1.5 --disable-gpu --window-position=0,0 \
      --window-size=900,500 --force-dark-mode --enable-features=WebUIDarkMode \
      "$@" about:blank >"$T/browser.log" 2>&1 &
  sleep 7
  xdotool search --onlyvisible --class 'brave|chrom|helium' | head -1
  ;;
shot)
  import -window root ${3:+-crop $3} "$T/shots/$2.png"
  echo "$T/shots/$2.png"
  ;;
stop)
  pkill -f "user-data-dir=$T/profile"
  pkill -f "Xvfb $D"
  sleep 1
  ;;
*)
  sed -n '6,15p' "$0"
  exit 1
  ;;
esac
