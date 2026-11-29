#!/usr/bin/env python3
"""Render Chromium's GTK3 caption buttons the way nav_button_provider_gtk.cc
does (same CSS node path and state flags, gtk_render_background/frame), for
every window state, into one contact sheet.

rows: restored/maximized x focused/backdrop; cols: per button idle/hover/pressed
usage: gtkrender.py OUT.png
"""
import sys
import gi
gi.require_version('Gtk', '3.0')
from gi.repository import Gtk  # noqa: E402
import cairo  # noqa: E402

SCALE = 3
CELL = 24  # logical px per cell


def node(parent_path, name, classes):
    path = parent_path.copy() if parent_path else Gtk.WidgetPath()
    i = path.append_type(Gtk.Widget)
    path.iter_set_object_name(i, name)
    for c in classes:
        path.iter_add_class(i, c)
    return path


def button_context(btn, maximized, active, state):
    win = ['background', 'csd'] + (['maximized'] if maximized else [])
    p = node(None, 'window', win)
    p = node(p, 'headerbar', ['header-bar', 'titlebar'])
    p = node(p, 'windowcontrols', [])
    p = node(p, 'button', ['titlebutton', btn])
    ctx = Gtk.StyleContext()
    ctx.set_path(p)
    ctx.set_scale(SCALE)
    flags = {'idle': Gtk.StateFlags.NORMAL,
             'hover': Gtk.StateFlags.PRELIGHT,
             'pressed': Gtk.StateFlags.PRELIGHT | Gtk.StateFlags.ACTIVE}[state]
    if not active:
        flags |= Gtk.StateFlags.BACKDROP
    ctx.set_state(flags)
    return ctx


def main():
    Gtk.init([])
    buttons = ['close', 'maximize', 'minimize']
    states = ['idle', 'hover', 'pressed']
    rows = [(m, a) for m in (False, True) for a in (True, False)]
    cols = [(b, s) for b in buttons for s in states]
    w, h = CELL * len(cols), CELL * len(rows)
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, w * SCALE, h * SCALE)
    surf.set_device_scale(SCALE, SCALE)
    cr = cairo.Context(surf)
    cr.set_source_rgb(0.094, 0.094, 0.094)
    cr.paint()
    for r, (maximized, active) in enumerate(rows):
        for c, (btn, state) in enumerate(cols):
            ctx = button_context(btn, maximized, active, state)
            mw = ctx.get_property('min-width', ctx.get_state())
            mh = ctx.get_property('min-height', ctx.get_state())
            x = c * CELL + (CELL - mw) / 2
            y = r * CELL + (CELL - mh) / 2
            Gtk.render_background(ctx, cr, x, y, mw, mh)
            Gtk.render_frame(ctx, cr, x, y, mw, mh)
            if r == 0 and c == 0:
                m = ctx.get_margin(ctx.get_state())
                print('close margin l/r restored:', m.left, m.right, 'size', mw, mh)
            if r == 2 and c == 0:
                m = ctx.get_margin(ctx.get_state())
                print('close margin l/r maximized:', m.left, m.right)
    surf.write_to_png(sys.argv[1])


if __name__ == '__main__':
    main()
