package funkin.ui.debug.shader;

import flixel.math.FlxRandom;
import openfl.display.BitmapData;
import openfl.utils.ByteArray;

class ShaderTextures
{
  public static final NAMES:Array<String> = ['Noise', 'Soft Noise', 'Gradient', 'Checker', 'White', 'Black'];

  static final SIZE:Int = 256;

  static final cache:Map<String, BitmapData> = [];

  public static function get(name:String):BitmapData
  {
    final known:Null<BitmapData> = cache.get(name);
    if (known != null) return known;
    final made:BitmapData = make(name);
    cache.set(name, made);
    return made;
  }

  public static function add(name:String, bitmap:BitmapData):Void
  {
    cache.set(name, bitmap);
  }

  static function make(name:String):BitmapData
  {
    return switch (name)
    {
      case 'Noise':
        final random:FlxRandom = new FlxRandom(1234);
        paint((_, _) -> 0xFF000000 | random.int(0, 0xFFFFFF));
      case 'Soft Noise':
        final random:FlxRandom = new FlxRandom(4321);
        final layers:Array<Array<Float>> = [for (cells in [8, 16, 32]) [for (_ in 0...cells * cells) random.float()]];
        paint((x, y) ->
        {
          var value:Float = 0;
          var weight:Float = 0.57;
          for (i in 0...layers.length)
          {
            value += smooth(layers[i], 8 << i, x, y) * weight;
            weight *= 0.5;
          }
          return gray(value);
        });
      case 'Gradient': paint((x, y) -> 0xFF000000 | (x << 16) | (y << 8) | ((x + y) >> 1));
      case 'Checker': paint((x, y) -> ((x >> 5) + (y >> 5)) % 2 == 0 ? 0xFFFFFFFF : 0xFF202020);
      case 'Black': new BitmapData(4, 4, false, 0xFF000000);
      default: new BitmapData(4, 4, false, 0xFFFFFFFF);
    }
  }

  static function paint(pixel:Int->Int->Int):BitmapData
  {
    final bitmap:BitmapData = new BitmapData(SIZE, SIZE, false, 0xFFFFFFFF);
    final bytes:ByteArray = new ByteArray(SIZE * SIZE * 4);
    bytes.endian = BIG_ENDIAN;
    for (y in 0...SIZE)
      for (x in 0...SIZE) bytes.writeInt(pixel(x, y));
    bytes.position = 0;
    bitmap.setPixels(bitmap.rect, bytes);
    return bitmap;
  }

  static function smooth(cells:Array<Float>, count:Int, x:Int, y:Int):Float
  {
    final fx:Float = x * count / SIZE;
    final fy:Float = y * count / SIZE;
    final x0:Int = Std.int(fx);
    final y0:Int = Std.int(fy);
    final x1:Int = (x0 + 1) % count;
    final y1:Int = (y0 + 1) % count;
    var tx:Float = fx - x0;
    var ty:Float = fy - y0;
    tx = tx * tx * (3 - 2 * tx);
    ty = ty * ty * (3 - 2 * ty);
    final top:Float = cells[y0 * count + x0] * (1 - tx) + cells[y0 * count + x1] * tx;
    final bottom:Float = cells[y1 * count + x0] * (1 - tx) + cells[y1 * count + x1] * tx;
    return top * (1 - ty) + bottom * ty;
  }

  static inline function gray(value:Float):Int
  {
    final level:Int = Std.int(Math.max(0, Math.min(255, value * 255)));
    return 0xFF000000 | (level << 16) | (level << 8) | level;
  }
}
