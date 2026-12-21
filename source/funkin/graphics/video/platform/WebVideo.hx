package funkin.graphics.video.platform;

#if html5
import flixel.FlxSprite;
import funkin.graphics.video.FlxVideo;
import openfl.display.BitmapData;

/**
 * HTML5 implementation of a video.
 */
class WebVideo extends FlxVideo implements IPlatformVideo
{
  /**
   * Loads the video and hides it to be ready to play later.
   * @param assetPath Path to the video asset.
   */
  public function loadAsset(assetPath:AssetPath, finishCallback:Void->Void):Bool
  {
    this.zIndex = 0;
    this.finishCallback = finishCallback;

    loadVideo(assetPath.toString());

    pausePlayback();
    hideBitmap();

    return true;
  }

  /**
   * Plays the video.
   */
  public function startPlayback():Void
  {
    playVideo();
    showBitmap();
  }

  /**
   * Restarts the video.
   */
  public function restartPlayback():Void
  {
    restartVideo();
    resumeVideo();
  }

  /**
   * Pauses the video.
   */
  public function pausePlayback():Void
  {
    pauseVideo();
  }

  /**
   * Resumes the video.
   */
  public function resumePlayback():Void
  {
    resumeVideo();
  }

  /**
   * Hides the video.
   */
  public function hideBitmap():Void
  {
    visible = false;
  }

  /**
   * Shows the video.
   */
  public function showBitmap():Void
  {
    visible = true;
  }

  public function getVideoTime():Float
  {
    return getTime();
  }

  public function getVideoLength():Float
  {
    return getLength();
  }

  public function seekVideo(milliseconds:Float):Void
  {
    seekTo(milliseconds);
  }

  public function setVideoVolume(volume:Float):Void
  {
    videoVolume = volume;
  }

  public function setVideoLoop(loop:Bool):Void
  {
    setLoop(loop);
  }

  public function skipVideo():Void
  {
    setLoop(false);
    finishVideo();
  }

  public function isVideoPlaying():Bool
  {
    return playing();
  }

  public function getVideoBitmap():Null<BitmapData>
  {
    return videoBitmap();
  }

  public function getVideoSprite():FlxSprite
  {
    return this;
  }

  public function syncVideoTo(source:Null<Void->Float>, offset:Float = 0, ?rateSource:Void->Float):Void
  {
    syncTo(source, offset);
  }
}
#end
