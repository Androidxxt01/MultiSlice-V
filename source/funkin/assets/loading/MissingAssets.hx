package funkin.assets.loading;

import flixel.FlxG;
import flixel.graphics.FlxGraphic;
import flixel.util.FlxSignal.FlxTypedSignal;
import openfl.display.BitmapData;

using StringTools;

/**
 * Keeps a list of assets the game asked for but could not find, and makes a placeholder image
 * so a missing texture shows up as a pink and black checkerboard instead of nothing.
 *
 * ```haxe
 * trace(MissingAssets.report());
 * ```
 */
class MissingAssets
{
  /**
   * Show the checkerboard where a missing texture should be.
   */
  public static var showPlaceholders:Bool = true;

  /**
   * Turn off to stop recording.
   */
  public static var enabled:Bool = true;

  /**
   * The most different paths kept. Older ones are dropped first.
   */
  public static var limit:Int = 500;

  /**
   * Dispatched the first time each missing path is recorded, with the path and what kind of asset it is.
   */
  public static final onMissing:FlxTypedSignal<(path:String, kind:String) -> Void> = new FlxTypedSignal();

  static final entries:Map<String, MissingEntry> = [];
  static final order:Array<String> = [];
  static var placeholderBitmap:Null<BitmapData> = null;
  static var placeholderGraphicCache:Null<FlxGraphic> = null;
  #if target.threaded
  static final mutex:sys.thread.Mutex = new sys.thread.Mutex();
  #end

  /**
   * Records a missing asset.
   * @param path The asset path that was not found.
   * @param kind What it was meant to be, like `image`, `sound` or `text`.
   */
  public static function record(path:String, kind:String = 'file'):Void
  {
    if (!enabled || path == null || path.length == 0) return;
    var isNew:Bool = false;
    lock();
    var entry:Null<MissingEntry> = entries.get(path);
    if (entry == null)
    {
      entry = {
        path: path,
        kind: kind,
        count: 0,
        state: currentStateName(),
        firstTime: haxe.Timer.stamp()
      };
      entries.set(path, entry);
      order.push(path);
      isNew = true;
      while (order.length > limit)
        entries.remove(order.shift());
    }
    entry.count++;
    unlock();
    if (isNew) onMissing.dispatch(path, kind);
  }

  /**
   * Every missing asset recorded so far, oldest first.
   */
  public static function list():Array<MissingEntry>
  {
    lock();
    final result:Array<MissingEntry> = [];
    for (path in order)
    {
      final entry:Null<MissingEntry> = entries.get(path);
      if (entry != null) result.push(entry);
    }
    unlock();
    return result;
  }

  /**
   * How many different assets are missing.
   */
  public static function count():Int
  {
    return order.length;
  }

  /**
   * Whether this path was recorded as missing.
   */
  public static function isMissing(path:String):Bool
  {
    return entries.exists(path);
  }

  /**
   * A readable list of the missing assets, grouped by the state that asked for them.
   */
  public static function report():String
  {
    final all:Array<MissingEntry> = list();
    if (all.length == 0) return 'No missing assets.';
    final groups:Map<String, Array<MissingEntry>> = [];
    final groupOrder:Array<String> = [];
    for (entry in all)
    {
      final group:String = entry.state;
      if (!groups.exists(group))
      {
        groups.set(group, []);
        groupOrder.push(group);
      }
      groups.get(group).push(entry);
    }
    final lines:Array<String> = ['${all.length} missing assets:'];
    for (group in groupOrder)
    {
      lines.push('[$group]');
      for (entry in groups.get(group))
        lines.push('  ${entry.kind} ${entry.path} (x${entry.count})');
    }
    return lines.join('\n');
  }

  /**
   * Forgets every recorded asset.
   */
  public static function clear():Void
  {
    lock();
    entries.clear();
    order.resize(0);
    unlock();
  }

  /**
   * A 64x64 pink and black checkerboard.
   */
  public static function placeholder():BitmapData
  {
    if (placeholderBitmap == null)
    {
      final size:Int = 64;
      final cell:Int = 16;
      final bitmap:BitmapData = new BitmapData(size, size, true, 0xFF000000);
      for (y in 0...Std.int(size / cell))
        for (x in 0...Std.int(size / cell))
          if ((x + y) % 2 == 0) bitmap.fillRect(new openfl.geom.Rectangle(x * cell, y * cell, cell, cell), 0xFFFF00DC);
      placeholderBitmap = bitmap;
    }
    return placeholderBitmap;
  }

  /**
   * The checkerboard as a FlxGraphic that is never destroyed.
   */
  public static function placeholderGraphic():FlxGraphic
  {
    if (placeholderGraphicCache == null || placeholderGraphicCache.bitmap == null)
    {
      final graphic:FlxGraphic = FlxGraphic.fromBitmapData(placeholder(), false, 'missing_asset_placeholder', true);
      graphic.persist = true;
      graphic.destroyOnNoUse = false;
      placeholderGraphicCache = graphic;
    }
    return placeholderGraphicCache;
  }

  static function currentStateName():String
  {
    final state:Null<flixel.FlxState> = FlxG.state;
    return state == null ? 'boot' : Type.getClassName(Type.getClass(state)) ?? 'unknown';
  }

  static inline function lock():Void
  {
    #if target.threaded
    mutex.acquire();
    #end
  }

  static inline function unlock():Void
  {
    #if target.threaded
    mutex.release();
    #end
  }
}

typedef MissingEntry =
{
  var path:String;
  var kind:String;
  var count:Int;
  var state:String;
  var firstTime:Float;
}
