package funkin.util.logging;

import flixel.graphics.FlxGraphic;
import openfl.display.BitmapData;

/**
 * Brings textures back after the GPU loses its context, which happens on some phones when the game
 * goes to the background or the driver resets.
 *
 * Textures that still have their pixels in memory upload again by themselves. Textures kept only on the GPU
 * are lost with the context, so their images are loaded again from their files.
 */
class GpuRecovery
{
  /**
   * Turn off to skip reloading textures.
   */
  public static var enabled:Bool = true;

  /**
   * How many times the context was lost since the game started.
   */
  public static var losses(default, null):Int = 0;

  /**
   * How many textures were loaded again after the last loss.
   */
  public static var lastReloaded(default, null):Int = 0;

  static var started:Bool = false;
  static var lost:Bool = false;

  public static function init():Void
  {
    if (started) return;
    started = true;
    final window = lime.app.Application.current?.window;
    if (window == null) return;
    window.onRenderContextLost.add(onLost);
    window.onRenderContextRestored.add(_ -> onRestored());
  }

  static function onLost():Void
  {
    lost = true;
    losses++;
    FreezeWatchdog.suspend(true);
  }

  static function onRestored():Void
  {
    FreezeWatchdog.suspend(false);
    if (!lost || !enabled) return;
    lost = false;
    lastReloaded = reloadGpuOnlyTextures();
    if (lastReloaded > 0) AntiCrash.notify('The graphics driver restarted, $lastReloaded textures were loaded again');
  }

  /**
   * Loads again every cached texture that only lived on the GPU.
   * @return How many were loaded again.
   */
  public static function reloadGpuOnlyTextures():Int
  {
    var count:Int = 0;
    @:privateAccess
    final staged = funkin.assets.cache.FunkinBitmapFrontend.instance.stagedFlxGraphic;
    for (key in staged.keys())
    {
      final graphic:Null<FlxGraphic> = staged.get(key, false);
      if (graphic == null || graphic.bitmap == null) continue;
      if (graphic.bitmap.image != null) continue;
      if (!openfl.utils.Assets.exists(key, IMAGE)) continue;
      try
      {
        final bitmap:Null<BitmapData> = openfl.utils.Assets.getBitmapData(key, false, true, true);
        if (bitmap == null) continue;
        graphic.bitmap = bitmap;
        count++;
      }
      catch (e:Dynamic)
      {
        trace('GpuRecovery: could not reload $key: $e');
      }
    }
    return count;
  }
}
