package funkin.graphics.quality;

import flixel.text.FlxText;
import funkin.graphics.quality.GraphicsQuality.QualityPreset;
import openfl.display.RenderQuality;

/**
 * Applies the options that change how the finished picture looks: sharpening, smooth edges and sharp text.
 */
@:nullSafety
class ScreenQuality
{
  /**
   * Texts are drawn at most this many times bigger. Above it the difference is hard to see and the memory grows fast.
   */
  public static inline final MAX_TEXT_RESOLUTION:Float = 2;

  static var initialized:Bool = false;

  public static function init():Void
  {
    if (initialized) return;
    initialized = true;
    FlxG.signals.gameResized.add((_, _) -> applyText());
    apply();
  }

  public static function apply():Void
  {
    RenderQuality.mipmaps = Preferences.sharpDownscaling;
    RenderQuality.sharpness = Preferences.sharpening / 100;
    RenderQuality.antialiasing = Preferences.smoothEdges;
    applyUpscaling();
    applyText();
  }

  /**
   * How much detail sprites get back when they are drawn bigger than their picture.
   */
  static inline final UPSCALING:Float = 0.75;

  /**
   * Redraws sprites that are enlarged with a better curve, on devices whose GPU has room for it.
   */
  public static function applyUpscaling():Void
  {
    final wanted:Bool = !Preferences.lowQuality && !GraphicsQuality.emergency && Preferences.antialiasing && !Preferences.dynamicResolution
      && Preferences.detectedQuality == QualityPreset.HIGH;
    RenderQuality.upscaling = wanted ? UPSCALING : 0;
  }

  /**
   * Draws new texts with the pixels they really take on the screen. Texts already on screen change when they are drawn again.
   */
  public static function applyText():Void
  {
    var resolution:Float = 1;
    if (Preferences.sharpText && !Preferences.lowQuality && !GraphicsQuality.emergency && FlxG.scaleMode != null)
    {
      final scale:Float = Math.min(FlxG.scaleMode.scale.x, FlxG.scaleMode.scale.y);
      if (Math.isFinite(scale) && scale > 1.1) resolution = Math.min(scale, MAX_TEXT_RESOLUTION);
    }
    FlxText.defaultDrawResolution = resolution;
  }
}
