# chromium-glass-titlebuttons

macOS glass traffic lights for Chromium browsers (Brave, Chrome) on KDE when the browser uses the **"Use GTK"** theme. They match the KustomSierraBreeze decoration and the Ghostty / Obsidian buttons, and they have real hover, press and unfocused states.

| | |
|---|---|
| Before: KDE's generated buttons, identical in every state | ![before](docs/brave-before.png) |
| After, focused: idle, hover close, hover maximize, press maximize | ![focused](docs/brave-focused.png) |
| After, unfocused: idle, hover, press | ![unfocused](docs/brave-unfocused.png) |
| Helium spacing: before (12px after the group), after (16px), minimize hover | ![helium](docs/helium-spacing.png) |
| Brave vertical tabs, Wayland: before (2px high), after (centred on toolbar and omnibox) | ![brave vtabs](docs/brave-vtabs-centering.png) |

`docs/contact-sheet.png` has all 36 states rendered through GTK3. Rows are restored/maximized × focused/unfocused. Columns are idle, hover and pressed for each button.

## Why it's built this way

- **KDE's images have no hover.** kde-gtk-config renders the KWin decoration offscreen into `~/.config/gtk-3.0/assets/*.svg`. It catches SBE's hover fade at `anim=0` (see the `SBEBTN ... hov=1 ... anim=0.0000` journal lines), so `*-hover.svg` and `*-active.svg` come out byte-identical to `*-normal.svg`.
- **`gtk.css` can't override them.** `libwindow-decorations-gtk-module.so` loads `window_decorations.css` at priority `GTK_STYLE_PROVIDER_PRIORITY_USER + 1` (801, `mov edx,0x321`). That is above `~/.config/gtk-3.0/gtk.css` (800). So `glass-titlebuttons.css` is `@import`-ed from the first line of `window_decorations.css`.
- **kded rewrites `window_decorations.css`** at every login and on every decoration or colour-scheme change. `systemd/glass-titlebuttons.path` watches the file and runs `inject.sh` to put the import back. This works for both in-place writes and rename-style writes.
- **Only Chromium is affected.** Chromium's GTK3 frame builds the CSS path `window.background.csd[.maximized] > headerbar.header-bar.titlebar > windowcontrols > button.titlebutton.{close,maximize,minimize}` (`ui/gtk/nav_button_provider_gtk.cc`). Real GTK3 headerbars have no `windowcontrols` node, so other GTK3 apps keep KDE's buttons.
- **Specificity.** KDE's rules come after the import in the same provider. Every selector therefore carries `headerbar.titlebar`, to match the class count of KDE's `.maximized .titlebar button.titlebutton.maximize`, plus extra elements to win the tie.
- **The glyph is a background layer.** Chromium's GTK3 path draws only the button's background and frame, then the theme icon tinted with the `image` node's `color`. The icon is hidden with `color: transparent`. The glyph is stacked over the dot as a second `background-image`. GTK3 layers can't carry their own opacity, so the 0.6 glyph opacity is baked into the SVGs.
- **`background-size: contain`.** Chromium shrinks the buttons when the tab strip is short. Its own `contain` fallback is applied at priority 800, so this file sets `contain` itself.
- **The dots are CSS gradients, not images.** GTK3 rasterizes a `url()` image once, at the SVG's intrinsic size. Brave and Chrome (158) render the buttons at 2× for a 1.5× screen but never set the GTK context's scale, so GTK sees every image at 1×. In screenshots, that path matches a 16px image stretched to 32px (MSE 10.7, against 175 for a true 2× image). The scaled copy is also cached by **logical** size only, so a 1× paint at startup left blocky buttons until a resize. glassgen's dots are five full-size circles, each filled with one linear or radial gradient. `build.py` turns each circle into a CSS gradient layer in `art.css`, and `border-radius` plus `background-clip: content-box` clips them to the circle. GTK draws gradients as vectors at the real device scale, with no cache. Against librsvg's render of the same SVG at 32px, the MSE is 0.6–2.4. Only the glyphs remain images, at 32px; Chromium renders hover/pressed images only on hover, after the window knows its scale.
- **GTK 3.24's radial gradients misplace stops.** `gtkcssimageradial.c` puts each explicit stop at the previous stop's position plus its own (`step = pos / (i - last)`; the linear code has `(pos - offset)`), so the glass rims vanished. `build.py` emits offsets that GTK accumulates back to the intended ones (`p0 = w0`, `pk = wk - p(k-1)`). If a GTK3 release ever fixes that line, the rims will come out wrong; rebuild without `gtk3_radial_offsets`.
- **The gap after the group comes from button width, not margin.** Chromium turns the last button's `margin-right` into exclusion padding, but the tab strip and Helium's toolbar raise that padding to their own minimum, so a small margin does nothing. Every layout does start after the union of the button bounds. So the minimize button gets a transparent `padding-right`. Its backgrounds sit in the 16px content box, and its right corners get 12px horizontal radii, so that after the 4px padding the clip is still a circle.

- **Brave with vertical tabs gets a GTK theme of its own.** Chromium centres the buttons in the top area that the browser hands it. Brave's vertical-tabs toolbar sits 2px below that centre, in both window states. Chrome and Brave with horizontal tabs are centred already, and GTK3 CSS can't tell browsers apart. `GTK_THEME` is the only per-process CSS knob, so `bin/brave-origin` (installed into `~/.local/bin`, which comes first in Plasma's `PATH`, so the stock `Exec=brave-origin` desktop entry picks it up) runs Brave with `themes/Breeze-BraveVTabs`. That theme is Breeze plus `padding-top: 4px` on Chromium's `headerbar.header-bar` node; real GtkHeaderBars only carry `.titlebar`. A theme loads below the 801 file that sets the buttons' margins, but nothing above it sets headerbar padding, and Chromium adds that padding to the space above the buttons before centring. Side effects: `GTK_THEME` pins the dark variant and is inherited by apps Brave starts (the theme is plain Breeze for those, with GTK4 included). If you switch Brave to horizontal tabs, delete `~/.local/bin/brave-origin`.

Chromium renders one image per state and crossfades idle to hover over about 150ms. It knows nothing about the button group, so a glyph shows on the hovered button only, not on all three like in the decoration. The CSS is GTK3 only; Brave and Chrome use GTK3 unless started with `--gtk-version=4`.

## Layout

```
gtk-3.0/glass-titlebuttons.css        -> ~/.config/gtk-3.0/
gtk-3.0/glass-titlebuttons/           -> ~/.config/gtk-3.0/glass-titlebuttons/
    art.css                           generated: every state's dot as gradient layers
    glyph-{close,maximize,restore,minimize}-{dark,light}.svg   32px glyphs
    build.py                          regenerates art.css and the glyphs
    inject.sh                         adds/removes the @import
systemd/glass-titlebuttons.{path,service}  -> ~/.config/systemd/user/
themes/Breeze-BraveVTabs/             -> ~/.local/share/themes/   (Brave only)
bin/brave-origin                      -> ~/.local/bin/            (Brave only)
test/                                 Xvfb harness, nested Wayland, GTK3 renderer
docs/                                 screenshots
```

## Install / uninstall

```sh
./install.sh      # copies files, enables the path unit, injects the import,
                  # adds the Brave launcher if Brave Origin is installed
./uninstall.sh    # disables the unit, removes the import and the files
```

Quit the browser completely and start it again after either one. GTK3 doesn't reload CSS while it runs, and Brave only picks up `GTK_THEME` when it's started through the launcher.

## Tuning

- **Geometry** lives in the "Spacing" block of `glass-titlebuttons.css`. All values assume the button layout `close,maximize,minimize:` (`gtk-decoration-layout`).
  - Dot/button size: 16px.
  - Gap between dots: `margin-right: 3px` plus the 6px Chromium adds, giving 9px.
  - Window edge to first dot: `.close` `margin-left` 13px (10px maximized), plus Breeze's ~6px headerbar padding. That gives 19px (16px maximized), as in Ghostty.
  - Last dot to the toolbar/tabs: `.minimize` `padding-right: 4px` on top of what the browser adds. Measured at 16px in Helium (vertical tabs) and 23.3px to the first tab's favicon in Brave.
- **Artwork**: `gtk-3.0/glass-titlebuttons/build.py` runs Ghostty's `~/.config/ghostty/assets/glass/glassgen.py` (the "baked" flavour, since librsvg has no plus-lighter). It runs at device radius 12 (16px dot × 1.5 scale / 2), converts the dots into `art.css` gradients, and rebuilds the glyphs from Ghostty's `*-glyph*.svg`. Run it, then `./install.sh`.

## Testing

Nothing here touches the live session. Everything runs on Xvfb `:99`, with copies of the live KDE files under `/tmp/glass-titlebuttons-test`.

```sh
test/harness.sh sheet out.png       # all 36 states via GTK3 at 2x, as Brave/Chrome draw them
test/harness.sh sheet out.png 2 1   # same after a 1x pre-warm of the idle buttons (startup)
test/harness.sh start brave         # Brave on Xvfb, fresh profile, GTK theme, 1.5x
test/harness.sh start helium        # Helium, vertical-tabs layout
xdotool mousemove 700 716 click 1   # dismiss Brave Origin's onboarding dialog
test/states.sh run1                 # idle / hover / press montage
test/harness.sh stop
NOGLASS=1 test/harness.sh ...       # KDE's stock buttons, for comparison
```

`test/wayland.sh` runs the browsers on a nested headless `kwin_wayland --virtual` at 1.5×. That gives real Wayland frame insets and a working maximize, which the X11 harness lacks. It copies your dconf, since GTK3 on Wayland reads the theme and button layout from GSettings, not `settings.ini`. Run `harness.sh start brave` first and dismiss the onboarding, so the profile exists; the X11 harness also reads the vertical offset about 1.7px too high.

```sh
test/wayland.sh up
VTABS=1 test/wayland.sh run brave     # as bin/brave-origin launches it
test/wayland.sh shot r1; test/wayland.sh max; test/wayland.sh shot r2
test/harness.sh stop; test/wayland.sh down
```

`harness.sh sheet` should match `docs/contact-sheet.png` pixel for pixel, and the pre-warmed 2× sheet should match a cold 2× one (`magick compare -metric AE`). There's no window manager on the test display (kwin_x11 is broken on this system), so maximize does nothing in the browser there. The maximized states are covered by `sheet`.
