package funkin.graphics.video;

import flixel.FlxSprite;
import funkin.graphics.video.platform.IPlatformVideo;
import openfl.display.BitmapData;

#if hxvlc
/**
 * The one video class of the game. It plays videos with hxvlc on native builds, with the browser on
 * the web, and on builds without video it finishes right away, so callers never need `#if` checks.
 *
 * ```haxe
 * var video = FunkinVideo.fromPath(Paths.video('cutscenes/intro'), () -> startSong());
 * if (video != null) add(video);
 * ```
 */
class FunkinVideo extends FunkinVideoSprite implements IPlatformVideo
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
   * Makes a video, loads it and starts it.
   * @return The video, or `null` when it could not be loaded.
   */
  public static function fromPath(assetPath:AssetPath, ?onFinished:Void->Void, fitToScreen:Bool = true):Null<FunkinVideo>
  {
    final video:FunkinVideo = new FunkinVideo();
    video.fitToScreen = fitToScreen;
    if (!video.loadAsset(assetPath, onFinished ?? () -> {}))
    {
      video.destroy();
      return null;
    }
    video.startPlayback();
    return video;
  }

  public function new(x:Float = 0, y:Float = 0)
  {
    super(x, y);
    quality = VideoSettings.quality;
  }

  /**
   * Loads the video and hides it to be ready to play later.
   * @param assetPath Path to the video asset.
   */
  public function loadAsset(assetPath:AssetPath, finishCallback:Void->Void):Bool
  {
    zIndex = 0;
    this.finishCallback = finishCallback;
    finished = false;

    if (bitmap == null) return false;

    bitmap.onVideoFormatSetup.add(onFormatReady);
    bitmap.onEncounteredError.add(onVideoError);
    bitmap.onEndReached.add(onVideoEnded);
    bitmap.onOpening.add(applyTrackSettings);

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
    if (loop || loopStart >= 0) return;
    FlxG.signals.postUpdate.addOnce(finishNow);
  }

  function finishNow():Void
  {
    if (finished) return;
    finished = true;
    if (finishCallback != null) finishCallback();
  }

  function applyTrackSettings():Void
  {
    if (bitmap == null) return;
    final language:String = VideoSettings.audioLanguage;
    if (language.length > 0) bitmap.selectAudioLanguage(language);
  }

  /**
   * Gets options for loading the video file.
   */
  function getVideoFileOptions():Array<String>
  {
    final fileOptions:Array<String> = [];

    #if FEATURE_VIDEO_SUBTITLES
    fileOptions.push(Preferences.subtitles ? ':sub-language=$DEFAULT_LANGUAGE' : ':sub-language=none');
    #end

    final language:String = VideoSettings.audioLanguage;
    fileOptions.push(':audio-language=${language.length > 0 ? language : DEFAULT_LANGUAGE}');

    return fileOptions;
  }

  public function startPlayback():Void
  {
    if (bitmap == null) return;

    finished = false;
    play();
    showBitmap();
  }

  public function restartPlayback():Void
  {
    if (bitmap == null) return;

    finished = false;
    bitmap.time = 0;
    resume();
  }

  public function pausePlayback():Void
  {
    if (bitmap != null) pause();
  }

  public function resumePlayback():Void
  {
    if (bitmap != null) resume();
  }

  public function hideBitmap():Void
  {
    visible = false;
  }

  public function showBitmap():Void
  {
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
    if (bitmap != null) time = Math.max(0, milliseconds);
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
    clearLoopRange();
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

  public function setPauseWhenHidden(value:Bool):Void
  {
    pauseWhenHidden = value;
  }

  public function selectAudioLanguage(language:String):Bool
  {
    return bitmap != null && bitmap.selectAudioLanguage(language);
  }

  public function setEmbeddedSubtitles(enabled:Bool):Void
  {
    if (bitmap != null) bitmap.subtitlesEnabled = enabled;
  }
}
#elseif html5
/**
 * The one video class of the game. It plays videos with hxvlc on native builds, with the browser on
 * the web, and on builds without video it finishes right away, so callers never need `#if` checks.
 */
class FunkinVideo extends FlxVideo implements IPlatformVideo
{
  /**
   * Default audio and subtitle language.
   */
  @:noCompletion
  public static final DEFAULT_LANGUAGE:String = 'English';

  var hiddenPaused:Bool = false;
  var pauseWhenHidden:Bool = false;

  /**
   * Makes a video, loads it and starts it.
   * @return The video, or `null` when it could not be loaded.
   */
  public static function fromPath(assetPath:AssetPath, ?onFinished:Void->Void, fitToScreen:Bool = true):Null<FunkinVideo>
  {
    final video:FunkinVideo = new FunkinVideo();
    video.fitToScreen = fitToScreen;
    if (!video.loadAsset(assetPath, onFinished ?? () -> {}))
    {
      video.destroy();
      return null;
    }
    video.startPlayback();
    return video;
  }

  public function loadAsset(assetPath:AssetPath, finishCallback:Void->Void):Bool
  {
    this.zIndex = 0;
    this.finishCallback = finishCallback;

    loadVideo(assetPath.toString());

    pausePlayback();
    hideBitmap();

    return true;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (!pauseWhenHidden) return;

    final hidden:Bool = !visible || alpha <= 0 || !isOnScreen();
    if (hidden && !hiddenPaused && playing())
    {
      hiddenPaused = true;
      pauseVideo();
    }
    else if (!hidden && hiddenPaused)
    {
      hiddenPaused = false;
      resumeVideo();
    }
  }

  public function startPlayback():Void
  {
    playVideo();
    showBitmap();
  }

  public function restartPlayback():Void
  {
    restartVideo();
    resumeVideo();
  }

  public function pausePlayback():Void
  {
    pauseVideo();
  }

  public function resumePlayback():Void
  {
    resumeVideo();
  }

  public function hideBitmap():Void
  {
    visible = false;
  }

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

  public function setPauseWhenHidden(value:Bool):Void
  {
    pauseWhenHidden = value;
  }

  public function selectAudioLanguage(language:String):Bool
  {
    return false;
  }

  public function setEmbeddedSubtitles(enabled:Bool):Void {}
}
#else
/**
 * The one video class of the game. This build has no video playback, so every video finishes right
 * away and callers keep working.
 */
class FunkinVideo extends FlxSprite implements IPlatformVideo
{
  /**
   * Default audio and subtitle language.
   */
  @:noCompletion
  public static final DEFAULT_LANGUAGE:String = 'English';

  public var fitToScreen:Bool = true;

  var finishCallback:Null<Void->Void> = null;

  /**
   * Always `null`, since this build cannot play videos.
   */
  public static function fromPath(assetPath:AssetPath, ?onFinished:Void->Void, fitToScreen:Bool = true):Null<FunkinVideo>
  {
    if (onFinished != null) FlxG.signals.postUpdate.addOnce(onFinished);
    return null;
  }

  public function new(x:Float = 0, y:Float = 0)
  {
    super(x, y);
    makeGraphic(1, 1, 0x00000000);
  }

  public function loadAsset(assetPath:AssetPath, finishCallback:Void->Void):Bool
  {
    this.finishCallback = finishCallback;
    return false;
  }

  public function startPlayback():Void
  {
    if (finishCallback != null) FlxG.signals.postUpdate.addOnce(finishCallback);
  }

  public function restartPlayback():Void {}

  public function pausePlayback():Void {}

  public function resumePlayback():Void {}

  public function hideBitmap():Void
  {
    visible = false;
  }

  public function showBitmap():Void
  {
    visible = true;
  }

  public function getVideoTime():Float
  {
    return 0;
  }

  public function getVideoLength():Float
  {
    return 0;
  }

  public function seekVideo(milliseconds:Float):Void {}

  public function setVideoVolume(volume:Float):Void {}

  public function setVideoLoop(loop:Bool):Void {}

  public function skipVideo():Void
  {
    if (finishCallback != null) finishCallback();
  }

  public function isVideoPlaying():Bool
  {
    return false;
  }

  public function getVideoBitmap():Null<BitmapData>
  {
    return null;
  }

  public function getVideoSprite():FlxSprite
  {
    return this;
  }

  public function syncVideoTo(source:Null<Void->Float>, offset:Float = 0, ?rateSource:Void->Float):Void {}

  public function setPauseWhenHidden(value:Bool):Void {}

  public function selectAudioLanguage(language:String):Bool
  {
    return false;
  }

  public function setEmbeddedSubtitles(enabled:Bool):Void {}
}
#end
