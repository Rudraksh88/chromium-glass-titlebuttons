#!/bin/sh
# Remove everything install.sh added and take the @import back out of
# window_decorations.css. Browsers go back to KDE's buttons on next start.
set -eu
G="${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0"
U="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"

systemctl --user disable --now glass-titlebuttons.path glass-titlebuttons.service 2>/dev/null || true
if [ -x "$G/glass-titlebuttons/inject.sh" ]; then
    "$G/glass-titlebuttons/inject.sh" --remove
fi
rm -f "$G/glass-titlebuttons.css" "$U/glass-titlebuttons.path" "$U/glass-titlebuttons.service"
rm -rf "$G/glass-titlebuttons"
B="$HOME/.local/bin/brave-origin"
if [ -f "$B" ] && grep -q chromium-glass-titlebuttons "$B"; then
    rm -f "$B"
fi
rm -rf "${XDG_DATA_HOME:-$HOME/.local/share}/themes/Breeze-Brave" \
       "${XDG_DATA_HOME:-$HOME/.local/share}/themes/Breeze-Brave-Compact" \
       "${XDG_DATA_HOME:-$HOME/.local/share}/themes/Breeze-BraveVTabs"
systemctl --user daemon-reload
echo "Removed. Restart Brave/Chrome to get KDE's buttons back."
