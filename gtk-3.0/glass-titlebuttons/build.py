#!/usr/bin/env python3
"""Rebuild the artwork behind ../glass-titlebuttons.css.

The dots come from Ghostty's glass generator (the "baked" flavour, since GTK
draws them through librsvg, which has no plus-lighter). The glyphs are
Ghostty's, with the 0.6 opacity that Ghostty's tabs.css gives them baked in,
because a GTK3 background layer can't carry its own opacity.

Device radius 12 = 16px dot x 1.5 display scale / 2.

usage: build.py            (writes next to this script)
"""
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
GHOSTTY = os.path.expanduser('~/.config/ghostty/assets')
GLYPH_OPACITY = '0.6'
DEVICE_RADIUS = '12'


def main():
    subprocess.run([sys.executable, os.path.join(GHOSTTY, 'glass', 'glassgen.py'),
                    HERE, 'baked', DEVICE_RADIUS], check=True)
    for name in ('close', 'maximize', 'restore', 'minimize'):
        for tone, suffix in (('dark', ''), ('light', '-light')):
            with open(os.path.join(GHOSTTY, '%s-glyph%s.svg' % (name, suffix))) as fh:
                svg = fh.read()
            svg = re.sub(r'(<svg\b[^>]*>)', r'\1<g opacity="%s">' % GLYPH_OPACITY, svg, count=1)
            svg = svg.replace('</svg>', '</g></svg>')
            with open(os.path.join(HERE, 'glyph-%s-%s.svg' % (name, tone)), 'w') as fh:
                fh.write(svg)


if __name__ == '__main__':
    main()
