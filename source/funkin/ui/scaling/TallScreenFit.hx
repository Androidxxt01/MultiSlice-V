package funkin.ui.scaling;

import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import flixel.math.FlxRect;
import flixel.text.FlxText;

/**
 * On screens taller than 16:9 the game is centered and the cameras draw above and below it.
 * Menus are made for 16:9, so their backgrounds stop at the game edges. This plugin looks at
 * each screen shortly after it opens and enlarges every sprite that covers the whole game,
 * around the game center, until it also covers the space above and below.
 */
class TallScreenFit extends FlxBasic
{
  static var instance:Null<TallScreenFit> = null;

  /**
   * Frames after a screen opens on which it is checked, to catch backgrounds added late.
   */
  static final CHECK_FRAMES:Array<Int> = [2, 12, 40];

  /**
   * Turn off to keep backgrounds as they are.
   */
  public static var enabled:Bool = true;

  final fitted:haxe.ds.ObjectMap<FlxSprite, Bool> = new haxe.ds.ObjectMap();
  final bounds:FlxRect = new FlxRect();
  var top:Null<FlxState> = null;
  var frames:Int = 0;

  public static function initialize():Void
  {
    if (instance != null) return;
    instance = new TallScreenFit();
    FlxG.plugins.addPlugin(instance);
    FlxG.signals.preStateSwitch.add(function() {
      instance.fitted.clear();
      instance.top = null;
    });
  }

  /**
   * Checks the current screen right away, for screens that add backgrounds later on.
   */
  public static function refresh():Void
  {
    if (instance != null && FullScreenScaleMode.tallFill) instance.scan(FlxG.state);
  }

  function new()
  {
    super();
    visible = false;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (!enabled || !FullScreenScaleMode.tallFill || FlxG.state == null) return;
    final current:FlxState = topState();
    if (current != top)
    {
      top = current;
      frames = 0;
    }
    frames++;
    if (CHECK_FRAMES.contains(frames)) scan(FlxG.state);
  }

  static function topState():FlxState
  {
    var state:FlxState = FlxG.state;
    while (state.subState != null)
      state = state.subState;
    return state;
  }

  function scan(state:FlxState):Void
  {
    if (state == null) return;
    if (!(state is funkin.play.PlayState)) walk(state);
    if (state.subState != null) scan(state.subState);
  }

  function walk(basic:FlxBasic):Void
  {
    if (basic == null || !basic.exists) return;
    if (Std.isOfType(basic, FlxTypedGroup))
    {
      final group:FlxTypedGroup<FlxBasic> = cast basic;
      for (member in group.members)
        walk(member);
      return;
    }
    if (Std.isOfType(basic, FlxTypedSpriteGroup))
    {
      final group:FlxTypedSpriteGroup<FlxSprite> = cast basic;
      for (member in group.members)
        walk(member);
      return;
    }
    if (basic is FlxSprite) fit(cast basic);
  }

  function fit(sprite:FlxSprite):Void
  {
    if (fitted.exists(sprite)) return;
    if (sprite is FlxText || sprite is flixel.addons.display.FlxBackdrop || sprite is funkin.touch.ui.FunkinHitbox.FunkinHint) return;
    if (sprite.frameWidth <= 0 || sprite.frameHeight <= 0) return;

    final camera:Null<FlxCamera> = fittingCamera(sprite);
    if (camera == null) return;

    sprite.getScreenBounds(bounds, camera);
    final edge:Float = 2;
    final coversGame:Bool = bounds.left <= edge && bounds.right >= FlxG.width - edge && bounds.top <= edge && bounds.bottom >= FlxG.height - edge;
    if (!coversGame || bounds.width > FlxG.width * 4 || bounds.height > FlxG.height * 4) return;
    fitted.set(sprite, true);

    final overscan:Float = camera.overscanY;
    final centerX:Float = FlxG.width / 2;
    final centerY:Float = FlxG.height / 2;
    final above:Float = centerY - bounds.top;
    final below:Float = bounds.bottom - centerY;
    if (above <= 0 || below <= 0) return;
    final factor:Float = Math.max((centerY + overscan) / above, (FlxG.height + overscan - centerY) / below);
    if (factor <= 1.001) return;

    final targetX:Float = centerX + (bounds.x + bounds.width / 2 - centerX) * factor;
    final targetY:Float = centerY + (bounds.y + bounds.height / 2 - centerY) * factor;
    sprite.scale.x *= factor;
    sprite.scale.y *= factor;
    sprite.getScreenBounds(bounds, camera);
    sprite.x += targetX - (bounds.x + bounds.width / 2);
    sprite.y += targetY - (bounds.y + bounds.height / 2);
  }

  static function fittingCamera(sprite:FlxSprite):Null<FlxCamera>
  {
    for (camera in sprite.cameras)
    {
      if (camera == null || !camera.exists) continue;
      if (camera.overscanY <= 0 || Math.abs(camera.zoom - 1) > 0.001 || camera.angle != 0) continue;
      return camera;
    }
    return null;
  }
}
