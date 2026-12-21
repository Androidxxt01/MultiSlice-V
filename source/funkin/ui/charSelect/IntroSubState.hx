package funkin.ui.charSelect;

import funkin.graphics.video.FunkinVideo;
import funkin.ui.MusicBeatSubState;
import funkin.save.Save;

/**
 * When you first enter the character select state, it will play an introductory video opening up the lights.
 */
@:nullSafety
class IntroSubState extends MusicBeatSubState
{
  static final LIGHTS_VIDEO_PATH:AssetPath = funkin.assets.Paths.video('ui/character-select/intro');

  override public function create():Void
  {
    if (Save.instance.oldChar.value)
    {
      onLightsEnd();
      return;
    }
    // Pause existing music.
    if (FlxG.sound.music != null)
    {
      FlxG.sound.music.destroy();
      @:nullSafety(Off)
      FlxG.sound.music = null;
    }

    playVideo(LIGHTS_VIDEO_PATH);
  }

  var vid:Null<FunkinVideo> = null;
  var ending:Bool = false;

  function playVideo(assetPath:AssetPath):Void
  {
    final video:Null<FunkinVideo> = FunkinVideo.fromPath(assetPath, onLightsEnd);
    if (video == null)
    {
      FlxG.signals.postUpdate.addOnce(onLightsEnd);
      return;
    }

    video.scrollFactor.set();
    video.zIndex = 0;
    vid = video;
    add(video);
  }

  /**
   * When the lights video finishes, it will close the substate
   */
  function onLightsEnd():Void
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

    FlxG.camera.zoom = 1;

    close();
  }
}
