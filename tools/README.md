# tools/

Procedural asset generators and the build helper. Everything here is
deterministic and re-runnable - edit the script, rerun, never hand-edit output.

- `artlib.py`    shared drawing helpers: ink outline (alpha dilation), hard
                 alpha, halftone mask, wobble, gear/polygon shapes, palette
- `gen_icon.py`  app icon -> assets/art/ui/icon.png (512) + icon_192.png
- `build.sh`     check | apk | art | run | install

## Adding a new generator

1. `import artlib as A` and `from artlib import PALETTE as P`.
2. Draw on transparent layers at authoring scale (2x logical px).
3. Compose: shape layer -> `A.ink_outline(layer, px)` -> `img.alpha_composite()`.
4. Quantize to 2 flat tones + ink; no gradients.
5. `A.save(img, "sprites/<name>.png")`.
6. Add it to the `art` case in `build.sh`.

## Style rules

See `docs/ART_DIRECTION.md`. Short version: 3 px ink outline, two flat tones
per material, halftone only in shadows, rarity colors are the only saturated
accents.
