# chromium-glass-titlebuttons

macOS glass traffic lights for Chromium browsers (Brave, Chrome, Helium) on KDE when the browser uses the **"Use GTK"** theme. They match the KustomSierraBreeze decoration and the Ghostty / Obsidian buttons, and they have real hover, press and unfocused states.

| | |
|---|---|
| Before: KDE's generated buttons, identical in every state | ![before](docs/brave-before.png) |
| After, focused: idle, hover close, hover maximize, press maximize | ![focused](docs/brave-focused.png) |
| After, unfocused: idle, hover, press | ![unfocused](docs/brave-unfocused.png) |
| Helium spacing: before (12px after the group), after (16px), minimize hover | ![helium](docs/helium-spacing.png) |

`docs/contact-sheet.png` has all 36 states rendered through GTK3. Rows are restored/maximized × focused/unfocused. Columns are idle, hover and pressed for each button.

## Why it's built this way

- **KDE's images have no hover.** kde-gtk-config renders the KWin decoration offscreen into `~/.config/gtk-3.0/assets/*.svg`. It catches SBE's hover fade at `anim=0` (see the `SBEBTN ... hov=1 ... anim=0.0000` journal lines), so `*-hover.svg` and `*-active.svg` come out byte-identical to `*-normal.svg`.
- **`gtk.css` can't override them.** `libwindow-decorations-gtk-module.so` loads `window_decorations.css` at priority `GTK_STYLE_PROVIDER_PRIORITY_USER + 1` (801, `mov edx,0x321`). That is above `~/.config/gtk-3.0/gtk.css` (800). So `glass-titlebuttons.css` is `@import`-ed from the first line of `window_decorations.css`.
- **kded rewrites `window_decorations.css`** at every login and on every decoration or colour-scheme change. `systemd/glass-titlebuttons.path` watches the file and runs `inject.sh` to put the import back. This works for both in-place writes and rename-style writes.
- **Only Chromium is affected.** Chromium's GTK3 frame builds the CSS path `window.background.csd[.maximized] > headerbar.header-bar.titlebar > windowcontrols > button.titlebutton.{close,maximize,minimize}` (`ui/gtk/nav_button_provider_gtk.cc`). Real GTK3 headerbars have no `windowcontrols` node, so other GTK3 apps keep KDE's buttons.
- **Specificity.** KDE's rules come after the import in the same provider. Every selector therefore carries `headerbar.titlebar`, to match the class count of KDE's `.maximized .titlebar button.titlebutton.maximize`, plus extra elements to win the tie.
- **The glyph is a background layer.** Chromium's GTK3 path draws only the button's background and frame, then the theme icon tinted with the `image` node's `color`. The icon is hidden with `color: transparent`. The glyph is stacked over the dot as a second `background-image`. GTK3 layers can't carry their own opacity, so the 0.6 glyph opacity is baked into the SVGs.
- **`background-size: contain`.** Chromium shrinks the buttons when the tab strip is short. Its own `contain` fallback is applied at priority 800, so this file sets `contain` itself.
- **Every image is `-gtk-scaled(1x, 2x)`.** GTK3 rasterizes a `url()` image once, at the SVG's intrinsic size, and caches its scaled copy keyed by **logical** size only. With one shared image, a paint at 1× (a Wayland window painting before it learns the output scale) left a 16px copy that later 2× renders reused. The result was blocky buttons until a resize changed the button size; Helium hit this most often. With `-gtk-scaled`, each scale has its own image instance and cache, and each SVG is rasterized at exact size (16px in `1x/`, 32px in `2x/`). `harness.sh sheet out.png 2 1` reproduces the old failure by pre-warming at 1×: it must equal a cold 2× render.
- **The gap after the group comes from button width, not margin.** Chromium turns the last button's `margin-right` into exclusion padding, but the tab strip and Helium's toolbar raise that padding to their own minimum, so a small margin does nothing. Every layout does start after the union of the button bounds. So the minimize button gets a transparent `padding-right`, with its dot pinned by `background-position: left center`.

Chromium renders one image per state and crossfades idle to hover over about 150ms. It knows nothing about the button group, so a glyph shows on the hovered button only, not on all three like in the decoration. The CSS is GTK3 only; Brave and Chrome use GTK3 unless started with `--gtk-version=4`.

## Layout

```
gtk-3.0/glass-titlebuttons.css        -> ~/.config/gtk-3.0/
gtk-3.0/glass-titlebuttons/           -> ~/.config/gtk-3.0/glass-titlebuttons/
    1x/, 2x/                          same artwork rasterized at 16px / 32px:
      {red,yellow,green,inactive}-{idle,hover,pressed}.svg   glass dots
      glyph-{close,maximize,restore,minimize}-{dark,light}.svg
    build.py                          regenerates 1x/ and 2x/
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

- **Geometry** lives in the "Spacing" block of `glass-titlebuttons.css`. All values assume the button layout `close,maximize,minimize:` (`gtk-decoration-layout`).
  - Dot/button size: 16px.
  - Gap between dots: `margin-right: 3px` plus the 6px Chromium adds, giving 9px.
  - Window edge to first dot: `.close` `margin-left` 13px (10px maximized), plus Breeze's ~6px headerbar padding. That gives 19px (16px maximized), as in Ghostty.
  - Last dot to the toolbar/tabs: `.minimize` `padding-right: 4px` on top of what the browser adds. Measured at 16px in Helium (vertical tabs) and 23.3px to the first tab's favicon in Brave.
- **Artwork**: `gtk-3.0/glass-titlebuttons/build.py` runs Ghostty's `~/.config/ghostty/assets/glass/glassgen.py` (the "baked" flavour, since librsvg has no plus-lighter). It runs at device radius 12 (16px dot × 1.5 scale / 2) and rebuilds the glyphs from Ghostty's `*-glyph*.svg`. Run it, then `./install.sh`.

## Testing

Nothing here touches the live session. Everything runs on Xvfb `:99`, with copies of the live KDE files under `/tmp/glass-titlebuttons-test`.

```sh
test/harness.sh sheet out.png       # all 36 states via GTK3, same node path as Chromium
test/harness.sh sheet out.png 2 1   # 2x render after a 1x pre-warm (the pixelation case)
test/harness.sh start brave         # Brave on Xvfb, fresh profile, GTK theme, 1.5x
test/harness.sh start helium        # Helium, vertical-tabs layout
xdotool mousemove 700 716 click 1   # dismiss Brave Origin's onboarding dialog
test/states.sh run1                 # idle / hover / press montage
test/harness.sh stop
NOGLASS=1 test/harness.sh ...       # KDE's stock buttons, for comparison
```

`harness.sh sheet` should match `docs/contact-sheet.png` pixel for pixel, and the pre-warmed 2× sheet should match a cold 2× one (`magick compare -metric AE`). There's no window manager on the test display (kwin_x11 is broken on this system), so maximize does nothing in the browser there. The maximized states are covered by `sheet`.
