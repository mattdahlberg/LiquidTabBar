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

Aim for **under ~3 MB each**. Uncropped full-resolution GIFs routinely hit 20–50 MB, which
bloats the repository permanently — git keeps every version of a binary file forever — and
loads slowly for anyone reading the README.

Keep all six at the same dimensions and roughly the same length; the table renders them at
240px wide.
