#!/bin/bash
# Nested headless KWin Wayland session, for what the X11 harness gets wrong:
# real Wayland frame insets, maximize, and the vertical button alignment.
# Shares harness.sh's work dir and GTK config, so run `harness.sh start ...`
# once first (it builds $T/xdg and a profile past Brave's onboarding).
#
# usage: wayland.sh up                       start kwin_wayland --virtual (1.5x)
#        wayland.sh run [brave|chrome] [flags...]   browser on it ($PROFILE or $T/profile)
#        wayland.sh shot NAME                screenshot into $T/shots
#        wayland.sh max | restore            (un)maximize the active window
#        wayland.sh down
#   BROWSER_ENV="K=V ..."   extra environment for the browser
#   VTABS=1                 use themes/Breeze-Brave (or $BRAVE_THEME), as bin/brave-origin does
set -u
T=${GLASS_TEST_DIR:-/tmp/glass-titlebuttons-test}
REPO=$(cd "$(dirname "$0")/.." && pwd)
SOCK=glass-wl
RUN=$T/run

nested() {
  env -i PATH=/usr/bin HOME="$HOME" LANG=en_US.UTF-8 XDG_RUNTIME_DIR="$RUN" \
    WAYLAND_DISPLAY=$SOCK DBUS_SESSION_BUS_ADDRESS="$(cat "$RUN/bus")" "$@"
}

kwin_script() {
  printf '%s\n' "$1" > "$RUN/script.js"
  local id
  id=$(nested gdbus call --session --dest org.kde.KWin --object-path /Scripting \
    --method org.kde.kwin.Scripting.loadScript "$RUN/script.js" "glass-$$" | tr -dc '0-9')
  nested gdbus call --session --dest org.kde.KWin --object-path "/Scripting/Script$id" \
    --method org.kde.kwin.Script.run >/dev/null
  sleep 0.3
  nested gdbus call --session --dest org.kde.KWin --object-path /Scripting \
    --method org.kde.kwin.Scripting.unloadScript "glass-$$" >/dev/null
}

case "${1:-}" in
up)
  "$0" down >/dev/null 2>&1
  sleep 1
  mkdir -p "$RUN" "$T/kxdg" "$T/shots"
  chmod 700 "$RUN"
  env -i PATH=/usr/bin HOME="$HOME" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$T/kxdg" \
    KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 QT_QPA_PLATFORM=offscreen \
    setsid dbus-run-session -- bash -c "echo \$DBUS_SESSION_BUS_ADDRESS > '$RUN/bus'; \
      exec kwin_wayland --virtual --width 1400 --height 900 --scale 1.5 --socket $SOCK \
      --no-lockscreen --no-global-shortcuts" >"$T/kwinwl.log" 2>&1 &
  sleep 4
  ;;
run)
  # GTK3 on Wayland reads theme and button layout from GSettings, not
  # settings.ini: give the browser a copy of the real dconf db, and load
  # KDE's decoration module explicitly.
  mkdir -p "$T/xdg/dconf" "$T/data"
  cp "$HOME/.config/dconf/user" "$T/xdg/dconf/user"
  # VTABS=1: run like bin/brave-origin, with the repo's Breeze-Brave.
  if [ -n "${VTABS:-}" ]; then
    [ -L "$T/data/themes" ] && rm "$T/data/themes"
    mkdir -p "$T/data/themes"
    for th in "$REPO"/themes/*; do ln -sfn "$th" "$T/data/themes/"; done
    ln -sfn "$HOME/.local/share/icons" "$T/data/icons"
    BROWSER_ENV="${BROWSER_ENV:-} GTK_THEME=${BRAVE_THEME:-Breeze-Brave}:dark XDG_DATA_HOME=$T/data"
  fi
  case ${2:-brave} in
    brave)  BIN=/opt/brave-origin-bin/brave ;;
    chrome) BIN=/opt/google/chrome/chrome ;;
    *)      BIN=$2 ;;
  esac
  [ $# -ge 2 ] && shift 2 || shift $#
  # shellcheck disable=SC2086
  nested XDG_CONFIG_HOME="$T/xdg" XDG_CACHE_HOME="$T/cache" \
    GTK_MODULES=window-decorations-gtk-module ${BROWSER_ENV:-} setsid "$BIN" \
    --user-data-dir="${PROFILE:-$T/profile}" --no-first-run --no-default-browser-check \
    --ozone-platform=wayland --password-store=basic --disable-gpu \
    --window-size=900,500 "$@" about:blank >"$T/wl-browser.log" 2>&1 &
  sleep 7
  ;;
shot)
  nested QT_QPA_PLATFORM=wayland XDG_CONFIG_HOME="$T/kxdg" \
    timeout 20 spectacle -b -n -f -o "$T/shots/$2.png" >/dev/null 2>&1
  echo "$T/shots/$2.png"
  ;;
max)     kwin_script 'workspace.activeWindow.setMaximize(true, true);' ;;
restore) kwin_script 'workspace.activeWindow.setMaximize(false, false);' ;;
down)
  pkill -f "kwin_wayland --virtual --width 1400 --height 900 --scale 1.5 --socket $SOCK"
  ;;
*)
  sed -n '7,12p' "$0"
  exit 1
  ;;
esac
