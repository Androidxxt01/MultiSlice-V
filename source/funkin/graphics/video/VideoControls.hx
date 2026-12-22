package funkin.graphics.video;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.util.FlxSignal;
import funkin.graphics.video.platform.IPlatformVideo;
import funkin.util.input.TouchUtil;

/**
 * On-screen controls for a playing video: a progress bar with the time, and hold to skip.
 * They show up when the player presses something and fade out after a moment.
 *
 * ```haxe
 * var controls = new VideoControls(video, true);
 * controls.onSkip.add(() -> video.skipVideo());
 * add(controls);
 * ```
 */
class VideoControls extends FlxSpriteGroup
{
  /**
   * Seconds the skip button has to be held.
   */
  public static var holdToSkipTime:Float = 1.0;

  /**
   * Seconds the controls stay on screen after the last input.
   */
  public static var hideDelay:Float = 2.5;

  /**
   * Dispatched once when the skip button was held long enough.
   */
  public final onSkip:FlxSignal = new FlxSignal();

  /**
   * The video the controls follow.
   */
  public var video:Null<IPlatformVideo>;

  /**
   * Whether holding the skip button skips the video.
   */
  public var skippable:Bool;

  /**
   * Freezes the controls, like while the game is paused.
   */
  public var paused:Bool = false;

  /**
   * How far the skip button has been held, from `0` to `1`.
   */
  public var skipProgress(default, null):Float = 0;

  final barBack:FlxSprite;
  final barFill:FlxSprite;
  final timeText:FlxText;
  final skipText:FlxText;
  final skipBack:FlxSprite;
  final skipFill:FlxSprite;

  final barWidth:Int;
  var shownTime:Float = 0;
  var skipped:Bool = false;
  var visibility:Float = 0;

  public function new(video:Null<IPlatformVideo>, skippable:Bool = true)
  {
    super();

    this.video = video;
    this.skippable = skippable;

    scrollFactor.set(0, 0);

    barWidth = Std.int(FlxG.width * 0.6);
    final barX:Float = (FlxG.width - barWidth) / 2;
    final barY:Float = FlxG.height - 46;

    barBack = new FlxSprite(barX, barY).makeGraphic(barWidth, 6, FlxColor.fromRGB(255, 255, 255, 70));
    add(barBack);

    barFill = new FlxSprite(barX, barY).makeGraphic(barWidth, 6, FlxColor.WHITE);
    barFill.origin.set(0, 0);
    barFill.scale.x = 0;
    add(barFill);

    timeText = new FlxText(barX, barY - 24, barWidth, '0:00 / 0:00', 16);
    timeText.alignment = LEFT;
    timeText.setBorderStyle(OUTLINE, FlxColor.BLACK, 1.5);
    add(timeText);

    skipText = new FlxText(barX, barY - 24, barWidth, Translations.get('video.holdToSkip', null, 'Hold to skip'), 16);
    skipText.alignment = RIGHT;
    skipText.setBorderStyle(OUTLINE, FlxColor.BLACK, 1.5);
    add(skipText);

    skipBack = new FlxSprite(barX + barWidth - 120, barY + 14).makeGraphic(120, 4, FlxColor.fromRGB(255, 255, 255, 70));
    add(skipBack);

    skipFill = new FlxSprite(skipBack.x, skipBack.y).makeGraphic(120, 4, FlxColor.YELLOW);
    skipFill.origin.set(0, 0);
    skipFill.scale.x = 0;
    add(skipFill);

    skipText.visible = skippable;
    skipBack.visible = skippable;
    skipFill.visible = skippable;

    applyVisibility();
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (paused) return;

    final holding:Bool = skippable && !skipped && skipHeld();
    if (anyInput() || holding) shownTime = hideDelay;
    else if (shownTime > 0) shownTime -= elapsed;

    if (holding)
    {
      skipProgress = Math.min(1, skipProgress + elapsed / holdToSkipTime);
      if (skipProgress >= 1)
      {
        skipped = true;
        onSkip.dispatch();
      }
    }
    else if (skipProgress > 0)
    {
      skipProgress = Math.max(0, skipProgress - elapsed * 3);
    }

    final target:Float = shownTime > 0 ? 1 : 0;
    visibility += (target - visibility) * Math.min(1, elapsed * 10);
    if (Math.abs(target - visibility) < 0.01) visibility = target;

    refreshDisplay();
    applyVisibility();
  }

  /**
   * Shows the controls for a moment.
   */
  public function show():Void
  {
    shownTime = hideDelay;
  }

  /**
   * Lets the video be skipped again, after a new video starts.
   */
  public function resetSkip():Void
  {
    skipped = false;
    skipProgress = 0;
  }

  function refreshDisplay():Void
  {
    if (video == null) return;

    final length:Float = video.getVideoLength();
    final time:Float = video.getVideoTime();

    barFill.scale.x = length > 0 ? Math.min(1, Math.max(0, time / length)) : 0;
    timeText.text = length > 0 ? '${Videos.formatTime(time)} / ${Videos.formatTime(length)}' : Videos.formatTime(time);
    skipFill.scale.x = skipProgress;
  }

  function applyVisibility():Void
  {
    final alphaValue:Float = visibility;
    barBack.alpha = alphaValue;
    barFill.alpha = alphaValue;
    timeText.alpha = alphaValue;
    skipText.alpha = alphaValue;
    skipBack.alpha = alphaValue;
    skipFill.alpha = Math.max(alphaValue, skipProgress > 0 ? 1 : 0);
  }

  function skipHeld():Bool
  {
    final controls = PlayerSettings.player1?.controls;
    if (controls != null && controls.ACCEPT) return true;
    return TouchUtil.pressed;
  }

  function anyInput():Bool
  {
    #if FLX_KEYBOARD
    if (FlxG.keys.justPressed.ANY) return true;
    #end
    #if FLX_MOUSE
    if (FlxG.mouse.justMoved || FlxG.mouse.justPressed) return true;
    #end
    if (FlxG.gamepads.anyJustPressed(ANY)) return true;
    return TouchUtil.justPressed;
  }

  override public function destroy():Void
  {
    onSkip.destroy();
    video = null;
    super.destroy();
  }
}
