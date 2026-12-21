package funkin.graphics.video.platform;

#if hxvlc
import flixel.FlxSprite;
import funkin.graphics.video.FunkinVideoSprite;
import openfl.display.BitmapData;

/**
 * HxVlc implementation of a video.
 */
class NativeVideo extends FunkinVideoSprite implements IPlatformVideo
{
  /**
   * Default audio and subtitle language.
   */
  @:noCompletion
  public static final DEFAULT_LANGUAGE:String = 'English';

  public var fitToScreen:Bool = true;

  var finishCallback:Null<Void->Void> = null;
  var finished:Bool = false;

  /**
   * Loads the video and hides it to be ready to play later.
   * @param assetPath Path to the video asset.
   */
  public function loadAsset(assetPath:AssetPath, finishCallback:Void->Void):Bool
  {
    zIndex = 0;
    this.finishCallback = finishCallback;
    finished = false;

    if (bitmap == null)
    {
      trace('Could not load native video!');
      return false;
    }

    bitmap.onVideoFormatSetup.add(onFormatReady);
    bitmap.onEncounteredError.add(onVideoError);
    bitmap.onEndReached.add(onVideoEnded);

    if (!precache(assetPath.toString(), getVideoFileOptions()))
    {
      FlxG.log.warn('Could not load native video ${assetPath.toString()}');
      return false;
    }

    return true;
  }

  function onFormatReady():Void
  {
    if (!fitToScreen || bitmap == null || bitmap.bitmapData == null) return;

    final scale:Float = Math.min(FlxG.width / bitmap.bitmapData.width, FlxG.height / bitmap.bitmapData.height);

    setGraphicSize(bitmap.bitmapData.width * scale, bitmap.bitmapData.height * scale);
    updateHitbox();
    screenCenter();
  }

  function onVideoError(message:String):Void
  {
    FlxG.log.warn('Video error: $message');
    FlxG.signals.postUpdate.addOnce(finishNow);
  }

  function onVideoEnded():Void
  {
    if (loop) return;
    FlxG.signals.postUpdate.addOnce(finishNow);
  }

  function finishNow():Void
  {
    if (finished) return;
    finished = true;
    if (finishCallback != null) finishCallback();
  }

  /**
   * Gets options for loading the video file.
   */
  function getVideoFileOptions():Array<String>
  {
    #if FEATURE_VIDEO_SUBTITLES
    final fileOptions:Array<String> = [];

    if (Preferences.subtitles)
    {
      fileOptions.push(':sub-language=$DEFAULT_LANGUAGE');
    }
    else
    {
      fileOptions.push(':sub-language=none');
    }

    fileOptions.push(':audio-language=$DEFAULT_LANGUAGE');

    return fileOptions;
    #end

    return [];
  }

  /**
   * Plays the video.
   */
  public function startPlayback():Void
  {
    if (bitmap == null)
    {
      return;
    }

    finished = false;
    play();
    showBitmap();
  }

  /**
   * Restarts the video.
   */
  public function restartPlayback():Void
  {
    if (bitmap == null)
    {
      return;
    }

    finished = false;
    bitmap.time = 0;
    resume();
  }

  /**
   * Pauses the video.
   */
  public function pausePlayback():Void
  {
    if (bitmap == null)
    {
      return;
    }

    pause();
  }

  /**
   * Resumes the video.
   */
  public function resumePlayback():Void
  {
    if (bitmap == null)
    {
      return;
    }

    resume();
  }

  /**
   * Hides the video.
   */
  public function hideBitmap():Void
  {
    if (bitmap == null)
    {
      return;
    }

    visible = false;
  }

  /**
   * Shows the video.
   */
  public function showBitmap():Void
  {
    if (bitmap == null)
    {
      return;
    }

    visible = true;
  }

  public function getVideoTime():Float
  {
    return time;
  }

  public function getVideoLength():Float
  {
    return length;
  }

  public function seekVideo(milliseconds:Float):Void
  {
    if (bitmap == null) return;
    time = Math.max(0, milliseconds);
  }

  public function setVideoVolume(volume:Float):Void
  {
    this.volume = volume;
  }

  public function setVideoLoop(loop:Bool):Void
  {
    this.loop = loop;
  }

  public function skipVideo():Void
  {
    loop = false;
    if (bitmap != null) bitmap.stop();
    finishNow();
  }

  public function isVideoPlaying():Bool
  {
    return isPlaying;
  }

  public function getVideoBitmap():Null<BitmapData>
  {
    return bitmap?.bitmapData;
  }

  public function getVideoSprite():FlxSprite
  {
    return this;
  }

  public function syncVideoTo(source:Null<Void->Float>, offset:Float = 0, ?rateSource:Void->Float):Void
  {
    if (source == null)
    {
      stopSync();
      return;
    }

    syncTo(source, offset, rateSource);
  }
}
#end
