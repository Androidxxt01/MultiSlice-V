package funkin.util.logging;

import flixel.FlxG;
import funkin.memory.MemoryManager;

/**
 * Steps in when memory runs low, before the system closes the game.
 *
 * - High pressure: forgets cached paths and drops the images used longest ago.
 * - Critical pressure: also turns on the graphics emergency mode (low quality, no shaders, lowest resolution)
 *   and tells the player. It turns off by itself once memory stays normal for `recoverAfter` seconds.
 */
class LowMemoryGuard
{
  /**
   * Turn off to let memory run out without help.
   */
  public static var enabled:Bool = true;

  /**
   * Seconds of normal memory before the emergency mode turns off.
   */
  public static var recoverAfter:Float = 20;

  /**
   * How many times it had to step in.
   */
  public static var interventions(default, null):Int = 0;

  static var normalTime:Float = 0;
  static var started:Bool = false;

  public static function init():Void
  {
    if (started) return;
    started = true;
    MemoryManager.onPressureChange.add(onPressure);
    FlxG.signals.postUpdate.add(update);
  }

  static function onPressure(pressure:MemoryPressure):Void
  {
    if (!enabled) return;
    if ((pressure : Int) >= (HIGH : Int)) relieve((pressure : Int) >= (CRITICAL : Int));
    if ((pressure : Int) >= (CRITICAL : Int) && !funkin.graphics.quality.GraphicsQuality.emergency)
    {
      funkin.graphics.quality.GraphicsQuality.setEmergency(true);
      AntiCrash.notify('Memory is almost full, effects were turned down to keep the game running');
    }
  }

  /**
   * Frees what can be freed without stopping the game.
   * @param aggressive Drop more cached images.
   */
  public static function relieve(aggressive:Bool):Void
  {
    interventions++;
    try
    {
      funkin.assets.Paths.clearCache();
      final cache = funkin.assets.cache.FunkinAssetCache.instance;
      final current:Float = cache.imageMemoryMB();
      if (current > 0) cache.enforceMemoryBudget(current * (aggressive ? 0.5 : 0.75));
    }
    catch (e:Dynamic)
    {
      trace('LowMemoryGuard: could not free memory: $e');
    }
  }

  static function update():Void
  {
    if (!funkin.graphics.quality.GraphicsQuality.emergency) return;
    if (MemoryManager.pressure == NORMAL)
    {
      normalTime += FlxG.elapsed;
      if (normalTime >= recoverAfter)
      {
        normalTime = 0;
        funkin.graphics.quality.GraphicsQuality.setEmergency(false);
        AntiCrash.notify('Memory recovered, effects are back');
      }
    }
    else
      normalTime = 0;
  }
}
