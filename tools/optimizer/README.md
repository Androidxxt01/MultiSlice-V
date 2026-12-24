# ms-optimizer

Rust core used by `tools/optimize_assets.py`. The Python script finds it on its own once it is built and falls back to Python when it is missing.

```
cargo build --release --manifest-path tools/optimizer/Cargo.toml
```

| Command | What it does |
| --- | --- |
| `ms-optimizer pack` | Packs atlas frames read as JSON from stdin. Tries skyline and six MaxRects heuristics with five frame orders in parallel and prints the smallest layout. |
| `ms-optimizer encode --width W --height H --channels N` | Turns raw pixels from stdin into an optimized PNG on stdout. |
| `ms-optimizer png PATHS...` | Shrinks every PNG in place without changing a visible pixel. Every result is decoded and compared before it is written. |
| `ms-optimizer scan PATHS...` | Prints sizes per file type, duplicated files and huge textures as JSON. |
| `ms-optimizer quantize --width W --height H` | Reads raw RGBA from stdin and prints the palette version with the fewest bytes that still reaches `--min-psnr`, or nothing when none does. It tries `--colors` (256 by default) and keeps halving down to `--min-colors` (16). |
| `ms-optimizer atlas PNG --xml XML` | Does the whole Sparrow atlas step in Rust: trims the atlas, trims and merges duplicated frames, repacks them, checks every frame still matches, picks the smallest layout, encodes the PNG and minifies the XML. With `--quantize` it also reduces the palette the same way as `quantize`. Prints the result as JSON, or `"status": "fallback"` when Python has to do it (downscaling). |

Atlas options: `--merge-tolerance N` merges frames of the same size whose visible pixels differ by at most N per channel (common in exported idle loops), and `--max-size N` downscales with a Lanczos filter on premultiplied alpha and reports `original_size` instead of falling back to Python.

Speed: layouts are compared with a fast encode and only the chosen one gets the full encode, 8-bit images are decoded straight to bytes, the palette ladder shares one sorted histogram, `png` starts with the biggest files and optimizes identical files once, and `scan` only hashes files whose size matches another one, with xxHash3. Every command takes `--threads N` (or `RAYON_NUM_THREADS`); `optimize_assets.py` gives each run the cores divided by `--jobs` (at least 2), or `--rust-threads`.

Palette options: `--quantize`, `--colors N`, `--min-colors N`, `--min-psnr F`. Quality is the PSNR of visible pixels with premultiplied alpha, also counting the worst 32x32 tile, the same measure the Python script uses.

Encoder options: `--level 0-6`, `--compression 1-12`, `--zopfli-limit BYTES`, `--zopfli-iterations N`. `png` also takes `--dry-run`, `--report FILE`, `--jobs N` and `--timeout SECONDS`.

`optimize_assets.py` options: `--rust PATH` picks a binary, `--no-rust` turns it off and `--scan` adds the duplicate and texture report. `MS_OPTIMIZER_ATLAS=0` keeps the atlas step in Python.
