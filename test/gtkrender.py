#!/usr/bin/env python3
"""Render Chromium's GTK3 caption buttons the way nav_button_provider_gtk.cc
does (same CSS node path and state flags, gtk_render_background/frame), for
every window state, into one contact sheet.

rows: restored/maximized x focused/backdrop; cols: per button idle/hover/pressed
usage: gtkrender.py OUT.png [SCALE] [PREWARM_SCALE]

PREWARM_SCALE paints the idle buttons once at that scale first, in the same
process, the way a Wayland window paints at 1x before it learns the output
scale (hover/pressed images are only rendered on hover). GTK3 caches each
url() image's scaled copy by logical size only, so an idle image would come
out blocky in the real render; the gradient dots must not.
CONTEXT_SCALE=1 also sets the style context's scale, which Brave/Chrome
158 don't do.
"""
import os
import sys
import gi
gi.require_version('Gtk', '3.0')
from gi.repository import Gtk  # noqa: E402
import cairo  # noqa: E402

SCALE = int(sys.argv[2]) if len(sys.argv) > 2 else 2
PREWARM = int(sys.argv[3]) if len(sys.argv) > 3 else 0
CONTEXT_SCALE = os.environ.get('CONTEXT_SCALE') == '1'

CELL = 24  # logical px per cell


def node(parent_path, name, classes):
    path = parent_path.copy() if parent_path else Gtk.WidgetPath()
    i = path.append_type(Gtk.Widget)
    path.iter_set_object_name(i, name)
    for c in classes:
        path.iter_add_class(i, c)
    return path


def button_context(btn, maximized, active, state, scale):
    win = ['background', 'csd'] + (['maximized'] if maximized else [])
    p = node(None, 'window', win)
    p = node(p, 'headerbar', ['header-bar', 'titlebar'])
    p = node(p, 'windowcontrols', [])
    p = node(p, 'button', ['titlebutton', btn])
    ctx = Gtk.StyleContext()
    ctx.set_path(p)
    # Brave/Chrome 158 don't set the context scale either (renders matched a
    # 1x-resolved -gtk-scaled image); only the surface's device scale changes.
    if CONTEXT_SCALE:
        ctx.set_scale(scale)
    flags = {'idle': Gtk.StateFlags.NORMAL,
             'hover': Gtk.StateFlags.PRELIGHT,
             'pressed': Gtk.StateFlags.PRELIGHT | Gtk.StateFlags.ACTIVE}[state]
    if not active:
        flags |= Gtk.StateFlags.BACKDROP
    ctx.set_state(flags)
    return ctx


def button_size(ctx):
    """Chromium's CalculateUnscaledButtonSize: the 16px icon (its image node
    is styled to zero extras), at least min-width/height, plus padding and
    border."""
    st = ctx.get_state()
    pad, bor = ctx.get_padding(st), ctx.get_border(st)
    w = max(16, ctx.get_property('min-width', st)) + pad.left + pad.right + bor.left + bor.right
    h = max(16, ctx.get_property('min-height', st)) + pad.top + pad.bottom + bor.top + bor.bottom
    return w, h


def render(scale, out=None, idle_only=False):
    buttons = ['close', 'maximize', 'minimize']
    states = ['idle'] if idle_only else ['idle', 'hover', 'pressed']
    rows = [(m, a) for m in (False, True) for a in (True, False)]
    cols = [(b, s) for b in buttons for s in states]
    w, h = CELL * len(cols), CELL * len(rows)
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, w * scale, h * scale)
    surf.set_device_scale(scale, scale)
    cr = cairo.Context(surf)
    cr.set_source_rgb(0.094, 0.094, 0.094)
    cr.paint()
    for r, (maximized, active) in enumerate(rows):
        for c, (btn, state) in enumerate(cols):
            ctx = button_context(btn, maximized, active, state, scale)
            mw, mh = button_size(ctx)
            x = c * CELL + (CELL - mw) / 2
            y = r * CELL + (CELL - mh) / 2
            Gtk.render_background(ctx, cr, x, y, mw, mh)
            Gtk.render_frame(ctx, cr, x, y, mw, mh)
            if out and r == 0 and c == 0:
                m = ctx.get_margin(ctx.get_state())
                print('close margin l/r restored:', m.left, m.right, 'size', mw, mh)
            if out and r == 0 and c == 6:
                print('minimize size:', mw, mh)
            if out and r == 2 and c == 0:
                m = ctx.get_margin(ctx.get_state())
                print('close margin l/r maximized:', m.left, m.right)
    if out:
        surf.write_to_png(out)


def main():
    Gtk.init([])
    if PREWARM:
        render(PREWARM, idle_only=True)
    render(SCALE, sys.argv[1])


if __name__ == '__main__':
    main()
