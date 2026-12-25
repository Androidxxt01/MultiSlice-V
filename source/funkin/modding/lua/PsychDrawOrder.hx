package funkin.modding.lua;

#if FEATURE_LUA
import flixel.FlxBasic;
import flixel.FlxSprite;
import funkin.play.PlayState;
import funkin.play.stage.Stage;

/**
 * Shows the objects of the game in one list, like `PlayState.members` of Psych Engine.
 *
 * Psych Engine keeps the stage objects and the characters straight in the state, so its scripts look for a character in
 * `game.members` and insert sprites at that position. This engine keeps them inside of the stage.
 */
@:access(funkin.play.PlayState)
class PsychDrawOrder
{
  static function inStage(game:PlayState, object:Null<FlxBasic>):Bool
  {
    final stage:Null<Stage> = game.currentStage;
    return stage != null && object != null && Std.isOfType(object, FlxSprite) && stage.members.contains(cast object);
  }

  /**
   * Every object of the game, from the one drawn first to the one drawn last.
   */
  public static function members(game:PlayState):Array<FlxBasic>
  {
    final result:Array<FlxBasic> = [];
    for (member in game.members)
    {
      if (member == null) continue;
      if (member == game.currentStage) for (item in game.currentStage.members)
      {
        if (item != null) result.push(item);
      }
      else
        result.push(member);
    }
    return result;
  }

  /**
   * Puts an object where another one is in `members`, so it is drawn right behind it.
   */
  public static function insert(manager:LuaScriptManager, position:Int, object:FlxBasic):FlxBasic
  {
    if (object == null) return null;
    final game:PlayState = manager.game;
    final all:Array<FlxBasic> = members(game);
    final target:Null<FlxBasic> = position < 0 ? null : all[position];
    if (target == null || target == object) manager.addInFront(object);
    else
      insertBehind(game, target, object);
    return object;
  }

  /**
   * Puts an object right behind another one.
   */
  public static function insertBehind(game:PlayState, target:Null<FlxBasic>, object:FlxBasic):FlxBasic
  {
    if (target != null && inStage(game, target) && Std.isOfType(object, FlxSprite))
    {
      final stage:Stage = game.currentStage;
      final sprite:FlxSprite = cast object;
      if (game.members.contains(object)) game.remove(object, true);
      sprite.zIndex = (cast target : FlxSprite).zIndex;
      if (stage.members.contains(sprite)) stage.remove(sprite, true);
      final cameras = @:privateAccess sprite._cameras;
      stage.insert(stage.members.indexOf(cast target), sprite);
      if (cameras != null) sprite.cameras = cameras;
      return object;
    }
    if (game.members.contains(object)) game.remove(object, true);
    final index:Int = target == null ? -1 : game.members.indexOf(target);
    if (index < 0) game.add(object);
    else
      game.insert(index, object);
    return object;
  }

  /**
   * The character that is drawn behind the others.
   */
  public static function lowestCharacter(game:PlayState):Null<FlxSprite>
  {
    final stage:Null<Stage> = game.currentStage;
    if (stage == null) return null;
    var lowest:Null<FlxSprite> = null;
    var position:Int = stage.members.length;
    for (character in [stage.getGirlfriend(), stage.getDad(), stage.getBoyfriend()])
    {
      final index:Int = character == null ? -1 : stage.members.indexOf(character);
      if (index < 0 || index >= position) continue;
      lowest = character;
      position = index;
    }
    return lowest;
  }

  /**
   * Takes an object out of the game, also when it is inside of the stage.
   */
  public static function remove(game:PlayState, object:FlxBasic, splice:Bool = false):FlxBasic
  {
    if (inStage(game, object)) game.currentStage.remove(cast object, true);
    else
      game.remove(object, splice);
    return object;
  }
}
#end
