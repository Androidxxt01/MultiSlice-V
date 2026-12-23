# Mod Images

## Formats

Mods can use PNG, JPEG, BMP, TGA and QOI images. BMP (1, 4, 8, 16, 24 and 32 bit), TGA (plain and RLE, color or gray) and QOI are decoded by the engine itself.

When the game asks for `images/foo.png` and your mod only has `images/foo.jpg`, `foo.bmp`, `foo.tga` or `foo.qoi`, the mod's file is used. You don't need to convert images to PNG.

## Drawing over an image

Put an image in `_append/` with the same path as the original, and it is drawn on top of the original instead of replacing it. Transparent pixels keep the original.

```
mods/MyMod/_append/shared/images/characters/BOYFRIEND.png
```

This is useful to change part of a spritesheet, like recoloring one frame, without shipping the whole file.

If your image is bigger than the original, the original grows to fit it, so you can add new frames at the bottom or the right of a spritesheet. Add the new frames to the XML with `_append/` too.

To place the overlay somewhere else, add a JSON file with the same name plus `.json`:

```json
// _append/shared/images/characters/BOYFRIEND.png.json
{ "x": 1024, "y": 512, "replace": false }
```

| Key | What it does |
| --- | --- |
| `x`, `y` | Where the top left corner of the overlay goes. |
| `replace` | When `true`, the overlay replaces that area, transparent pixels included, instead of being drawn on top. |

Several mods can draw over the same image. They are applied in load order.

## Adaptive Sprites

Players choose how much memory your images may use with `Adaptive Sprites`, in the graphics options:

| Mode | What it does |
| --- | --- |
| `High` | Images keep their original resolution. Only the limits of the device make one smaller. |
| `Balanced` | Drops the detail the screen cannot show, and more of it when memory fills up. |
| `Low` | Always goes for the least memory, with a small loss of sharpness. |

Weak devices start on `Low`, average ones on `Balanced` and the others on `High`.

The game measures how big each image is really drawn, with its scale, the camera zoom and the size of the screen. An image of 4000x4000 drawn at half its size only needs 2000x2000 pixels, which takes four times less memory. What it learns is kept for the next time, and the scale in your stage and character files is used before that. Short zooms do not count, only the size an image has most of the time. If an image stays bigger than expected, it is loaded again with more detail.

`Low` also shrinks images of a million pixels or more that were never drawn yet, like the ones of a game over that did not happen.

Your mod does not need to change anything:

- `width`, `height`, `scale`, offsets, frames and hitboxes stay the same. Only the pixels in memory are fewer.
- `openfl_TextureSize` in shaders still has the original size.
- Images smaller than 512x512 are never touched, and neither are pixel art, long notes, images loaded with their pixels readable and `.astc` or `.dds` files.
- Spritesheets whose frames touch each other keep more of their resolution, so one frame does not leak into the next. Leaving 4 empty pixels between frames lets them shrink as much as the others.

To keep an image at its original resolution anyway, call this from a script before the image is loaded:

```haxe
import funkin.graphics.texture.AdaptiveSprites;

AdaptiveSprites.keep('images/stages/myStage/noise');
```

In the developer console, `adaptive` shows how much memory is being saved, and `adaptive high`, `adaptive balanced` or `adaptive low` change the mode.
