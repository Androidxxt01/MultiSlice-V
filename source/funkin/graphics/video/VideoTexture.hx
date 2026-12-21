package funkin.graphics.video;

import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import funkin.assets.Paths.AssetPath;
import funkin.graphics.video.platform.IPlatformVideo;
import openfl.display.BitmapData;

/**
 * Shows a video on any sprite: a stage prop, a character, a sprite on the HUD.
 * The video itself stays hidden and the sprite gets its picture, so the sprite keeps
 * its position, scale, shaders, blend and camera.
 *
 * ```haxe
 * var screen = new FunkinSprite(200, 100).makeSolidColor(1, 1, FlxColor.TRANSPARENT);
 * var texture = VideoTexture.attach(screen, Paths.video('stages/tv'), {loop: true, muted: true});
 * ```
 */
class VideoTexture
{
  /**
   * The video that feeds the sprite.
   */
  public var video(default, null):Null<IPlatformVideo>;

  /**
   * The sprite that shows the video.
   */
  public var target(default, null):Null<FlxSprite>;

  /**
   * Whether the sprite keeps the size it had before the video, instead of taking the size of the video.
   */
  public var keepSize:Bool = false;

  /**
   * Called when the video ends, unless it loops.
   */
  public var onFinished:Null<Void->Void> = null;

  /**
   * Pause the video while the sprite is invisible or off screen. Default `true`.
   */
  public var pauseWhenHidden:Bool = true;

  var graphic:Null<FlxGraphic> = null;
  var hiddenPaused:Bool = false;
  var lastBitmap:Null<BitmapData> = null;
  var savedWidth:Float = 0;
  var savedHeight:Float = 0;

  /**
   * Loads a video and shows it on a sprite. The texture is updated by `VideoManager`, so it keeps
   * running when the sprite is not updated, and it is paused with the game.
   * @return The texture, or `null` when the video could not be loaded.
   */
  public static function attach(target:FlxSprite, assetPath:AssetPath, ?options:VideoTextureOptions):Null<VideoTexture>
  {
    final texture:VideoTexture = new VideoTexture(target);
    if (!texture.load(assetPath, options)) return null;
    return texture;
  }

  public function new(target:FlxSprite)
  {
    this.target = target;
  }

  /**
   * Loads and starts a video.
   */
  public function load(assetPath:AssetPath, ?options:VideoTextureOptions):Bool
  {
    clearVideo();

    final current:Null<FlxSprite> = target;
    if (current == null) return false;

    keepSize = options?.keepSize ?? false;
    savedWidth = current.width;
    savedHeight = current.height;

    final loaded:Null<IPlatformVideo> = Videos.load(assetPath, finish, false);
    if (loaded == null) return false;

    video = loaded;
    loaded.setVideoLoop(options?.loop ?? false);
    loaded.setVideoVolume(options?.muted == true ? 0 : (options?.volume ?? 1));
    loaded.hideBitmap();

    if (options?.syncToSong == true)
    {
      final offset:Float = options?.songOffset ?? funkin.Conductor.instance.songPosition;
      loaded.syncVideoTo(() -> funkin.Conductor.instance.songPosition, offset,
        () -> funkin.play.PlayState.instance?.playbackRate ?? 1.0);
    }

    VideoManager.track(this);

    if (options?.autoPlay ?? true)
    {
      loaded.startPlayback();
      loaded.hideBitmap();
    }

    return true;
  }

  /**
   * Called every frame by `VideoManager`.
   */
  public function update(elapsed:Float):Void
  {
    final current:Null<IPlatformVideo> = video;
    if (current == null) return;

    current.getVideoSprite().update(elapsed);

    final sprite:Null<FlxSprite> = target;
    if (sprite == null || sprite.frames == null)
    {
      destroy();
      return;
    }
    if (!sprite.exists) return;

    if (pauseWhenHidden)
    {
      final hidden:Bool = !sprite.visible || sprite.alpha <= 0 || (lastBitmap != null && !sprite.isOnScreen());
      if (hidden && !hiddenPaused && current.isVideoPlaying())
      {
        hiddenPaused = true;
        current.pausePlayback();
      }
      else if (!hidden && hiddenPaused)
      {
        hiddenPaused = false;
        current.resumePlayback();
      }
    }

    final bitmap:Null<BitmapData> = current.getVideoBitmap();
    if (bitmap != null && bitmap != lastBitmap) applyBitmap(sprite, bitmap);
  }

  function applyBitmap(sprite:FlxSprite, bitmap:BitmapData):Void
  {
    lastBitmap = bitmap;

    final previous:Null<FlxGraphic> = graphic;
    final created:FlxGraphic = FlxGraphic.fromBitmapData(bitmap, false, null, false);
    created.persist = true;
    graphic = created;

    sprite.loadGraphic(created);

    if (keepSize && savedWidth > 1 && savedHeight > 1)
    {
      sprite.setGraphicSize(savedWidth, savedHeight);
    }

    sprite.updateHitbox();

    if (previous != null && previous != created)
    {
      previous.persist = false;
      previous.destroy();
    }
  }

  public function play():Void
  {
    video?.startPlayback();
    video?.hideBitmap();
  }

  public function pause():Void
  {
    video?.pausePlayback();
  }

  public function resume():Void
  {
    video?.resumePlayback();
  }

  /**
   * Stops the video and clears the picture of the sprite.
   */
  public function stop():Void
  {
    final hadVideo:Bool = video != null;
    clearVideo();
    VideoManager.untrack(this);

    final sprite:Null<FlxSprite> = target;
    if (hadVideo && sprite != null && sprite.frames != null && graphic != null && sprite.graphic == graphic)
    {
      sprite.makeGraphic(1, 1, flixel.util.FlxColor.TRANSPARENT);
    }

    releaseGraphic();
  }

  function releaseGraphic():Void
  {
    final previous:Null<FlxGraphic> = graphic;
    graphic = null;
    if (previous != null)
    {
      previous.persist = false;
      previous.destroy();
    }
  }

  function finish():Void
  {
    if (onFinished != null) onFinished();
  }

  function clearVideo():Void
  {
    final current:Null<IPlatformVideo> = video;
    video = null;
    lastBitmap = null;
    if (current != null) current.getVideoSprite().destroy();
  }

  /**
   * Stops the video and forgets the sprite.
   */
  public function destroy():Void
  {
    stop();
    target = null;
  }
}

/**
 * Settings for `VideoTexture`.
 */
typedef VideoTextureOptions =
{
  /**
   * Start again when the video ends. Default `false`.
   */
  var ?loop:Bool;

  /**
   * No sound. Default `false`.
   */
  var ?muted:Bool;

  /**
   * Volume from `0` to `1`. Default `1`.
   */
  var ?volume:Float;

  /**
   * Keep the size the sprite had instead of taking the size of the video. Default `false`.
   */
  var ?keepSize:Bool;

  /**
   * Follow the song position. Default `false`.
   */
  var ?syncToSong:Bool;

  /**
   * Song position in milliseconds where the video starts. Default: now.
   */
  var ?songOffset:Float;

  /**
   * Start playing right away. Default `true`.
   */
  var ?autoPlay:Bool;
}
