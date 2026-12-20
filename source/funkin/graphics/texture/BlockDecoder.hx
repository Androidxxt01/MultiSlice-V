package funkin.graphics.texture;

import haxe.io.Bytes;

/**
 * Decodes block compressed textures (BC1 to BC5, ETC1, ETC2 and EAC) into RGBA8 pixels on the CPU.
 * Every format here uses 4x4 pixel blocks.
 */
class BlockDecoder
{
  static final ETC_MODIFIERS:Array<Array<Int>> = [
    [2, 8, -2, -8],
    [5, 17, -5, -17],
    [9, 29, -9, -29],
    [13, 42, -13, -42],
    [18, 60, -18, -60],
    [24, 80, -24, -80],
    [33, 106, -33, -106],
    [47, 183, -47, -183]
  ];

  static final ETC_DISTANCES:Array<Int> = [3, 6, 11, 16, 23, 32, 41, 64];

  static final EAC_TABLES:Array<Array<Int>> = [
    [-3, -6, -9, -15, 2, 5, 8, 14],
    [-3, -7, -10, -13, 2, 6, 9, 12],
    [-2, -5, -8, -13, 1, 4, 7, 12],
    [-2, -4, -6, -13, 1, 3, 5, 12],
    [-3, -6, -8, -12, 2, 5, 7, 11],
    [-3, -7, -9, -11, 2, 6, 8, 10],
    [-4, -7, -8, -11, 3, 6, 7, 10],
    [-3, -5, -8, -11, 2, 4, 7, 10],
    [-2, -6, -8, -10, 1, 5, 7, 9],
    [-2, -5, -8, -10, 1, 4, 7, 9],
    [-2, -4, -8, -10, 1, 3, 7, 9],
    [-2, -5, -7, -10, 1, 4, 6, 9],
    [-3, -4, -7, -10, 2, 3, 6, 9],
    [-1, -2, -3, -10, 0, 1, 2, 9],
    [-4, -6, -8, -9, 3, 5, 7, 8],
    [-3, -5, -7, -9, 2, 4, 6, 8]
  ];

  /**
   * Decodes a whole texture.
   * @param format The block format.
   * @param data The compressed blocks, row by row.
   * @param offset Where the blocks start in `data`.
   * @param width Width of the texture in pixels.
   * @param height Height of the texture in pixels.
   * @return RGBA8 pixels, or `null` if `data` is too short.
   */
  public static function decode(format:BlockFormat, data:Bytes, offset:Int, width:Int, height:Int):Null<Bytes>
  {
    final blocksX:Int = (width + 3) >> 2;
    final blocksY:Int = (height + 3) >> 2;
    final blockSize:Int = bytesPerBlock(format);
    if (offset + blocksX * blocksY * blockSize > data.length) return null;

    final out:Bytes = Bytes.alloc(width * height * 4);
    final block:Bytes = Bytes.alloc(64);
    var position:Int = offset;
    for (by in 0...blocksY)
    {
      for (bx in 0...blocksX)
      {
        decodeBlock(format, data, position, block);
        position += blockSize;
        copyBlock(block, out, bx << 2, by << 2, width, height);
      }
    }
    return out;
  }

  /**
   * How many bytes one 4x4 block takes.
   */
  public static function bytesPerBlock(format:BlockFormat):Int
  {
    return switch (format)
    {
      case BC1 | BC1_ALPHA | BC4 | ETC1 | ETC2_RGB | ETC2_RGB_A1: 8;
      default: 16;
    }
  }

  /**
   * Decodes one block into 64 bytes of RGBA, row by row.
   */
  public static function decodeBlock(format:BlockFormat, data:Bytes, at:Int, out:Bytes):Void
  {
    switch (format)
    {
      case BC1:
        decodeBC1(data, at, out, false, false);
      case BC1_ALPHA:
        decodeBC1(data, at, out, false, true);
      case BC2:
        decodeBC1(data, at + 8, out, true, false);
        for (i in 0...16)
        {
          final nibble:Int = (data.get(at + (i >> 1)) >> ((i & 1) * 4)) & 0xF;
          out.set(i * 4 + 3, nibble * 17);
        }
      case BC3:
        decodeBC1(data, at + 8, out, true, false);
        decodeAlphaBlock(data, at, out, 3);
      case BC4:
        decodeAlphaBlock(data, at, out, 0);
        for (i in 0...16)
        {
          final v:Int = out.get(i * 4);
          out.set(i * 4 + 1, v);
          out.set(i * 4 + 2, v);
          out.set(i * 4 + 3, 255);
        }
      case BC5:
        decodeAlphaBlock(data, at, out, 0);
        decodeAlphaBlock(data, at + 8, out, 1);
        for (i in 0...16)
        {
          out.set(i * 4 + 2, 0);
          out.set(i * 4 + 3, 255);
        }
      case ETC1:
        decodeEtc(data, at, out, false, false);
      case ETC2_RGB:
        decodeEtc(data, at, out, true, false);
      case ETC2_RGB_A1:
        decodeEtc(data, at, out, true, true);
      case ETC2_RGBA:
        decodeEtc(data, at + 8, out, true, false);
        decodeEacAlpha(data, at, out);
    }
  }

  static function copyBlock(block:Bytes, out:Bytes, x:Int, y:Int, width:Int, height:Int):Void
  {
    for (row in 0...4)
    {
      final py:Int = y + row;
      if (py >= height) break;
      final columns:Int = x + 4 > width ? width - x : 4;
      out.blit((py * width + x) * 4, block, row * 16, columns * 4);
    }
  }

  static inline function expand5(v:Int):Int
    return (v << 3) | (v >> 2);

  static inline function expand6(v:Int):Int
    return (v << 2) | (v >> 4);

  static inline function clamp(v:Int):Int
    return v < 0 ? 0 : (v > 255 ? 255 : v);

  static function decodeBC1(data:Bytes, at:Int, out:Bytes, forceFour:Bool, punchAlpha:Bool):Void
  {
    final c0:Int = data.get(at) | (data.get(at + 1) << 8);
    final c1:Int = data.get(at + 2) | (data.get(at + 3) << 8);
    final r0:Int = expand5(c0 >> 11), g0:Int = expand6((c0 >> 5) & 0x3F), b0:Int = expand5(c0 & 0x1F);
    final r1:Int = expand5(c1 >> 11), g1:Int = expand6((c1 >> 5) & 0x3F), b1:Int = expand5(c1 & 0x1F);
    final palette:Array<Int> = [r0, g0, b0, 255, r1, g1, b1, 255, 0, 0, 0, 255, 0, 0, 0, 255];
    if (forceFour || c0 > c1)
    {
      palette[8] = Std.int((2 * r0 + r1) / 3);
      palette[9] = Std.int((2 * g0 + g1) / 3);
      palette[10] = Std.int((2 * b0 + b1) / 3);
      palette[12] = Std.int((r0 + 2 * r1) / 3);
      palette[13] = Std.int((g0 + 2 * g1) / 3);
      palette[14] = Std.int((b0 + 2 * b1) / 3);
    }
    else
    {
      palette[8] = (r0 + r1) >> 1;
      palette[9] = (g0 + g1) >> 1;
      palette[10] = (b0 + b1) >> 1;
      if (punchAlpha) palette[15] = 0;
    }
    final indices:Int = data.get(at + 4) | (data.get(at + 5) << 8) | (data.get(at + 6) << 16) | (data.get(at + 7) << 24);
    for (i in 0...16)
    {
      final index:Int = (indices >>> (i * 2)) & 3;
      out.set(i * 4, palette[index * 4]);
      out.set(i * 4 + 1, palette[index * 4 + 1]);
      out.set(i * 4 + 2, palette[index * 4 + 2]);
      out.set(i * 4 + 3, palette[index * 4 + 3]);
    }
  }

  static function decodeAlphaBlock(data:Bytes, at:Int, out:Bytes, channel:Int):Void
  {
    final a0:Int = data.get(at);
    final a1:Int = data.get(at + 1);
    final values:Array<Int> = [a0, a1, 0, 0, 0, 0, 0, 0];
    if (a0 > a1)
    {
      for (i in 1...7)
        values[i + 1] = Std.int(((7 - i) * a0 + i * a1) / 7);
    }
    else
    {
      for (i in 1...5)
        values[i + 1] = Std.int(((5 - i) * a0 + i * a1) / 5);
      values[6] = 0;
      values[7] = 255;
    }
    final low:Int = data.get(at + 2) | (data.get(at + 3) << 8) | (data.get(at + 4) << 16);
    final high:Int = data.get(at + 5) | (data.get(at + 6) << 8) | (data.get(at + 7) << 16);
    for (i in 0...16)
    {
      final index:Int = i < 8 ? (low >> (i * 3)) & 7 : (high >> ((i - 8) * 3)) & 7;
      out.set(i * 4 + channel, values[index]);
    }
  }

  static function decodeEacAlpha(data:Bytes, at:Int, out:Bytes):Void
  {
    final base:Int = data.get(at);
    final multiplier:Int = data.get(at + 1) >> 4;
    final table:Array<Int> = EAC_TABLES[data.get(at + 1) & 0xF];
    final hi:Int = (data.get(at + 2) << 16) | (data.get(at + 3) << 8) | data.get(at + 4);
    final lo:Int = (data.get(at + 5) << 16) | (data.get(at + 6) << 8) | data.get(at + 7);
    for (i in 0...16)
    {
      final bitsIndex:Int = readBits48(hi, lo, 45 - i * 3);
      final x:Int = i >> 2;
      final y:Int = i & 3;
      out.set((y * 4 + x) * 4 + 3, clamp(base + table[bitsIndex] * multiplier));
    }
  }

  static inline function readBits48(hi:Int, lo:Int, shift:Int):Int
  {
    if (shift >= 24) return (hi >> (shift - 24)) & 7;
    if (shift <= 21) return (lo >> shift) & 7;
    return ((hi << (24 - shift)) | (lo >> shift)) & 7;
  }

  static function decodeEtc(data:Bytes, at:Int, out:Bytes, etc2:Bool, punchthrough:Bool):Void
  {
    final b0:Int = data.get(at), b1:Int = data.get(at + 1), b2:Int = data.get(at + 2), b3:Int = data.get(at + 3);
    final indexHigh:Int = (data.get(at + 4) << 8) | data.get(at + 5);
    final indexLow:Int = (data.get(at + 6) << 8) | data.get(at + 7);
    final diff:Bool = (b3 & 2) != 0;
    final opaque:Bool = !punchthrough || diff;

    if (etc2 && (diff || punchthrough))
    {
      final r:Int = b0 >> 3, dr:Int = signed3(b0 & 7);
      final g:Int = b1 >> 3, dg:Int = signed3(b1 & 7);
      final b:Int = b2 >> 3, db:Int = signed3(b2 & 7);
      if (r + dr < 0 || r + dr > 31)
      {
        decodeEtcT(b0, b1, b2, b3, indexHigh, indexLow, out, opaque);
        return;
      }
      if (g + dg < 0 || g + dg > 31)
      {
        decodeEtcH(b0, b1, b2, b3, indexHigh, indexLow, out, opaque);
        return;
      }
      if (b + db < 0 || b + db > 31)
      {
        decodeEtcPlanar(data, at, out);
        return;
      }
    }

    final colors:Array<Int> = [0, 0, 0, 0, 0, 0];
    if (diff || (punchthrough && etc2))
    {
      final r:Int = b0 >> 3, g:Int = b1 >> 3, b:Int = b2 >> 3;
      final r2:Int = r + signed3(b0 & 7), g2:Int = g + signed3(b1 & 7), b2c:Int = b + signed3(b2 & 7);
      colors[0] = expand5(r);
      colors[1] = expand5(g);
      colors[2] = expand5(b);
      colors[3] = expand5(r2 & 31);
      colors[4] = expand5(g2 & 31);
      colors[5] = expand5(b2c & 31);
    }
    else
    {
      colors[0] = (b0 >> 4) * 17;
      colors[3] = (b0 & 0xF) * 17;
      colors[1] = (b1 >> 4) * 17;
      colors[4] = (b1 & 0xF) * 17;
      colors[2] = (b2 >> 4) * 17;
      colors[5] = (b2 & 0xF) * 17;
    }
    final tables:Array<Int> = [b3 >> 5, (b3 >> 2) & 7];
    final flip:Bool = (b3 & 1) != 0;
    for (i in 0...16)
    {
      final x:Int = i >> 2;
      final y:Int = i & 3;
      final sub:Int = flip ? (y >= 2 ? 1 : 0) : (x >= 2 ? 1 : 0);
      final index:Int = (((indexHigh >> i) & 1) << 1) | ((indexLow >> i) & 1);
      final pixel:Int = (y * 4 + x) * 4;
      if (!opaque && index == 2)
      {
        out.set(pixel, 0);
        out.set(pixel + 1, 0);
        out.set(pixel + 2, 0);
        out.set(pixel + 3, 0);
        continue;
      }
      final modifier:Int = (!opaque && (index == 0)) ? 0 : ETC_MODIFIERS[tables[sub]][index];
      out.set(pixel, clamp(colors[sub * 3] + modifier));
      out.set(pixel + 1, clamp(colors[sub * 3 + 1] + modifier));
      out.set(pixel + 2, clamp(colors[sub * 3 + 2] + modifier));
      out.set(pixel + 3, 255);
    }
  }

  static inline function signed3(v:Int):Int
    return v >= 4 ? v - 8 : v;

  static function decodeEtcT(b0:Int, b1:Int, b2:Int, b3:Int, indexHigh:Int, indexLow:Int, out:Bytes, opaque:Bool):Void
  {
    final r1:Int = (((b0 >> 3) & 3) << 2 | (b0 & 3)) * 17;
    final g1:Int = (b1 >> 4) * 17;
    final bl1:Int = (b1 & 0xF) * 17;
    final r2:Int = (b2 >> 4) * 17;
    final g2:Int = (b2 & 0xF) * 17;
    final bl2:Int = (b3 >> 4) * 17;
    final distance:Int = ETC_DISTANCES[(((b3 >> 2) & 3) << 1) | (b3 & 1)];
    final paint:Array<Int> = [
      r1, g1, bl1,
      clamp(r2 + distance), clamp(g2 + distance), clamp(bl2 + distance),
      r2, g2, bl2,
      clamp(r2 - distance), clamp(g2 - distance), clamp(bl2 - distance)
    ];
    writePaint(paint, indexHigh, indexLow, out, opaque);
  }

  static function decodeEtcH(b0:Int, b1:Int, b2:Int, b3:Int, indexHigh:Int, indexLow:Int, out:Bytes, opaque:Bool):Void
  {
    final r1:Int = (b0 >> 3) & 0xF;
    final g1:Int = ((b0 & 7) << 1) | ((b1 >> 4) & 1);
    final bl1:Int = (b1 & 8) | ((b1 & 3) << 1) | (b2 >> 7);
    final r2:Int = (b2 >> 3) & 0xF;
    final g2:Int = ((b2 & 7) << 1) | (b3 >> 7);
    final bl2:Int = (b3 >> 3) & 0xF;
    final first:Int = (r1 << 8) | (g1 << 4) | bl1;
    final second:Int = (r2 << 8) | (g2 << 4) | bl2;
    final distance:Int = ETC_DISTANCES[(b3 & 4) | ((b3 & 1) << 1) | (first >= second ? 1 : 0)];
    final paint:Array<Int> = [
      clamp(r1 * 17 + distance), clamp(g1 * 17 + distance), clamp(bl1 * 17 + distance),
      clamp(r1 * 17 - distance), clamp(g1 * 17 - distance), clamp(bl1 * 17 - distance),
      clamp(r2 * 17 + distance), clamp(g2 * 17 + distance), clamp(bl2 * 17 + distance),
      clamp(r2 * 17 - distance), clamp(g2 * 17 - distance), clamp(bl2 * 17 - distance)
    ];
    writePaint(paint, indexHigh, indexLow, out, opaque);
  }

  static function writePaint(paint:Array<Int>, indexHigh:Int, indexLow:Int, out:Bytes, opaque:Bool):Void
  {
    for (i in 0...16)
    {
      final x:Int = i >> 2;
      final y:Int = i & 3;
      final index:Int = (((indexHigh >> i) & 1) << 1) | ((indexLow >> i) & 1);
      final pixel:Int = (y * 4 + x) * 4;
      if (!opaque && index == 2)
      {
        out.set(pixel, 0);
        out.set(pixel + 1, 0);
        out.set(pixel + 2, 0);
        out.set(pixel + 3, 0);
        continue;
      }
      out.set(pixel, paint[index * 3]);
      out.set(pixel + 1, paint[index * 3 + 1]);
      out.set(pixel + 2, paint[index * 3 + 2]);
      out.set(pixel + 3, 255);
    }
  }

  static function decodeEtcPlanar(data:Bytes, at:Int, out:Bytes):Void
  {
    final b0:Int = data.get(at), b1:Int = data.get(at + 1), b2:Int = data.get(at + 2), b3:Int = data.get(at + 3);
    final b4:Int = data.get(at + 4), b5:Int = data.get(at + 5), b6:Int = data.get(at + 6), b7:Int = data.get(at + 7);
    final ro:Int = (b0 >> 1) & 0x3F;
    final go:Int = ((b0 & 1) << 6) | ((b1 >> 1) & 0x3F);
    final bo:Int = ((b1 & 1) << 5) | (b2 & 0x18) | ((b2 & 3) << 1) | (b3 >> 7);
    final rh:Int = (((b3 >> 2) & 0x1F) << 1) | (b3 & 1);
    final gh:Int = b4 >> 1;
    final bh:Int = ((b4 & 1) << 5) | (b5 >> 3);
    final rv:Int = ((b5 & 7) << 3) | (b6 >> 5);
    final gv:Int = ((b6 & 0x1F) << 2) | (b7 >> 6);
    final bv:Int = b7 & 0x3F;
    final r0:Int = expand6(ro), g0:Int = (go << 1) | (go >> 6), bl0:Int = expand6(bo);
    final rH:Int = expand6(rh), gH:Int = (gh << 1) | (gh >> 6), bH:Int = expand6(bh);
    final rV:Int = expand6(rv), gV:Int = (gv << 1) | (gv >> 6), bV:Int = expand6(bv);
    for (y in 0...4)
    {
      for (x in 0...4)
      {
        final pixel:Int = (y * 4 + x) * 4;
        out.set(pixel, clamp((x * (rH - r0) + y * (rV - r0) + 4 * r0 + 2) >> 2));
        out.set(pixel + 1, clamp((x * (gH - g0) + y * (gV - g0) + 4 * g0 + 2) >> 2));
        out.set(pixel + 2, clamp((x * (bH - bl0) + y * (bV - bl0) + 4 * bl0 + 2) >> 2));
        out.set(pixel + 3, 255);
      }
    }
  }
}

enum abstract BlockFormat(Int)
{
  var BC1;
  var BC1_ALPHA;
  var BC2;
  var BC3;
  var BC4;
  var BC5;
  var ETC1;
  var ETC2_RGB;
  var ETC2_RGB_A1;
  var ETC2_RGBA;
}
