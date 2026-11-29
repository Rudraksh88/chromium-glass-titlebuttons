# chromium-glass-titlebuttons

macOS glass traffic lights for Chromium browsers (Brave, Chrome, Helium) on KDE when the browser uses the **"Use GTK"** theme. They match the KustomSierraBreeze decoration and the Ghostty / Obsidian buttons, and they have real hover, press and unfocused states.

| | |
|---|---|
| Before: KDE's generated buttons, identical in every state | ![before](docs/brave-before.png) |
| After, focused: idle, hover close, hover maximize, press maximize | ![focused](docs/brave-focused.png) |
| After, unfocused: idle, hover, press | ![unfocused](docs/brave-unfocused.png) |

`docs/contact-sheet.png` has all 36 states rendered through GTK3. Rows are restored/maximized × focused/unfocused. Columns are idle, hover and pressed for each button.

## Why it's built this way

- **KDE's images have no hover.** kde-gtk-config renders the KWin decoration offscreen into `~/.config/gtk-3.0/assets/*.svg`. It catches SBE's hover fade at `anim=0` (see the `SBEBTN ... hov=1 ... anim=0.0000` journal lines), so `*-hover.svg` and `*-active.svg` come out byte-identical to `*-normal.svg`.
- **`gtk.css` can't override them.** `libwindow-decorations-gtk-module.so` loads `window_decorations.css` at priority `GTK_STYLE_PROVIDER_PRIORITY_USER + 1` (801, `mov edx,0x321`). That is above `~/.config/gtk-3.0/gtk.css` (800). So `glass-titlebuttons.css` is `@import`-ed from the first line of `window_decorations.css`.
- **kded rewrites `window_decorations.css`** at every login and on every decoration or colour-scheme change. `systemd/glass-titlebuttons.path` watches the file and runs `inject.sh` to put the import back. This works for both in-place writes and rename-style writes.
- **Only Chromium is affected.** Chromium's GTK3 frame builds the CSS path `window.background.csd[.maximized] > headerbar.header-bar.titlebar > windowcontrols > button.titlebutton.{close,maximize,minimize}` (`ui/gtk/nav_button_provider_gtk.cc`). Real GTK3 headerbars have no `windowcontrols` node, so other GTK3 apps keep KDE's buttons.
- **Specificity.** KDE's rules come after the import in the same provider. Every selector therefore carries `headerbar.titlebar`, to match the class count of KDE's `.maximized .titlebar button.titlebutton.maximize`, plus extra elements to win the tie.
- **The glyph is a background layer.** Chromium's GTK3 path draws only the button's background and frame, then the theme icon tinted with the `image` node's `color`. The icon is hidden with `color: transparent`. The glyph is stacked over the dot as a second `background-image`. GTK3 layers can't carry their own opacity, so the 0.6 glyph opacity is baked into the SVGs.
- **`background-size: contain`.** Chromium shrinks the buttons when the tab strip is short. Its own `contain` fallback is applied at priority 800, so this file sets `contain` itself.

Chromium renders one image per state and crossfades idle to hover over about 150ms. It knows nothing about the button group, so a glyph shows on the hovered button only, not on all three like in the decoration. The CSS is GTK3 only; Brave and Chrome use GTK3 unless started with `--gtk-version=4`.

## Layout

```
gtk-3.0/glass-titlebuttons.css        -> ~/.config/gtk-3.0/
gtk-3.0/glass-titlebuttons/           -> ~/.config/gtk-3.0/glass-titlebuttons/
    {red,yellow,green,inactive}-{idle,hover,pressed}.svg   glass dots
    glyph-{close,maximize,restore,minimize}-{dark,light}.svg
    build.py                          regenerates the SVGs
    inject.sh                         adds/removes the @import
systemd/glass-titlebuttons.{path,service}  -> ~/.config/systemd/user/
test/                                 Xvfb harness, GTK3 renderer
docs/                                 screenshots
```

## Install / uninstall

```sh
./install.sh      # copies files, enables the path unit, injects the import
./uninstall.sh    # disables the unit, removes the import and the files
```

Restart the browser after either one. GTK3 doesn't reload CSS while it runs.

## Tuning

- **Geometry** lives in `glass-titlebuttons.css`: dot/button size (16px), gap (`margin-right: 3px`, plus the 6px Chromium adds between buttons, giving a 9px gap), and window edge to first dot (`margin-left` on `.close`: 15px restored, 12px maximized). The edge margin assumes the button layout is `close,maximize,minimize:` (`gtk-decoration-layout`).
- **Artwork**: `gtk-3.0/glass-titlebuttons/build.py` runs Ghostty's `~/.config/ghostty/assets/glass/glassgen.py` (the "baked" flavour, since librsvg has no plus-lighter). It runs at device radius 12 (16px dot × 1.5 scale / 2) and rebuilds the glyphs from Ghostty's `*-glyph*.svg`. Run it, then `./install.sh`.

## Testing

Nothing here touches the live session. Everything runs on Xvfb `:99`, with copies of the live KDE files under `/tmp/glass-titlebuttons-test`.

```sh
test/harness.sh sheet out.png       # all 36 states via GTK3, same node path as Chromium
test/harness.sh start brave         # Brave on Xvfb, fresh profile, GTK theme, 1.5x
xdotool mousemove 700 716 click 1   # dismiss Brave Origin's onboarding dialog
test/states.sh run1                 # idle / hover / press montage
test/harness.sh stop
NOGLASS=1 test/harness.sh ...       # KDE's stock buttons, for comparison
```

`harness.sh sheet` should match `docs/contact-sheet.png` pixel for pixel (`magick compare -metric AE`). There's no window manager on the test display (kwin_x11 is broken on this system), so maximize does nothing in the browser there. The maximized states are covered by `sheet`.
