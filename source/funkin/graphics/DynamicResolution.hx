package funkin.graphics;

import flixel.FlxG;
import openfl.geom.Matrix;

/**
 * Lowers the resolution the game draws at while the framerate is below the target, and raises it back
 * once it recovers. The game is drawn into a smaller texture and stretched to the window, which saves GPU time
 * on fill-heavy scenes. At full resolution nothing extra happens.
 */
class DynamicResolution
{
  /**
   * Turns the automatic scaling on or off. Off goes back to full resolution.
   */
  public static var enabled(default, set):Bool = false;

  /**
   * The lowest resolution scale it goes down to.
   */
  public static var minScale:Float = 0.6;

  /**
   * How much the scale changes in one step.
   */
  public static var step:Float = 0.1;

  /**
   * Below this share of the target framerate, the scale goes down.
   */
  public static var lowRatio:Float = 0.85;

  /**
   * Above this share of the target framerate, the scale goes back up.
   */
  public static var highRatio:Float = 0.97;

  /**
   * Seconds the framerate must stay low before the scale goes down.
   */
  public static var downDelay:Float = 1.5;

  /**
   * Seconds the framerate must stay high before the scale goes up.
   */
  public static var upDelay:Float = 4;

  /**
   * The resolution scale used right now, `1` is full resolution.
   */
  public static var scale(default, null):Float = 1;

  /**
   * The smoothed framerate it measured.
   */
  public static var measuredFps(default, null):Float = 0;

  static var hooked:Bool = false;
  static var lowTime:Float = 0;
  static var highTime:Float = 0;
  static var lastStamp:Float = 0;
  static final matrix:Matrix = new Matrix();

  /**
   * Starts it with the saved setting.
   */
  public static function init():Void
  {
    enabled = Preferences.dynamicResolution;
  }

  /**
   * Sets the scale by hand. `1` turns the downscaling off.
   */
  public static function setScale(value:Float):Void
  {
    final clamped:Float = Math.max(minScale, Math.min(1, value));
    if (Math.abs(clamped - scale) < 0.001) return;
    scale = clamped;
    applyScale();
  }

  /**
   * Goes to the lowest scale right away, for example when memory runs out.
   */
  public static function dropToMinimum():Void
  {
    hook();
    setScale(minScale);
  }

  static function set_enabled(value:Bool):Bool
  {
    enabled = value;
    lowTime = 0;
    highTime = 0;
    if (value) hook();
    else if (!funkin.graphics.GraphicsQuality.emergency) setScale(1);
    return value;
  }

  static function hook():Void
  {
    if (hooked) return;
    hooked = true;
    lastStamp = haxe.Timer.stamp();
    FlxG.signals.postUpdate.add(update);
    FlxG.signals.focusGained.add(() -> {
      lastStamp = haxe.Timer.stamp();
      lowTime = 0;
      highTime = 0;
    });
  }

  static function update():Void
  {
    final now:Float = haxe.Timer.stamp();
    final delta:Float = now - lastStamp;
    lastStamp = now;
    if (!enabled || delta <= 0 || delta > 0.5) return;

    final fps:Float = 1 / delta;
    measuredFps = measuredFps <= 0 ? fps : measuredFps + (fps - measuredFps) * 0.1;
    final target:Float = Math.max(30, FlxG.drawFramerate);

    if (measuredFps < target * lowRatio)
    {
      lowTime += delta;
      highTime = 0;
      if (lowTime >= downDelay && scale > minScale)
      {
        lowTime = 0;
        setScale(scale - step);
      }
    }
    else if (measuredFps > target * highRatio)
    {
      highTime += delta;
      lowTime = 0;
      if (highTime >= upDelay && scale < 1 && !funkin.graphics.GraphicsQuality.emergency)
      {
        highTime = 0;
        setScale(scale + step);
      }
    }
    else
    {
      lowTime = 0;
      highTime = 0;
    }
  }

  static function applyScale():Void
  {
    final game = FlxG.game;
    if (game == null) return;
    if (scale >= 0.999)
    {
      game.cacheAsBitmapMatrix = null;
      game.cacheAsBitmap = false;
      return;
    }
    matrix.identity();
    matrix.scale(scale, scale);
    game.cacheAsBitmapMatrix = matrix;
    game.cacheAsBitmap = true;
  }
}
