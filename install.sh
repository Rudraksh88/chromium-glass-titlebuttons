#!/bin/sh
# Install (or update) the glass title buttons for Chromium browsers in
# "Use GTK" mode. Safe to re-run.
#   adds:  ~/.config/gtk-3.0/glass-titlebuttons.css
#          ~/.config/gtk-3.0/glass-titlebuttons/   (art.css, glyph SVGs, build.py, inject.sh)
#          ~/.config/systemd/user/glass-titlebuttons.{path,service}
#          ~/.local/share/themes/Breeze-Brave{,-Compact}/, ~/.local/bin/brave-origin
#            (Brave Origin only: theme colours, menus, font, vertical-tabs nudge)
#   edits: ~/.config/gtk-3.0/window_decorations.css (one @import line on top;
#          kded regenerates this file anyway)
# Undo with ./uninstall.sh.
set -eu
REPO=$(cd "$(dirname "$0")" && pwd)
G="${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0"
U="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"

mkdir -p "$G/glass-titlebuttons" "$U"
cp "$REPO/gtk-3.0/glass-titlebuttons.css" "$G/"
# Clear artwork from earlier layouts (flat dot SVGs, per-scale 1x/ 2x/).
rm -f "$G"/glass-titlebuttons/*.svg
rm -rf "$G/glass-titlebuttons/1x" "$G/glass-titlebuttons/2x"
cp "$REPO"/gtk-3.0/glass-titlebuttons/art.css "$REPO"/gtk-3.0/glass-titlebuttons/glyph-*.svg \
   "$REPO"/gtk-3.0/glass-titlebuttons/build.py \
   "$REPO"/gtk-3.0/glass-titlebuttons/inject.sh "$G/glass-titlebuttons/"
chmod +x "$G/glass-titlebuttons/inject.sh" "$G/glass-titlebuttons/build.py"
cp "$REPO"/systemd/glass-titlebuttons.path "$REPO"/systemd/glass-titlebuttons.service "$U/"

# Brave with vertical tabs: GTK theme + launcher that nudges the buttons down
# 2px (see README). Skipped without Brave Origin, or if ~/.local/bin already
# has a brave-origin that isn't ours.
B="$HOME/.local/bin/brave-origin"
if [ -x /usr/bin/brave-origin ]; then
    if [ ! -e "$B" ] || grep -q chromium-glass-titlebuttons "$B"; then
        T="${XDG_DATA_HOME:-$HOME/.local/share}/themes"
        mkdir -p "$T" "$HOME/.local/bin"
        rm -rf "$T/Breeze-Brave" "$T/Breeze-Brave-Compact" "$T/Breeze-BraveVTabs"
        cp -r "$REPO/themes/Breeze-Brave" "$REPO/themes/Breeze-Brave-Compact" "$T/"
        cp "$REPO/bin/brave-origin" "$B"
        chmod +x "$B"
        echo "Brave launcher: $B (GTK_THEME=Breeze-Brave or Breeze-Brave-Compact)"
    else
        echo "Skipped Brave launcher: $B exists and isn't ours."
    fi
fi

systemctl --user daemon-reload
systemctl --user enable --now glass-titlebuttons.path glass-titlebuttons.service
sleep 1
echo "first line of window_decorations.css: $(head -n 1 "$G/window_decorations.css")"
echo "path unit: $(systemctl --user is-active glass-titlebuttons.path)"
echo "Quit Brave/Chrome completely and start them again to load the new buttons."
