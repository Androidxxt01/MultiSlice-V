package funkin.graphics.video;

/**
 * The video options of the player, turned into what the video player needs.
 */
class VideoSettings
{
  /**
   * The names shown in the Options menu, with the saved value of each.
   */
  public static final QUALITY_CHOICES:Map<String, String> = [
    'Auto' => 'auto',
    'Low' => 'low',
    'Balanced' => 'balanced',
    'High' => 'high',
    'Ultra' => 'ultra'
  ];

  /**
   * The names shown in the Options menu for the audio language, with the saved value of each.
   */
  public static final LANGUAGE_CHOICES:Map<String, String> = [
    'Default' => '',
    'English' => 'English',
    'Portuguese' => 'Portuguese',
    'Spanish' => 'Spanish',
    'Japanese' => 'Japanese'
  ];

  #if hxvlc
  /**
   * The decoder quality to use, with `auto` picked from the device.
   */
  public static var quality(get, never):hxvlc.util.VideoQuality;

  static function get_quality():hxvlc.util.VideoQuality
  {
    final saved:String = Preferences.videoQuality;
    if (saved == 'auto' || saved.length == 0)
    {
      final ram:Int = lime.system.Hardware.systemRAM;
      return hxvlc.util.VideoQuality.auto(ram > 0 ? ram : null);
    }
    return hxvlc.util.VideoQuality.fromString(saved);
  }
  #end

  /**
   * The preferred audio language of videos, or an empty string for each video's default.
   */
  public static var audioLanguage(get, never):String;

  static function get_audioLanguage():String
  {
    return Preferences.videoAudioLanguage ?? '';
  }
}
