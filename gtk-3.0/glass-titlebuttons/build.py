#!/usr/bin/env python3
"""Rebuild the artwork behind ../glass-titlebuttons.css.

The dots come from Ghostty's glass generator (the "baked" flavour, since GTK
draws them through librsvg, which has no plus-lighter). The glyphs are
Ghostty's, with the 0.6 opacity that Ghostty's tabs.css gives them baked in,
because a GTK3 background layer can't carry its own opacity.

Every image is written once per GTK scale (1x/, 2x/) with its intrinsic size
set to the 16px button at that scale. GTK3 rasterizes a url() image once at
its intrinsic size and caches the scaled copy by logical size only, so one
shared image painted at 1x (a Wayland window before it learns the output
scale) is later reused, blocky, at 2x. The CSS picks a per-scale copy with
-gtk-scaled(), which keeps the caches apart and renders each at exact size.

Device radius 12 = 16px dot x 1.5 display scale / 2.

usage: build.py            (writes 1x/ and 2x/ next to this script)
"""
import os
import re
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
GHOSTTY = os.path.expanduser('~/.config/ghostty/assets')
GLYPH_OPACITY = '0.6'
DEVICE_RADIUS = '12'
BUTTON = 16
SCALES = (1, 2)


def sized(svg, px):
    """Set the root <svg> width/height (the size GTK rasterizes it at)."""
    def fix(m):
        tag = re.sub(r'\s(width|height)="[^"]*"', '', m.group(0))
        return tag.replace('<svg', '<svg width="%d" height="%d"' % (px, px), 1)
    return re.sub(r'<svg\b[^>]*>', fix, svg, count=1)


def main():
    images = {}
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run([sys.executable, os.path.join(GHOSTTY, 'glass', 'glassgen.py'),
                        tmp, 'baked', DEVICE_RADIUS], check=True)
        for name in os.listdir(tmp):
            with open(os.path.join(tmp, name)) as fh:
                images[name] = fh.read()
    for name in ('close', 'maximize', 'restore', 'minimize'):
        for tone, suffix in (('dark', ''), ('light', '-light')):
            with open(os.path.join(GHOSTTY, '%s-glyph%s.svg' % (name, suffix))) as fh:
                svg = fh.read()
            svg = re.sub(r'(<svg\b[^>]*>)', r'\1<g opacity="%s">' % GLYPH_OPACITY, svg, count=1)
            images['glyph-%s-%s.svg' % (name, tone)] = svg.replace('</svg>', '</g></svg>')
    for scale in SCALES:
        out = os.path.join(HERE, '%dx' % scale)
        os.makedirs(out, exist_ok=True)
        for name, svg in images.items():
            with open(os.path.join(out, name), 'w') as fh:
                fh.write(sized(svg, BUTTON * scale))


if __name__ == '__main__':
    main()
