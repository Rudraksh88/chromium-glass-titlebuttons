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

- **Brave with vertical tabs gets a GTK theme of its own.** Chromium centres the buttons in the top area that the browser hands it. Brave's vertical-tabs toolbar sits 2px below that centre, in both window states. Chrome and Brave with horizontal tabs are centred already, and GTK3 CSS can't tell browsers apart. `GTK_THEME` is the only per-process CSS knob, so `bin/brave-origin` (installed into `~/.local/bin`, which comes first in Plasma's `PATH`, so the stock `Exec=brave-origin` desktop entry picks it up) runs Brave with `themes/Breeze-Brave`. That theme is Breeze plus `padding-top: 4px` on Chromium's `headerbar.header-bar` node; real GtkHeaderBars only carry `.titlebar`. A theme loads below the 801 file that sets the buttons' margins, but nothing above it sets headerbar padding, and Chromium adds that padding to the space above the buttons before centring. Side effects: `GTK_THEME` pins the dark variant and is inherited by apps Brave starts (the theme is plain Breeze for those, with GTK4 included). Brave's compact mode (`brave.tabs.compact_horizontal_tabs`, in Local State) lifts the toolbar instead, leaving the buttons about 2px low. `bin/brave-origin` reads that flag at launch and uses `themes/Breeze-Brave-Compact`, which reuses `brave.css` but swaps the nudge for `padding-bottom: 4px`; Chromium counts that below the buttons, so it moves them up 2px. Restart Brave after toggling compact mode. If you switch Brave to horizontal tabs, remove the padding rules.

## Brave's colours, font and menus (`themes/Breeze-Brave`)

The same Brave-only theme (`gtk-3.0/brave.css`, imported by both variants) carries the GitHub Dark High Contrast (Mod) Chrome theme's colours and the KDE look. A Chrome Web Store theme would replace GTK mode, and with it the glass buttons. Chromium reads its colours from GTK style contexts rooted at a bare `window.background` node (`ui/gtk/gtk_color_mixers.cc`), so every rule goes through it. Real GTK3 windows carry `.csd` or `.popup`, and their menus sit in a `.popup` window.

What Brave takes from GTK, found with a probe theme (a loud colour per node):

| Surface | GTK node | Set to |
|---|---|---|
| Toolbar icons and text | `label` colour | `#f0f3f6` (theme `toolbar_button_icon`) |
| Accent: omnibox focus ring, buttons, selections | `treeview.view.cell:selected:focus` background | `#0069a8` |
| Text selection: text fields and web pages | `textview.view text selection` (focused / `:backdrop`) | `#0069a8` / `#1d4b68`, white text; Blink paints page selections at ~75% opacity |
| UI font | a bare `label`'s Pango font | weight 600 (KDE: GitLab Sans SemiBold 580; GTK3 only takes multiples of 100) |
| Menu background | `menu` background | Kvantum Rancho `#222222`, 86% opaque |
| Menu text, shortcuts, disabled | `menu menuitem label` / `accelerator` / `:disabled label` | 80%, 30%, 48% white (measured on native menus) |
| Menu highlight | `menu menuitem:hover`, painted by GTK | 10% white, 5px corners, inset 7px / 11px |
| Menu separators | `menu separator.horizontal`, painted by GTK | 19% white, inset 17px a side |

On Wayland, Chromium takes the accent from xdg-desktop-portal instead (`org.freedesktop.appearance accent-color`, feature `UsePortalAccentColor`). KDE's portal reports `(1, 1, 1)`, and Material's palette builder turns that white seed into teal. `bin/brave-origin` disables the feature. Chromium keeps only the last `--disable-features`, and `/usr/bin/brave-origin` puts `~/.config/brave-origin-flags.conf` ahead of our arguments, so the wrapper merges that file's last `--disable-features` list into its own.

Breeze outlines a hovered menu item with a 1px decoration-focus border (`#686b6f`). Chromium paints the item through GTK (`NativeThemeGtk::PaintMenuItemBackground`), border and all, so `brave.css` drops it. GTK's margins don't apply there; transparent side borders with `background-clip: padding-box` do the inset.

The menu is translucent like Rancho's. Better Blur DX force-blurs Brave's popups (they're not in its `WindowClasses` and `BlurNonMatching` is on), with the alpha mask following Chromium's rounded bubble. Rancho is only 38% opaque, but web pages are often white, so `brave.css` keeps 86%; tune it there.

Out of reach from GTK:
- **Toolbar, frame and omnibox backgrounds.** Brave sets them itself (`brave_color_mixer.cc`). With Darker on (`brave.darker_mode`, Settings → Appearance), they're near-black (toolbar `#101010`, omnibox `#000`). Darker also forces the toolbar icons to Brave's grey (`Neutral50`) in a post-processing mixer, overriding the `label` colour. With Darker off, the icons take `#f0f3f6`, but the toolbar is `#181818` and the omnibox `#202124`.
- **Menu geometry.** Brave sets an 8px corner radius and its own item padding and row height (`chromium_src/ui/views/controls/menu/menu_config.cc`). Kvantum's 15px radius and 27px rows can't be matched.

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
themes/Breeze-Brave/                  -> ~/.local/share/themes/   (Brave only)
    gtk-3.0/brave.css                 colours, font, menus, vertical-tabs nudge
themes/Breeze-Brave-Compact/          -> ~/.local/share/themes/   (Brave, compact mode)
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
test/harness.sh start brave         # Brave on Xvfb, fresh profile, GTK theme, 1.5x, dark
GTK_THEME_NAME=Breeze-Brave PREFS='{...}' test/harness.sh start brave
                                    # as bin/brave-origin runs it; PREFS e.g. brave.darker_mode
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
VTABS=1 BRAVE_THEME=Breeze-Brave-Compact test/wayland.sh run brave   # compact mode
test/wayland.sh shot r1; test/wayland.sh max; test/wayland.sh shot r2
test/harness.sh stop; test/wayland.sh down
```

`harness.sh sheet` should match `docs/contact-sheet.png` pixel for pixel, and the pre-warmed 2× sheet should match a cold 2× one (`magick compare -metric AE`). There's no window manager on the test display (kwin_x11 is broken on this system), so maximize does nothing in the browser there. The maximized states are covered by `sheet`.
