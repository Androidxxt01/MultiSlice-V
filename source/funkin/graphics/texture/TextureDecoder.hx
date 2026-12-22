package funkin.graphics.texture;

import funkin.graphics.texture.BlockDecoder.BlockFormat;
import haxe.io.Bytes;

/**
 * Reads `.dds`, `.ktx` and `.ktx2` textures and turns them into RGBA8 pixels on the CPU.
 *
 * Supported inside them: uncompressed RGBA, BGRA, RGB and BGR, BC1 to BC5 (DXT1, DXT3, DXT5, ATI1, ATI2),
 * ETC1, ETC2 (RGB, punch-through alpha and RGBA with EAC alpha) and ASTC (native builds only).
 * Only the first mipmap of the first layer is used. Supercompressed KTX2 files (Basis, Zstandard) are not supported.
 */
class TextureDecoder
{
  static final KTX1_MAGIC:Array<Int> = [0xAB, 0x4B, 0x54, 0x58, 0x20, 0x31, 0x31, 0xBB, 0x0D, 0x0A, 0x1A, 0x0A];
  static final KTX2_MAGIC:Array<Int> = [0xAB, 0x4B, 0x54, 0x58, 0x20, 0x32, 0x30, 0xBB, 0x0D, 0x0A, 0x1A, 0x0A];

  /**
   * The file extensions this class reads.
   */
  public static final EXTENSIONS:Array<String> = ['dds', 'ktx', 'ktx2'];

  /**
   * Whether the bytes look like a texture this class reads.
   */
  public static function canDecode(bytes:Null<Bytes>):Bool
  {
    return bytes != null && (isDds(bytes) || startsWith(bytes, KTX1_MAGIC) || startsWith(bytes, KTX2_MAGIC));
  }

  /**
   * Reads the size and format without decoding, for logs and tools.
   */
  public static function describe(bytes:Null<Bytes>):Null<TextureLayout>
  {
    if (bytes == null) return null;
    if (isDds(bytes)) return readDds(bytes);
    if (startsWith(bytes, KTX1_MAGIC)) return readKtx1(bytes);
    if (startsWith(bytes, KTX2_MAGIC)) return readKtx2(bytes);
    return null;
  }

  /**
   * Decodes to RGBA8 pixels, row by row from the top.
   * @return The pixels and size, or `null` when the file or its format is not supported.
   */
  public static function decodePixels(bytes:Null<Bytes>):Null<{pixels:Bytes, width:Int, height:Int}>
  {
    final layout:Null<TextureLayout> = describe(bytes);
    if (bytes == null || layout == null || layout.width <= 0 || layout.height <= 0) return null;
    final pixels:Null<Bytes> = switch (layout.kind)
    {
      case BLOCK(format):
        BlockDecoder.decode(format, bytes, layout.offset, layout.width, layout.height);
      case RAW(channels, bgr):
        decodeRaw(bytes, layout.offset, layout.width, layout.height, channels, bgr, layout.rowPadding);
      case MASKED(bits, r, g, b, a):
        decodeMasked(bytes, layout.offset, layout.width, layout.height, bits, r, g, b, a);
      case ASTC(blockWidth, blockHeight):
        decodeAstc(bytes, layout.offset, layout.length, layout.width, layout.height, blockWidth, blockHeight);
      case UNSUPPORTED(_):
        null;
    }
    return pixels == null ? null : {pixels: pixels, width: layout.width, height: layout.height};
  }

  /**
   * Decodes into a Lime image.
   */
  public static function decode(bytes:Null<Bytes>):Null<lime.graphics.Image>
  {
    final result = decodePixels(bytes);
    if (result == null) return null;
    final buffer = new lime.graphics.ImageBuffer(lime.utils.UInt8Array.fromBytes(result.pixels), result.width, result.height);
    return new lime.graphics.Image(buffer, 0, 0, result.width, result.height);
  }

  static function isDds(bytes:Bytes):Bool
  {
    return bytes.length >= 128 && bytes.get(0) == 0x44 && bytes.get(1) == 0x44 && bytes.get(2) == 0x53 && bytes.get(3) == 0x20;
  }

  static function startsWith(bytes:Bytes, magic:Array<Int>):Bool
  {
    if (bytes.length < magic.length) return false;
    for (i in 0...magic.length)
      if (bytes.get(i) != magic[i]) return false;
    return true;
  }

  static function readDds(bytes:Bytes):Null<TextureLayout>
  {
    final height:Int = bytes.getInt32(12);
    final width:Int = bytes.getInt32(16);
    final pixelFlags:Int = bytes.getInt32(80);
    final fourCC:String = bytes.getString(84, 4);
    var offset:Int = 128;
    var kind:TextureKind = UNSUPPORTED('unknown DDS format');

    if ((pixelFlags & 0x4) != 0)
    {
      switch (fourCC)
      {
        case 'DXT1':
          kind = BLOCK(BC1_ALPHA);
        case 'DXT2' | 'DXT3':
          kind = BLOCK(BC2);
        case 'DXT4' | 'DXT5':
          kind = BLOCK(BC3);
        case 'ATI1' | 'BC4U':
          kind = BLOCK(BC4);
        case 'ATI2' | 'BC5U':
          kind = BLOCK(BC5);
        case 'DX10':
          if (bytes.length < 148) return null;
          offset = 148;
          kind = dxgiKind(bytes.getInt32(128));
        default:
          kind = UNSUPPORTED('DDS $fourCC');
      }
    }
    else if ((pixelFlags & 0x40) != 0)
    {
      final bits:Int = bytes.getInt32(88);
      final hasAlpha:Bool = (pixelFlags & 0x1) != 0;
      kind = MASKED(bits, bytes.getInt32(92), bytes.getInt32(96), bytes.getInt32(100), hasAlpha ? bytes.getInt32(104) : 0);
    }

    return {
      width: width,
      height: height,
      offset: offset,
      length: bytes.length - offset,
      kind: kind,
      rowPadding: 1,
      container: 'DDS'
    };
  }

  static function dxgiKind(format:Int):TextureKind
  {
    return switch (format)
    {
      case 28 | 29: RAW(4, false);
      case 87 | 91: RAW(4, true);
      case 71 | 72: BLOCK(BC1_ALPHA);
      case 74 | 75: BLOCK(BC2);
      case 77 | 78: BLOCK(BC3);
      case 80: BLOCK(BC4);
      case 83: BLOCK(BC5);
      case 98 | 99: UNSUPPORTED('BC7');
      case 95 | 96: UNSUPPORTED('BC6H');
      default: UNSUPPORTED('DXGI format $format');
    }
  }

  static function readKtx1(bytes:Bytes):Null<TextureLayout>
  {
    if (bytes.length < 68) return null;
    final bigEndian:Bool = bytes.get(12) == 0x04;
    inline function u32(at:Int):Int
      return bigEndian ? (bytes.get(at) << 24) | (bytes.get(at + 1) << 16) | (bytes.get(at + 2) << 8) | bytes.get(at + 3) : bytes.getInt32(at);
    final glType:Int = u32(16);
    final glFormat:Int = u32(24);
    final internalFormat:Int = u32(28);
    final width:Int = u32(36);
    final height:Int = u32(40);
    final keyValueBytes:Int = u32(60);
    final sizeAt:Int = 64 + keyValueBytes;
    if (sizeAt + 4 > bytes.length) return null;
    final imageSize:Int = u32(sizeAt);
    final offset:Int = sizeAt + 4;

    var kind:TextureKind = UNSUPPORTED('GL format 0x${StringTools.hex(internalFormat)}');
    if (glType == 0x1401 && (glFormat == 0x1908 || glFormat == 0x1907 || glFormat == 0x80E1))
    {
      kind = glFormat == 0x1908 ? RAW(4, false) : (glFormat == 0x80E1 ? RAW(4, true) : RAW(3, false));
    }
    else
    {
      final block:Null<BlockFormat> = glBlockFormat(internalFormat);
      if (block != null) kind = BLOCK(block);
      else
      {
        final astc:Null<Array<Int>> = glAstcBlock(internalFormat);
        if (astc != null) kind = ASTC(astc[0], astc[1]);
      }
    }

    return {
      width: width,
      height: height,
      offset: offset,
      length: imageSize,
      kind: kind,
      rowPadding: 4,
      container: 'KTX'
    };
  }

  static function glBlockFormat(format:Int):Null<BlockFormat>
  {
    return switch (format)
    {
      case 0x8D64: ETC1;
      case 0x9274 | 0x9275: ETC2_RGB;
      case 0x9276 | 0x9277: ETC2_RGB_A1;
      case 0x9278 | 0x9279: ETC2_RGBA;
      case 0x83F0 | 0x8C4C: BC1;
      case 0x83F1 | 0x8C4D: BC1_ALPHA;
      case 0x83F2 | 0x8C4E: BC2;
      case 0x83F3 | 0x8C4F: BC3;
      case 0x8DBB: BC4;
      case 0x8DBD: BC5;
      default: null;
    }
  }

  static final ASTC_BLOCKS:Array<Array<Int>> = [
    [4, 4], [5, 4], [5, 5], [6, 5], [6, 6], [8, 5], [8, 6], [8, 8], [10, 5], [10, 6], [10, 8], [10, 10], [12, 10], [12, 12]
  ];

  static function glAstcBlock(format:Int):Null<Array<Int>>
  {
    if (format >= 0x93B0 && format <= 0x93BD) return ASTC_BLOCKS[format - 0x93B0];
    if (format >= 0x93D0 && format <= 0x93DD) return ASTC_BLOCKS[format - 0x93D0];
    return null;
  }

  static function readKtx2(bytes:Bytes):Null<TextureLayout>
  {
    if (bytes.length < 104) return null;
    final vkFormat:Int = bytes.getInt32(12);
    final width:Int = bytes.getInt32(20);
    final height:Int = bytes.getInt32(24);
    final supercompression:Int = bytes.getInt32(44);
    final offset:Int = bytes.getInt32(80);
    final length:Int = bytes.getInt32(88);

    var kind:TextureKind = UNSUPPORTED('Vulkan format $vkFormat');
    if (supercompression != 0) kind = UNSUPPORTED(supercompression == 1 ? 'Basis supercompression' : 'supercompression $supercompression');
    else if (vkFormat == 37 || vkFormat == 43) kind = RAW(4, false);
    else if (vkFormat == 44 || vkFormat == 50) kind = RAW(4, true);
    else if (vkFormat == 23 || vkFormat == 29) kind = RAW(3, false);
    else if (vkFormat == 30 || vkFormat == 36) kind = RAW(3, true);
    else
    {
      final block:Null<BlockFormat> = switch (vkFormat)
      {
        case 131 | 132: BC1;
        case 133 | 134: BC1_ALPHA;
        case 135 | 136: BC2;
        case 137 | 138: BC3;
        case 139: BC4;
        case 141: BC5;
        case 147 | 148: ETC2_RGB;
        case 149 | 150: ETC2_RGB_A1;
        case 151 | 152: ETC2_RGBA;
        default: null;
      }
      if (block != null) kind = BLOCK(block);
      else if (vkFormat >= 157 && vkFormat <= 184)
      {
        final astc:Array<Int> = ASTC_BLOCKS[(vkFormat - 157) >> 1];
        kind = ASTC(astc[0], astc[1]);
      }
      else if (vkFormat == 145 || vkFormat == 146) kind = UNSUPPORTED('BC7');
    }

    return {
      width: width,
      height: height,
      offset: offset,
      length: length,
      kind: kind,
      rowPadding: 1,
      container: 'KTX2'
    };
  }

  static function decodeRaw(bytes:Bytes, offset:Int, width:Int, height:Int, channels:Int, bgr:Bool, rowPadding:Int):Null<Bytes>
  {
    var rowBytes:Int = width * channels;
    if (rowPadding > 1) rowBytes = Std.int((rowBytes + rowPadding - 1) / rowPadding) * rowPadding;
    if (offset + rowBytes * height > bytes.length) return null;
    final out:Bytes = Bytes.alloc(width * height * 4);
    for (y in 0...height)
    {
      var source:Int = offset + y * rowBytes;
      var target:Int = y * width * 4;
      for (_ in 0...width)
      {
        final a:Int = bytes.get(source);
        final b:Int = bytes.get(source + 1);
        final c:Int = bytes.get(source + 2);
        out.set(target, bgr ? c : a);
        out.set(target + 1, b);
        out.set(target + 2, bgr ? a : c);
        out.set(target + 3, channels == 4 ? bytes.get(source + 3) : 255);
        source += channels;
        target += 4;
      }
    }
    return out;
  }

  static function decodeMasked(bytes:Bytes, offset:Int, width:Int, height:Int, bits:Int, rMask:Int, gMask:Int, bMask:Int, aMask:Int):Null<Bytes>
  {
    final stride:Int = bits >> 3;
    if (stride < 1 || stride > 4 || offset + width * height * stride > bytes.length) return null;
    final out:Bytes = Bytes.alloc(width * height * 4);
    var source:Int = offset;
    for (i in 0...width * height)
    {
      var value:Int = 0;
      for (k in 0...stride)
        value |= bytes.get(source + k) << (8 * k);
      source += stride;
      out.set(i * 4, channel(value, rMask));
      out.set(i * 4 + 1, channel(value, gMask));
      out.set(i * 4 + 2, channel(value, bMask));
      out.set(i * 4 + 3, aMask == 0 ? 255 : channel(value, aMask));
    }
    return out;
  }

  static function channel(value:Int, mask:Int):Int
  {
    if (mask == 0) return 0;
    var shift:Int = 0;
    while (((mask >>> shift) & 1) == 0 && shift < 32)
      shift++;
    final max:Int = mask >>> shift;
    return Std.int(((value & mask) >>> shift) * 255 / max);
  }

  static function decodeAstc(bytes:Bytes, offset:Int, length:Int, width:Int, height:Int, blockWidth:Int, blockHeight:Int):Null<Bytes>
  {
    #if cpp
    if (offset + length > bytes.length) return null;
    final file:Bytes = Bytes.alloc(16 + length);
    file.set(0, 0x13);
    file.set(1, 0xAB);
    file.set(2, 0xA1);
    file.set(3, 0x5C);
    file.set(4, blockWidth);
    file.set(5, blockHeight);
    file.set(6, 1);
    file.set(7, width & 0xFF);
    file.set(8, (width >> 8) & 0xFF);
    file.set(9, (width >> 16) & 0xFF);
    file.set(10, height & 0xFF);
    file.set(11, (height >> 8) & 0xFF);
    file.set(12, (height >> 16) & 0xFF);
    file.set(13, 1);
    file.set(14, 0);
    file.set(15, 0);
    file.blit(16, bytes, offset, length);
    final image:Null<lime.graphics.Image> = funkin.graphics.texture.AstcDecoder.decode(file);
    if (image == null || image.buffer == null || image.buffer.data == null) return null;
    return image.buffer.data.toBytes();
    #else
    return null;
    #end
  }
}

typedef TextureLayout =
{
  var width:Int;
  var height:Int;
  var offset:Int;
  var length:Int;
  var kind:TextureKind;
  var rowPadding:Int;
  var container:String;
}

enum TextureKind
{
  BLOCK(format:BlockFormat);
  RAW(channels:Int, bgr:Bool);
  MASKED(bits:Int, r:Int, g:Int, b:Int, a:Int);
  ASTC(blockWidth:Int, blockHeight:Int);
  UNSUPPORTED(reason:String);
}
