# Demo media

GIFs referenced by the "Every combination" table in the root README. **The GIF files live in
this folder** — this file is just notes. The table finds them by exact filename:

| File | Should show |
| --- | --- |
| `static.gif` | Content scrolling past a bar that doesn't move, then a tap on another tab |
| `static-compose.gif` | Same, with the compose button present and equally fixed |
| `collapsible.gif` | Bar shrinks, then collapses to a single corner icon; tap it to expand |
| `collapsible-compose.gif` | Same, plus the compose button shrinking into its corner |
| `hideable.gif` | Bar shrinks, then slides off-screen; scroll up to bring it back |
| `hideable-compose.gif` | Same, with the compose button staying on screen after the bar leaves |

Each one should show the same short interaction so the six read as a set: scroll down far
enough for the behavior to trigger, pause, then scroll back up. Five to eight seconds is
plenty.

**All six are GIFs, including the static pair.** A still frame can show what a fixed bar
looks like but not that it *is* fixed — the scrolling content behind it is the only thing
that proves the bar is holding position rather than simply being a screenshot. Ending the
static clips with a tab tap also shows off the pill slide, icon fill, and bounce, which the
scroll-reactive clips don't display as clearly.

Make sure the moving content is unmistakable in those two — scroll far enough that images and
rows visibly travel past, not just a few points of drift.

## Recording and converting

Screen record on device (Control Center → Record), then convert the `.mov`.

Crop to roughly the bottom 40% of the screen rather than keeping the full phone height. The
bar is the subject, a full-height clip renders as a very tall table row, and cropping cuts
the file size dramatically.

```bash
ffmpeg -i recording.mov \
  -vf "crop=iw:ih*0.4:0:ih*0.6,fps=15,scale=480:-1:flags=lanczos,split[a][b];[a]palettegen[p];[b][p]paletteuse" \
  -loop 0 hideable.gif
```

Adjust `ih*0.4` (how much height to keep) and `ih*0.6` (where the crop starts from the top)
if the bar sits differently in your recording.

## Compressing an existing GIF

If you already have a large GIF (a phone screen recording exported straight to GIF lands
around 10–30 MB), this shrinks it by roughly 15× with no visible loss at the size the README
displays:

```bash
ffmpeg -i big.gif \
  -vf "fps=14,scale=480:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=bayer:bayer_scale=3" \
  -loop 0 small.gif
```

**Write the output to a different folder than the input.** macOS filesystems are
case-insensitive, so `static.GIF` and `static.gif` are the same file — converting one to the
other in place makes ffmpeg overwrite its own input mid-read and destroys the file.

Aim for **under ~3 MB each**. Git keeps every version of a binary forever, so an oversized
GIF committed once bloats the repository permanently even if you replace it later. The
current set totals about 7 MB at 480×270.

## Filenames are case-sensitive on GitHub

The table references lowercase `.gif`. macOS won't care if a file is named `.GIF`, so a
mismatch looks fine locally and then renders as a broken image once pushed. Keep them
lowercase.

Keep all six at the same dimensions and roughly the same length; the table renders them at
240px wide.
