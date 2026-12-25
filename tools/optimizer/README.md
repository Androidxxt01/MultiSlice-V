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
| `ms-optimizer ogg PATHS...` | Shrinks every Vorbis file in place without touching the sound: the Huffman codes are made again for each song and the metadata and cover art are removed. Files whose length would change are left alone. |
| `ms-optimizer astc` | Reads a list of textures as JSON from stdin, compresses them to ASTC in the same process and prints the block size, PSNR and size of each one. |
| `ms-optimizer astc-decode IN.astc OUT.png` | Turns an ASTC texture back into a PNG, to look at it. |
| `ms-optimizer scan PATHS...` | Prints sizes per file type, duplicated files and huge textures as JSON. |
| `ms-optimizer quantize --width W --height H` | Reads raw RGBA from stdin and prints the palette version with the fewest bytes that still reaches `--min-psnr`, or nothing when none does. It tries `--colors` (256 by default) and keeps halving down to `--min-colors` (16). |
| `ms-optimizer atlas PNG --xml XML` | Does the whole Sparrow atlas step in Rust: trims the atlas, trims and merges duplicated frames, repacks them, checks every frame still matches, picks the smallest layout, encodes the PNG and minifies the XML. With `--quantize` it also reduces the palette the same way as `quantize`. Prints the result as JSON, or `"status": "fallback"` when Python has to do it (downscaling). |

ASTC: `optimize_assets.py --astc` uses this encoder and falls back to the `astcenc` program when the binary was built without it (`cargo build --no-default-features`) or a texture has `extraParams`. Each PNG is read once, the hardest and some average 32x32 tiles are tried in several block sizes to find the biggest one that reaches `--astc-min-psnr`, and only that one is encoded whole and measured. All the block sizes between 4x4 and 12x12 that phones read are used, not only the square ones. It is about 7 times faster than running `astcenc` for every try.

The colors are multiplied by the alpha before compressing, like the game does with PNG textures. The borders of sprites stay clean when they move or scale, shaders that read the texture directly see the same as with a PNG, and the files are about 30% smaller for the same quality. A 16 byte `premultiplied` mark after the blocks tells OpenFL about it. Set `"premultiplyAlpha": false` in `astc-compression-data.json` for textures without it.

Atlas options: `--prefer-area` picks the layout with the fewest pixels instead of the smallest file, used for textures that become ASTC. `--merge-tolerance N` merges frames of the same size whose visible pixels differ by at most N per channel (common in exported idle loops), and `--max-size N` downscales with a Lanczos filter on premultiplied alpha and reports `original_size` instead of falling back to Python.

Speed: layouts are compared with a fast encode and only the chosen one gets the full encode, 8-bit images are decoded straight to bytes, the palette ladder shares one sorted histogram, `png` starts with the biggest files and optimizes identical files once, and `scan` only hashes files whose size matches another one, with xxHash3. Every command takes `--threads N` (or `RAYON_NUM_THREADS`); `optimize_assets.py` gives each run the cores divided by `--jobs` (at least 2), or `--rust-threads`.

Damage that an average hides: a picture can have a high PSNR and still show rings around a light or lose the texture of a wall, because most of its pixels did not change. After the PSNR, `quantize`, `atlas --quantize` and `astc` compare the structure of every 8x8 window (SSIM of the brightness and of the alpha, looking at the worst hundredth) and look for soft gradients that turned into steps. A palette or a bigger ASTC block that fails is not used, so the picture keeps its colors or gets a smaller block. ASTC textures below 42 dB are also encoded again with the slow `thorough` search, about 0.3 dB better at the same size.

Palette options: `--quantize`, `--colors N`, `--min-colors N`, `--min-psnr F`. Quality is the PSNR of visible pixels with premultiplied alpha, also counting the worst 32x32 tile, the same measure the Python script uses.

Encoder options: `--level 0-6`, `--compression 1-12`, `--zopfli-limit BYTES`, `--zopfli-iterations N`. `png` also takes `--dry-run`, `--report FILE`, `--jobs N` and `--timeout SECONDS`.

The store of `--store` keeps only what changed: files that were already optimal are remembered with an empty mark, and the lossless audio step runs again because it is faster than keeping a copy of every song.

`optimize_assets.py` options: `--rust PATH` picks a binary, `--no-rust` turns it off and `--scan` adds the duplicate and texture report. `MS_OPTIMIZER_ATLAS=0` keeps the atlas step in Python.
