package funkin.play.cutscene;

import flixel.util.FlxColor;
import funkin.play.cutscene.type.CutsceneType;
import funkin.modding.events.ScriptEvent;
import funkin.graphics.FunkinSprite;
import funkin.graphics.video.VideoControls;
import funkin.graphics.video.Videos;
import funkin.graphics.video.platform.IPlatformVideo;
import funkin.play.components.Subtitles;

/**
 * A cutscene that plays one video, or several in a row.
 * It shows subtitles from an `.srt` file with the same name as each video, a progress bar,
 * and lets the player hold the accept button to skip. When a video cannot be played,
 * an image with the same name is shown for a moment instead.
 */
class VideoCutscene extends Cutscene
{
  /**
   * Seconds a fallback image stays on screen when its video cannot be played.
   */
  public static var fallbackImageTime:Float = 3;

  /**
   * A map of resolved scripted classes by cutscene id.
   */
  public static var resolvedScriptedClasses:Map<String, Null<String>> = [];

  /**
   * The video playing right now.
   */
  public var video:IPlatformVideo;

  /**
   * Asset path of the first video.
   */
  public var assetPath:AssetPath;

  /**
   * Every video of this cutscene, in order.
   */
  public var entries(default, null):Array<AssetPath> = [];

  /**
   * Which video is playing, starting at `0`.
   */
  public var currentIndex(default, null):Int = 0;

  /**
   * Whether holding the accept button skips the cutscene.
   */
  public var skippable:Bool = true;

  /**
   * The progress bar and hold-to-skip controls.
   */
  public var controls(default, null):Null<VideoControls>;

  /**
   * The subtitles of the video playing right now.
   */
  public var subtitles(default, null):Null<Subtitles>;

  var fallbackSprite:Null<FunkinSprite> = null;
  var prepared:Null<IPlatformVideo> = null;
  var preparedIndex:Int = -1;
  var fallbackTimer:Float = -1;
  var cutscenePaused:Bool = false;
  var started:Bool = false;
  var ending:Bool = false;

  public function new(id:String, assetPath:AssetPath, ?chain:Array<AssetPath>, skippable:Bool = true)
  {
    super(id);

    this.assetPath = assetPath;
    this.skippable = skippable;

    if (assetPath == null)
    {
      FlxG.log.warn('Input is not a valid AssetPath, did you call Paths.video()?');
      return;
    }

    entries = [assetPath];
    if (chain != null)
    {
      for (entry in chain)
        if (entry != null) entries.push(entry);
    }

    if (Videos.resolve(assetPath) == null && Videos.fallbackImage(assetPath) == null)
    {
      funkin.util.system.WindowUtil.showError('Error loading video', 'Video file does not exist: ${assetPath.toString()}');
    }
  }

  override public function onCreate(event:ScriptEvent):Void
  {
    super.onCreate(event);

    final blackScreen:FunkinSprite = new FunkinSprite(-200, -200).makeSolidColor(FlxG.width * 2, FlxG.height * 2, FlxColor.BLACK);
    blackScreen.scrollFactor.set(0, 0);
    add(blackScreen);

    if (entries.length == 0)
    {
      finishLater();
      return;
    }

    loadEntry(0);
  }

  override public function onCutsceneStart(event:CutsceneScriptEvent):Void
  {
    super.onCutsceneStart(event);

    cutscenePaused = false;

    if (restarting)
    {
      if (currentIndex != 0) loadEntry(0);
      else if (video != null) video.restartPlayback();
      startEntry();
      return;
    }

    startEntry();
  }

  override public function onCutscenePause(event:CutsceneScriptEvent):Void
  {
    super.onCutscenePause(event);

    cutscenePaused = true;
    if (video != null) video.pausePlayback();
    if (controls != null) controls.paused = true;
  }

  override public function onCutsceneResume(event:CutsceneScriptEvent):Void
  {
    super.onCutsceneResume(event);

    cutscenePaused = false;
    if (video != null) video.resumePlayback();
    if (controls != null) controls.paused = false;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (!started || cutscenePaused || fallbackTimer < 0) return;

    fallbackTimer -= elapsed;
    if (fallbackTimer < 0) nextEntry();
  }

  function loadEntry(index:Int):Void
  {
    clearEntry();

    currentIndex = index;
    final entry:AssetPath = entries[index];

    final loaded:Null<IPlatformVideo> = takePrepared(index) ?? Videos.load(entry, onEntryFinished, true);
    if (loaded == null)
    {
      showFallback(entry);
      return;
    }

    video = loaded;
    final sprite = loaded.getVideoSprite();
    add(sprite);

    if (Preferences.subtitles)
    {
      final srt:Null<AssetPath> = Videos.subtitlesFor(entry);
      if (srt != null)
      {
        final text:Subtitles = new Subtitles(0, 40);
        text.scrollFactor.set(0, 0);
        if (text.assignSubtitlesToTime(srt, () -> video != null ? video.getVideoTime() : 0))
        {
          subtitles = text;
          add(text);
        }
        else
        {
          text.destroy();
        }
      }
    }

    if (controls == null)
    {
      final created:VideoControls = new VideoControls(loaded, skippable);
      created.onSkip.add(onHoldSkip);
      controls = created;
    }
    else
    {
      remove(controls, true);
      controls.video = loaded;
      controls.resetSkip();
    }
    add(controls);

    if (index + 1 < entries.length) prepareEntry(index + 1);
  }

  function prepareEntry(index:Int):Void
  {
    releasePrepared();
    final next:Null<IPlatformVideo> = Videos.load(entries[index], onEntryFinished, true);
    if (next == null) return;
    next.hideBitmap();
    prepared = next;
    preparedIndex = index;
  }

  function takePrepared(index:Int):Null<IPlatformVideo>
  {
    if (prepared == null || preparedIndex != index)
    {
      releasePrepared();
      return null;
    }

    final result:IPlatformVideo = prepared;
    prepared = null;
    preparedIndex = -1;
    return result;
  }

  function releasePrepared():Void
  {
    final old:Null<IPlatformVideo> = prepared;
    prepared = null;
    preparedIndex = -1;
    if (old != null) old.getVideoSprite().destroy();
  }

  override public function destroy():Void
  {
    releasePrepared();
    super.destroy();
  }

  function startEntry():Void
  {
    started = true;

    if (video != null)
    {
      video.startPlayback();
    }
    else if (fallbackSprite == null)
    {
      finishLater();
    }
  }

  function showFallback(entry:AssetPath):Void
  {
    final image:Null<AssetPath> = Videos.fallbackImage(entry);
    if (image == null)
    {
      fallbackTimer = 0;
      return;
    }

    final sprite:FunkinSprite = new FunkinSprite();
    sprite.loadTexture(image.toString());
    final scale:Float = Math.min(FlxG.width / Math.max(1, sprite.frameWidth), FlxG.height / Math.max(1, sprite.frameHeight));
    sprite.setGraphicSize(sprite.frameWidth * scale, sprite.frameHeight * scale);
    sprite.updateHitbox();
    sprite.screenCenter();
    sprite.scrollFactor.set(0, 0);
    add(sprite);

    fallbackSprite = sprite;
    fallbackTimer = fallbackImageTime;
  }

  function onEntryFinished():Void
  {
    FlxG.signals.postUpdate.addOnce(nextEntry);
  }

  function nextEntry():Void
  {
    if (ending) return;

    fallbackTimer = -1;

    if (currentIndex + 1 < entries.length)
    {
      loadEntry(currentIndex + 1);
      if (started) startEntry();
      return;
    }

    finishLater();
  }

  function onHoldSkip():Void
  {
    if (!skippable || ending) return;
    if (video != null) video.pausePlayback();
    skipCutscene();
  }

  function finishLater():Void
  {
    if (ending) return;
    ending = true;
    FlxG.signals.postUpdate.addOnce(endCutscene);
  }

  function clearEntry():Void
  {
    fallbackTimer = -1;

    final previous:Null<IPlatformVideo> = video;
    video = null;
    if (previous != null)
    {
      final sprite = previous.getVideoSprite();
      remove(sprite, true);
      sprite.destroy();
    }

    if (subtitles != null)
    {
      remove(subtitles, true);
      subtitles.destroy();
      subtitles = null;
    }

    if (fallbackSprite != null)
    {
      remove(fallbackSprite, true);
      fallbackSprite.destroy();
      fallbackSprite = null;
    }
  }

  override public function prepareRestart():Void
  {
    super.prepareRestart();
    ending = false;
  }

  override public function updateChildren():Void
  {
    for (child in children)
    {
      if (child != null && child.exists && child.cameras != cameras) child.cameras = cameras;
    }
  }

  /**
   * @return Whether a video cutscene is currently playing.
   */
  public function isPlaying():Bool
  {
    return video != null || fallbackSprite != null;
  }

  override public function toString():String
  {
    return 'Video Cutscene($cutsceneId)';
  }

  override public function getType():CutsceneType
  {
    return CutsceneType.VIDEO;
  }
}
