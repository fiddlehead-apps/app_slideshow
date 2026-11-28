# tools

## Overview

Developer scripts that are not part of the app build. The only script,
`make_icon.py`, regenerates the 1024 px app icon: two photo prints and a mountain
line that rises and curls into a fern spiral (fiddlehead) toward the sun, drawn as
a white line on the app's brand color.

Run it from anywhere; paths are resolved relative to the repository:

```bash
python3 tools/make_icon.py
```

## Interface

- `[make_icon.py:__main__]` – entry point; calls `render(motif, BRAND, out)` for
  every path in `OUTS`.
- `[make_icon.py:render(motif, background, out, size=1024)]` – draws the motif
  supersampled `SS` times, scales it down with `Image.LANCZOS` and saves it as PNG.
- `[make_icon.py:motif(p)]` – the icon drawing (back print, front print, mountain
  line ending in a spiral).
- `[make_icon.py:Pen]` – collects polylines: `move`, `line`, `curve` (cubic
  Bézier), `quad` (quadratic Bézier), `close`, `spiral` (fern spiral with up to
  4 half-turns).
- `[make_icon.py:heading(dx, dy)]` – direction in degrees, 0 = up, clockwise. Currently
  unused.

## Invariants

- Output is an opaque RGB image with no alpha channel; iOS rounds the corners
  itself (`[make_icon.py:render]`, `Image.new('RGB', …)`).
- Coordinates in `motif` are on a 1024 × 1024 canvas; `render` scales them by
  `size * SS / 1024` (`[make_icon.py:render]`).
- Constants: `BRAND = '#2446D8'` (background), `INK = '#FFFFFF'` (line),
  `SW = 30` (line width on the 1024 canvas), `SS = 4` (supersampling factor)
  (`[make_icon.py:BRAND, INK, SW, SS]`).
- Lines are drawn segment by segment with a filled circle at every point to get
  round joints (`[make_icon.py:render]`).
- Requires Pillow (`from PIL import Image, ImageDraw`).

## Side Effects

- Overwrites `SolaSlideshow/Assets.xcassets/AppIcon.appiconset/icon-1024.png`
  (`[make_icon.py:OUTS]`).
- Prints `Icon geschrieben nach <path>` to stdout (`[make_icon.py:render]`).

## Verification

- Run: `python3 tools/make_icon.py`, then check the icon in
  `SolaSlideshow/Assets.xcassets/AppIcon.appiconset/icon-1024.png`. The script
  has no unit tests; `./build.sh --test` covers only the app.
