#!/bin/sh
# Keep ../glass-titlebuttons.css imported at the top of KDE's
# window_decorations.css, the only GTK3 CSS that loads above gtk.css
# (kde-gtk-config's module adds it at priority USER+1).
#
# kded rewrites window_decorations.css at every login and whenever the
# decoration or colour scheme changes; glass-titlebuttons.path runs this after
# each rewrite. Browsers pick the change up on their next start.
#
# usage: inject.sh            add the import if it is missing
#        inject.sh --remove   take it out again
set -eu

file="${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0/window_decorations.css"
line='@import url("glass-titlebuttons.css");'

[ -f "$file" ] || exit 0

if [ "${1:-}" = "--remove" ]; then
    grep -qxF "$line" "$file" || exit 0
    tmp=$(mktemp "$file.XXXXXX")
    grep -vxF "$line" "$file" > "$tmp" || true
    mv "$tmp" "$file"
    exit 0
fi

# Already first line: nothing to do. This also stops the path unit from
# re-triggering itself, since the file is only replaced when it changes.
[ "$(head -n 1 "$file")" = "$line" ] && exit 0

tmp=$(mktemp "$file.XXXXXX")
{ printf '%s\n' "$line"; grep -vxF "$line" "$file" || true; } > "$tmp"
chmod 644 "$tmp"
mv "$tmp" "$file"
