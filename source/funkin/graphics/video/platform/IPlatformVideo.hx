package funkin.graphics.video.platform;

import flixel.FlxSprite;
import openfl.display.BitmapData;

/**
 * Interface for shared functions between platform specific video methods.
 */
interface IPlatformVideo
{
  /**
   * Whether the video is scaled to fit the screen and centered once its size is known.
   * Turn it off before loading for videos placed in stages or on other sprites.
   */
  public var fitToScreen:Bool;

  /**
   * Loads the video and hides it to be ready to play later.
   * @param assetPath Path to the video asset.
   * @param finishCallback The callback to play on playback end.
   */
  public function loadAsset(assetPath:AssetPath, finishCallback:Void->Void):Bool;

  /**
   * Plays the video.
   * Loads it if it weren't preloaded already.
   */
  public function startPlayback():Void;

  /**
   * Restarts the video.
   */
  public function restartPlayback():Void;

  /**
   * Pauses the video.
   */
  public function pausePlayback():Void;

  /**
   * Resumes the video.
   */
  public function resumePlayback():Void;

  /**
   * Hides the video.
   */
  public function hideBitmap():Void;

  /**
   * Shows the video.
   */
  public function showBitmap():Void;

  /**
   * @return Current position of the video in milliseconds.
   */
  public function getVideoTime():Float;

  /**
   * @return Length of the video in milliseconds, or `0` while it is not known yet.
   */
  public function getVideoLength():Float;

  /**
   * Moves the video to a position in milliseconds.
   */
  public function seekVideo(milliseconds:Float):Void;

  /**
   * Sets the volume of the video, from `0` to `1`. The game volume is applied on top.
   */
  public function setVideoVolume(volume:Float):Void;

  /**
   * Makes the video start again when it ends instead of finishing.
   */
  public function setVideoLoop(loop:Bool):Void;

  /**
   * Ends the video right away and calls the finish callback.
   */
  public function skipVideo():Void;

  /**
   * @return Whether the video is playing right now.
   */
  public function isVideoPlaying():Bool;

  /**
   * @return The picture of the video, or `null` before the first frame.
   */
  public function getVideoBitmap():Null<BitmapData>;

  /**
   * @return The sprite that shows the video.
   */
  public function getVideoSprite():FlxSprite;

  /**
   * Keeps the video in step with a clock, like the song position.
   * @param source Returns the clock time in milliseconds. `null` stops following.
   * @param offset Clock time where the video starts.
   * @param rateSource Returns how fast the clock runs.
   */
  public function syncVideoTo(source:Null<Void->Float>, offset:Float = 0, ?rateSource:Void->Float):Void;

  /**
   * Pauses the video while its sprite is invisible or off screen, and plays it again when it shows up.
   */
  public function setPauseWhenHidden(value:Bool):Void;

  /**
   * Picks the audio track whose name contains `language`, like `English` or `pt`.
   * @return Whether a matching track was found. Always `false` on the web.
   */
  public function selectAudioLanguage(language:String):Bool;

  /**
   * Shows or hides the subtitles inside the video file. Does nothing on the web.
   */
  public function setEmbeddedSubtitles(enabled:Bool):Void;
}
