package funkin.graphics.video;

import flixel.FlxSprite;
import funkin.assets.Paths.AssetPath;
import funkin.graphics.shaders.ChromaKeyShader;
import funkin.graphics.video.platform.IPlatformVideo;
import funkin.play.PlayState;

/**
 * Keeps track of videos playing inside the game, outside of cutscenes: videos on stage layers,
 * on the HUD, and videos shown on other sprites with `VideoTexture`.
 * It pauses them with the game, keeps hidden ones running and cleans them up on state switches.
 *
 * ```haxe
 * VideoManager.play('tv', Paths.video('stages/static'), {layer: STAGE, zIndex: 50, loop: true, muted: true});
 * VideoManager.play('flash', Paths.video('songs/flash'), {layer: HUD, syncToSong: true, chromaKey: 0xFF00FF00});
 * VideoManager.stop('tv');
 * ```
 */
class VideoManager
{
  /**
   * Whether gameplay videos are allowed. Turn it off on weak devices.
   */
  public static var enabled:Bool = true;

  static var initialized:Bool = false;
  static var named:Map<String, IPlatformVideo> = [];
  static var textures:Array<VideoTexture> = [];
  static var pausedByGame:Array<IPlatformVideo> = [];
  static var gamePaused:Bool = false;

  /**
   * Plays a video on a gameplay layer. A video with the same id is replaced.
   * @return The video, or `null` when it could not be played.
   */
  public static function play(id:String, assetPath:AssetPath, ?options:GameplayVideoOptions):Null<IPlatformVideo>
  {
    init();
    stop(id);

    if (!enabled) return null;

    final state:Null<PlayState> = PlayState.instance;
    final layer:GameplayVideoLayer = options?.layer ?? STAGE;
    final fit:Bool = options?.fitToScreen ?? (layer == HUD || layer == SCREEN);

    final video:Null<IPlatformVideo> = Videos.load(assetPath, () -> onVideoFinished(id), fit);
    if (video == null) return null;

    final sprite:FlxSprite = video.getVideoSprite();
    sprite.scrollFactor.set(options?.scrollX ?? (layer == STAGE ? 1 : 0), options?.scrollY ?? (layer == STAGE ? 1 : 0));
    sprite.alpha = options?.alpha ?? 1;
    sprite.zIndex = options?.zIndex ?? 0;
    if (options?.x != null) sprite.x = options.x;
    if (options?.y != null) sprite.y = options.y;
    if (options?.scale != null) sprite.scale.set(options.scale, options.scale);
    @:privateAccess if (options?.blend != null) sprite.blend = openfl.display.BlendMode.fromString(options.blend);
    if (options?.chromaKey != null) sprite.shader = new ChromaKeyShader(options.chromaKey);

    video.setPauseWhenHidden(options?.pauseWhenHidden ?? (layer == STAGE));
    video.setVideoLoop(options?.loop ?? false);
    video.setVideoVolume(options?.muted == true ? 0 : (options?.volume ?? 1));

    if (options?.syncToSong == true)
    {
      final offset:Float = options?.songOffset ?? funkin.Conductor.instance.songPosition;
      video.syncVideoTo(() -> funkin.Conductor.instance.songPosition, offset, () -> PlayState.instance?.playbackRate ?? 1.0);
    }

    if (!addToLayer(sprite, layer, state))
    {
      sprite.destroy();
      return null;
    }

    named.set(id, video);
    video.startPlayback();
    return video;
  }

  /**
   * Stops a video started with `play` and removes it.
   */
  public static function stop(id:String):Void
  {
    final video:Null<IPlatformVideo> = named.get(id);
    if (video == null) return;

    named.remove(id);
    pausedByGame.remove(video);

    final sprite:FlxSprite = video.getVideoSprite();
    final state:Null<PlayState> = PlayState.instance;
    if (state != null)
    {
      state.currentStage?.remove(sprite, true);
      state.remove(sprite, true);
    }
    sprite.destroy();
  }

  /**
   * @return The video started with `play` under this id, or `null`.
   */
  public static function get(id:String):Null<IPlatformVideo>
  {
    return named.get(id);
  }

  /**
   * @return The ids of the videos started with `play`.
   */
  public static function ids():Array<String>
  {
    return [for (id in named.keys()) id];
  }

  /**
   * Stops every video started with `play` and every `VideoTexture`.
   */
  public static function stopAll():Void
  {
    for (id in ids())
      stop(id);
    for (texture in textures.copy())
      texture.destroy();
    textures = [];
    pausedByGame = [];
  }

  /**
   * Starts updating a `VideoTexture`. Called by the texture itself.
   */
  public static function track(texture:VideoTexture):Void
  {
    init();
    if (!textures.contains(texture)) textures.push(texture);
  }

  /**
   * Stops updating a `VideoTexture`. Called by the texture itself.
   */
  public static function untrack(texture:VideoTexture):Void
  {
    textures.remove(texture);
    final video:Null<IPlatformVideo> = texture.video;
    if (video != null) pausedByGame.remove(video);
  }

  static function addToLayer(sprite:FlxSprite, layer:GameplayVideoLayer, state:Null<PlayState>):Bool
  {
    switch (layer)
    {
      case STAGE:
        if (state == null || state.currentStage == null) return false;
        state.currentStage.add(sprite);
        state.currentStage.refresh();
      case HUD:
        if (state == null) return false;
        sprite.cameras = [state.camHUD];
        state.add(sprite);
      case SCREEN:
        if (state == null) return false;
        sprite.cameras = [state.camCutscene];
        state.add(sprite);
      case STATE:
        FlxG.state.add(sprite);
    }
    return true;
  }

  static function onVideoFinished(id:String):Void
  {
    FlxG.signals.postUpdate.addOnce(() -> stop(id));
  }

  static function init():Void
  {
    if (initialized) return;
    initialized = true;

    FlxG.signals.postUpdate.add(update);
    FlxG.signals.preStateSwitch.add(onStateSwitch);
  }

  static function onStateSwitch():Void
  {
    named = [];
    pausedByGame = [];
    gamePaused = false;
    for (texture in textures.copy())
      texture.destroy();
    textures = [];
  }

  static function update():Void
  {
    final paused:Bool = isGamePaused();

    if (paused != gamePaused)
    {
      gamePaused = paused;
      if (paused) pauseAll();
      else
        resumeAll();
    }

    if (paused) return;

    for (texture in textures.copy())
      texture.update(FlxG.elapsed);
  }

  static function isGamePaused():Bool
  {
    final state:Null<PlayState> = PlayState.instance;
    if (state == null || FlxG.state != state) return false;
    return state.gameplayState?.isGamePaused ?? false;
  }

  static function pauseAll():Void
  {
    final videos:Array<IPlatformVideo> = [for (video in named) video];
    for (texture in textures)
      if (texture.video != null) videos.push(texture.video);

    for (video in videos)
    {
      if (!video.isVideoPlaying()) continue;
      video.pausePlayback();
      pausedByGame.push(video);
    }
  }

  static function resumeAll():Void
  {
    for (video in pausedByGame)
      video.resumePlayback();
    pausedByGame = [];
  }
}

/**
 * Where a gameplay video is drawn.
 */
enum abstract GameplayVideoLayer(String) from String to String
{
  /**
   * Inside the stage, sorted by `zIndex` with the props and characters.
   */
  var STAGE = 'stage';

  /**
   * On the HUD camera, above the notes.
   */
  var HUD = 'hud';

  /**
   * On the cutscene camera, above everything.
   */
  var SCREEN = 'screen';

  /**
   * Added to the current state, outside of gameplay.
   */
  var STATE = 'state';
}

/**
 * Settings for `VideoManager.play`.
 */
typedef GameplayVideoOptions =
{
  var ?layer:GameplayVideoLayer;
  var ?x:Float;
  var ?y:Float;
  var ?scale:Float;
  var ?scrollX:Float;
  var ?scrollY:Float;
  var ?alpha:Float;
  var ?zIndex:Int;
  var ?blend:String;
  var ?loop:Bool;
  var ?muted:Bool;
  var ?volume:Float;

  /**
   * Scale to fit the screen. Default `true` on the HUD and screen layers.
   */
  var ?fitToScreen:Bool;

  /**
   * Follow the song position, pausing and catching up with it.
   */
  var ?syncToSong:Bool;

  /**
   * Song position in milliseconds where the video starts. Default: now.
   */
  var ?songOffset:Float;

  /**
   * Color removed with a chroma key, like `0xFF00FF00` for a green screen.
   */
  var ?chromaKey:Int;

  /**
   * Pause the video while it is off screen or invisible. Default `true` on the stage layer.
   */
  var ?pauseWhenHidden:Bool;
}
