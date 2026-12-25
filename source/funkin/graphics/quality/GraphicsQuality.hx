package funkin.graphics.quality;

import funkin.util.macro.ConsoleMacro.ConsoleClass;

/**
 * Picks graphics settings that fit the device, from its GPU, memory and driver limits.
 *
 * The detection runs once on the first launch (`autoApplyOnce`), and again whenever the player asks for it.
 * `emergency` turns heavy effects off for a while when memory runs out, without touching the saved settings.
 */
class GraphicsQuality implements ConsoleClass
{
  /**
   * While `true`, low quality is used and shaders are off, whatever the saved settings say.
   * Set by the low memory guard, cleared when memory recovers.
   */
  public static var emergency(default, null):Bool = false;

  /**
   * The preset that fits this device.
   */
  public static function detect():QualityPreset
  {
    GpuInfo.collect();
    #if mobile
    var preset:QualityPreset = switch (funkin.util.mobile.DeviceTierUtil.tier)
    {
      case LOW: LOW;
      case MID: MEDIUM;
      case HIGH: HIGH;
    }
    #else
    var preset:QualityPreset = desktopGpuPreset(GpuInfo.renderer.toLowerCase(), GpuInfo.vendor.toLowerCase());
    #end
    if (GpuInfo.maxTextureSize > 0 && GpuInfo.maxTextureSize < 4096) preset = LOW;
    else if (GpuInfo.isGLES && GpuInfo.majorVersion > 0 && GpuInfo.majorVersion < 3) preset = lower(preset);
    if (!GpuInfo.supportsHighpFragment) preset = lower(preset);
    return preset;
  }

  /**
   * Changes the saved graphics settings to a preset.
   */
  public static function apply(preset:QualityPreset):Void
  {
    switch (preset)
    {
      case LOW:
        Preferences.lowQuality = true;
        Preferences.shaders = false;
        Preferences.antialiasing = false;
        Preferences.dynamicResolution = true;
        Preferences.spriteQuality = 'low';
      case MEDIUM:
        Preferences.lowQuality = false;
        Preferences.shaders = true;
        Preferences.antialiasing = true;
        Preferences.dynamicResolution = true;
        Preferences.spriteQuality = 'balanced';
      case HIGH:
        Preferences.lowQuality = false;
        Preferences.shaders = true;
        Preferences.antialiasing = true;
        Preferences.dynamicResolution = false;
        Preferences.spriteQuality = 'high';
    }
    Preferences.detectedQuality = preset;
    ScreenQuality.applyUpscaling();
  }

  /**
   * Detects and applies a preset the first time the game runs on this device.
   * Players who already changed their graphics settings keep them. Needs the window and its GPU to be ready.
   */
  public static function autoApplyOnce():Void
  {
    if (Preferences.detectedQuality != null) return;
    try
    {
      final preset:QualityPreset = detect();
      final options = funkin.save.Save.instance?.options;
      final alreadySet:Bool = options != null && (options.lowQuality != null || options.shaders != null || options.antialiasing != null);
      if (alreadySet)
      {
        Preferences.detectedQuality = preset;
        trace('GraphicsQuality: $preset fits ${GpuInfo.renderer}, keeping the settings the player already has');
        return;
      }
      apply(preset);
      trace('GraphicsQuality: picked $preset for ${GpuInfo.renderer}');
    }
    catch (e:Dynamic)
    {
      trace('GraphicsQuality: detection failed: $e');
    }
  }

  /**
   * Detects and applies a preset now.
   * @return The preset that was applied.
   */
  public static function redetect():QualityPreset
  {
    final preset:QualityPreset = detect();
    apply(preset);
    return preset;
  }

  /**
   * Turns the emergency mode on or off. While it is on, low quality is used, shaders are off
   * and the dynamic resolution goes down to its lowest step.
   */
  public static function setEmergency(value:Bool):Void
  {
    if (emergency == value) return;
    emergency = value;
    if (value) DynamicResolution.dropToMinimum();
    else DynamicResolution.enabled = Preferences.dynamicResolution;
    ScreenQuality.applyUpscaling();
    ScreenQuality.applyText();
  }

  static function lower(preset:QualityPreset):QualityPreset
  {
    return switch (preset)
    {
      case HIGH: MEDIUM;
      default: LOW;
    }
  }

  static function desktopGpuPreset(renderer:String, vendor:String):QualityPreset
  {
    if (renderer.length == 0) return HIGH;
    if (renderer.indexOf('llvmpipe') >= 0 || renderer.indexOf('softpipe') >= 0 || renderer.indexOf('swiftshader') >= 0
      || renderer.indexOf('gdi generic') >= 0 || renderer.indexOf('microsoft basic') >= 0)
      return LOW;
    if (renderer.indexOf('intel') >= 0 || vendor.indexOf('intel') >= 0)
    {
      if (renderer.indexOf('arc') >= 0) return HIGH;
      if (renderer.indexOf('iris') >= 0 || renderer.indexOf('uhd') >= 0) return MEDIUM;
      return LOW;
    }
    final oldGeforce:EReg = ~/geforce (gt |gts |gtx )?[2-9][0-9]{2}m?\b/;
    if (oldGeforce.match(renderer)) return LOW;
    final oldRadeon:EReg = ~/radeon (hd )?[2-7][0-9]{3}\b/;
    if (oldRadeon.match(renderer)) return LOW;
    if (renderer.indexOf('radeon') >= 0 && (renderer.indexOf('vega') >= 0 || renderer.indexOf('graphics') >= 0)) return MEDIUM;
    if (renderer.indexOf('mali') >= 0 || renderer.indexOf('adreno') >= 0 || renderer.indexOf('powervr') >= 0) return MEDIUM;
    return HIGH;
  }
}

enum abstract QualityPreset(String) from String to String
{
  var LOW = 'low';
  var MEDIUM = 'medium';
  var HIGH = 'high';
}
