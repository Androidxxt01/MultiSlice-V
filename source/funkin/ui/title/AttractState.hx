package funkin.ui.title;

import funkin.ui.MusicBeatState;
import funkin.ui.scaling.FullScreenScaleMode;
import flixel.FlxG;
import flixel.math.FlxMath;
import flixel.util.FlxColor;
import flixel.addons.display.FlxRadialGauge;
import funkin.ui.transition.Transition;
import funkin.graphics.video.FunkinVideo;
#if FEATURE_TOUCH_CONTROLS
import funkin.util.input.TouchUtil;
#end
//
// ~PATHS~
//
import funkin.assets.Assets;
import funkin.assets.Paths.AssetPath;
import funkin.assets.Paths.AnimateAtlasAssetPathBuilder;
import funkin.assets.Paths.MusicAssetPathBuilder;
import funkin.assets.paths.ValidatedPaths as Paths;
import funkin.assets.Paths as NewPaths;

/**
 * After 40 seconds of inactivity on the title screen,
 * the game will enter the Attract state, as a reference to physical arcade machines.
 *
 * In the current version, this just plays generic game/merch trailers,
 * but this can be updated to include gameplay footage, or something more elaborate.
 */
class AttractState extends MusicBeatState
{
  /**
   * The videos that can be played by the Attract state.
   * @param path The path to the video to play.
   * This used
   */
  static final VIDEO_PATHS:Array<AssetPath> = [
    NewPaths.video('ui/title/attract/rift-collab-trailer'),
    NewPaths.video('ui/title/attract/mobile-release'),
    NewPaths.video('ui/title/attract/boyfriend-everywhere')
  ];

  /**
   * We used to play videos with a random weight, but now we use a pre-determined order.
   */
  static var nextVideoToPlay:Int = 0;

  /**
   * Duration you need to touch for to skip the video.
   */
  static final HOLD_TIME:Float = 1.5;

  var pie:FlxRadialGauge;
  var holdDelta:Float = 0;

  /**
   * Return a list of all AssetPaths that this substate depends on to load.
   * This gets called AFTER the chart gets loaded manually.
   * @param type The type of AssetPath to return a list of paths for.
   * @param params The parameters to use when constructing the Controls Scheme Menu.
   * @return The assets that the loading screen should cache.
   */
  public static function queryAssets(type:AssetType):Array<AssetPath>
  {
    switch (type)
    {
      case VIDEO:
        return VIDEO_PATHS;

      default:
        return [];
    }
  }

  override public function create():Void
  {
    // Pause existing music.
    if (FlxG.sound.music != null)
    {
      FlxG.sound.music.destroy();
      FlxG.sound.music = null;
    }

    playVideo(getVideoPath());

    pie = new FlxRadialGauge();
    pie.makeShapeGraphic(CIRCLE, 40, 20, FlxColor.WHITE);
    pie.replaceColor(FlxColor.BLACK, 0x8AC5C4C4);
    pie.x = FlxG.width - ((pie.width * 1.5) + FullScreenScaleMode.gameNotchSize.x);
    pie.y = FlxG.height - (pie.height * 1.5);
    pie.amount = 0;
    add(pie);
  }

  /**
   * Get the path of a random video to display to the user.
   * @return The video path to play.
   */
  function getVideoPath():AssetPath
  {
    var result:AssetPath = VIDEO_PATHS[nextVideoToPlay];

    nextVideoToPlay = (nextVideoToPlay + 1) % VIDEO_PATHS.length;

    return result;
  }

  var vid:Null<FunkinVideo> = null;
  var ending:Bool = false;

  function playVideo(assetPath:AssetPath):Void
  {
    final video:Null<FunkinVideo> = FunkinVideo.fromPath(assetPath, onAttractEnd);
    if (video == null)
    {
      FlxG.signals.postUpdate.addOnce(onAttractEnd);
      return;
    }

    video.zIndex = 0;
    vid = video;
    add(video);
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    // If the user presses any button or hold their screen for 1.5 seconds, skip the video.
    if ((
      FlxG.keys.pressed.ANY
      && !controls.VOLUME_MUTE
      && !controls.VOLUME_UP
      && !controls.VOLUME_DOWN
    ) #if FEATURE_TOUCH_CONTROLS || TouchUtil.touch != null && TouchUtil.touch.pressed #end)
    {
      holdDelta += elapsed;
    }
    else
    {
      holdDelta = FlxMath.lerp(holdDelta, -0.1, (elapsed * 3).clamp(0, 1));
    }
    holdDelta = holdDelta.clamp(0, HOLD_TIME);
    pie.amount = Math.min(1, Math.max(0, (holdDelta / HOLD_TIME) * 1.025));
    pie.scale.x = pie.scale.y = FlxMath.lerp(1, 1.3, pie.amount).clamp(1, 1.3);
    pie.alpha = FlxMath.lerp(0, 1, pie.amount).clamp(0, 1);

    // If the dial is full, skip the video.
    if (pie.amount >= 1) onAttractEnd();
  }

  /**
   * When the attraction state ends (after the video ends or the user presses any button),
   * switch immediately to the title screen.
   */
  function onAttractEnd():Void
  {
    if (ending) return;
    ending = true;

    final video:Null<FunkinVideo> = vid;
    vid = null;
    if (video != null)
    {
      video.pausePlayback();
      remove(video);
      video.destroy();
    }

    Transition.switchState(() -> new TitleState(), {
      assetQuery: TitleState.queryAssets,
      transition: BlackScreen(Fade(North), Fade(South))
    });
  }
}
