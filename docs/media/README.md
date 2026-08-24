# Demo media

GIFs referenced by the "Every combination" table in the root README. **The GIF files live in
this folder** — this file is just notes. The table finds them by exact filename:

| File | Should show |
| --- | --- |
| `static.gif` | Bar never moves while scrolling |
| `static-compose.gif` | Same, with the compose button present |
| `collapsible.gif` | Bar shrinks, then collapses to a single corner icon; tap it to expand |
| `collapsible-compose.gif` | Same, plus the compose button shrinking into its corner |
| `hideable.gif` | Bar shrinks, then slides off-screen; scroll up to bring it back |
| `hideable-compose.gif` | Same, with the compose button staying on screen after the bar leaves |

Each one should show the same short interaction so the six read as a set: scroll down far
enough for the behavior to trigger, pause, then scroll back up. Five to eight seconds is
plenty.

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
