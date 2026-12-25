package funkin.modding.psych;

import flixel.FlxBasic;
import flixel.FlxG;
import flixel.FlxSprite;

typedef PsychCutsceneEvent =
{
  var time:Float;
  var func:Void->Void;
}

/**
 * The `CutsceneHandler` class of Psych Engine: runs functions at their time, then ends the cutscene.
 *
 * Hold the accept key to skip it, when it can be skipped.
 */
class PsychCutsceneHandler extends FlxBasic
{
  static final SKIP_SECONDS:Float = 1;

  public var timedEvents:Array<PsychCutsceneEvent> = [];

  public var finishCallback:Null<Void->Void> = null;

  public var finishCallback2:Null<Void->Void> = null;

  public var skipCallback:Null<Void->Void> = null;

  public var onStart:Null<Void->Void> = null;

  public var endTime:Float = 0;

  public var objects:Array<FlxSprite> = [];

  public var music:Null<String> = null;

  public var holdingTime:Float = 0;

  final canSkip:Bool;

  final owner:flixel.FlxState;

  var cutsceneTime:Float = 0;

  var firstFrame:Bool = false;

  public function new(canSkip:Bool = true)
  {
    super();
    this.canSkip = canSkip;
    owner = FlxG.state;
    timer(0, begin);
    owner.add(this);
  }

  function begin():Void
  {
    if (music != null)
    {
      funkin.audio.FunkinSound.playMusic(music, {startingVolume: 0, overrideExisting: true, loop: false});
      FlxG.sound.music?.fadeIn();
    }
    if (onStart != null) onStart();
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (FlxG.state != owner || !firstFrame)
    {
      firstFrame = true;
      return;
    }
    cutsceneTime += elapsed;
    while (timedEvents.length > 0 && timedEvents[0].time <= cutsceneTime) timedEvents.shift().func();
    if (canSkip && cutsceneTime > 0.1)
    {
      final holding:Bool = funkin.PlayerSettings.player1.controls.ACCEPT;
      holdingTime = Math.max(0, holdingTime + (holding ? elapsed : -elapsed * 3));
    }
    final skipped:Bool = holdingTime >= SKIP_SECONDS;
    if (endTime <= cutsceneTime || skipped) end(skipped);
  }

  function end(skipped:Bool):Void
  {
    if (skipped && skipCallback != null) skipCallback();
    else if (finishCallback != null) finishCallback();
    if (finishCallback2 != null) finishCallback2();
    for (sprite in objects)
    {
      sprite.kill();
      owner.remove(sprite, true);
      sprite.destroy();
    }
    objects = [];
    kill();
    owner.remove(this, true);
    destroy();
  }

  public function push(sprite:FlxSprite):Void
  {
    objects.push(sprite);
  }

  public function timer(time:Float, func:Void->Void):Void
  {
    timedEvents.push({time: time, func: func});
    timedEvents.sort((a, b) -> Reflect.compare(a.time, b.time));
  }
}
