package funkin.modding.psych;

#if FEATURE_LUA
import funkin.modding.lua.LuaFunctions;
import funkin.modding.lua.PsychLuaFunctions;
import funkin.play.character.BaseCharacter;

using StringTools;

@:access(funkin.modding.lua.LuaFunctions)
@:access(funkin.modding.lua.PsychLuaFunctions)
@:access(funkin.play.character.BaseCharacter)
@:access(funkin.play.stage.Bopper)
class PsychCharacterAccess
{
  public static final NOT_FOUND:Dynamic = {};

  static final SING_FACTOR:Float = 1.1;

  static final DEFAULTS:Map<String, Dynamic> = [
    'stunned' => false,
    'debugMode' => false,
    'animPaused' => false,
    'heyTimer' => 0.0,
    'missingCharacter' => false,
    'missingText' => null,
    'animationNotes' => [],
    'editorIsPlayer' => null
  ];

  static final LISTS:Array<String> = ['cameraPosition', 'positionArray', 'healthColorArray', 'animationsArray'];

  static final stores:haxe.ds.ObjectMap<BaseCharacter, Map<String, Dynamic>> = new haxe.ds.ObjectMap();

  static final cameraShifts:haxe.ds.ObjectMap<BaseCharacter, Array<Float>> = new haxe.ds.ObjectMap();

  public static function clear():Void
  {
    stores.clear();
    cameraShifts.clear();
  }

  static function store(character:BaseCharacter):Map<String, Dynamic>
  {
    final existing:Null<Map<String, Dynamic>> = stores.get(character);
    if (existing != null) return existing;
    final created:Map<String, Dynamic> = [];
    stores.set(character, created);
    return created;
  }

  static function stored(character:BaseCharacter, field:String):Dynamic
  {
    final values:Null<Map<String, Dynamic>> = stores.get(character);
    return values != null && values.exists(field) ? values.get(field) : NOT_FOUND;
  }

  public static function get(character:BaseCharacter, field:String):Dynamic
  {
    if (character.psychShift != null)
    {
      switch (field)
      {
        case 'x': return PsychLuaFunctions.psychX(character);
        case 'y': return PsychLuaFunctions.psychY(character);
        case 'width' | 'height' if (character.hasSymbolOrigin()): return 0.0;
        case 'offset': return flixel.math.FlxPoint.get(character.animOffsets[0] * character.scale.x, character.animOffsets[1] * character.scale.y);
        default:
      }
    }
    switch (field)
    {
      case 'isAnimateAtlas': return character.isAnimate;
      case 'atlas': return character.isAnimate ? character : null;
      case 'singDuration': return character.singTimeSteps / SING_FACTOR;
      case 'animOffsets': return character.animationOffsets;
      case 'danced': return character.hasDanced;
      case 'danceIdle': return character.shouldAlternate ?? character.hasAnimation('danceLeft');
      case 'danceEveryNumBeats': return character.danceEvery > 0 ? Std.int(Math.max(1, character.danceEvery)) : 2;
      case 'extraData':
        final values:Map<String, Dynamic> = store(character);
        if (!values.exists(field)) values.set(field, new Map<String, Dynamic>());
        return values.get(field);
      default:
    }
    final own:Dynamic = stored(character, field);
    if (own != NOT_FOUND) return own;
    if (DEFAULTS.exists(field)) return DEFAULTS.get(field);
    final value:Dynamic = field == 'animationsArray' ? (Reflect.field(PsychLuaFunctions.characterJson(character) ?? {}, 'animations') ?? []) : PsychLuaFunctions.characterField(character,
      field);
    if (value == PsychLuaFunctions.NOT_FOUND) return NOT_FOUND;
    if (LISTS.contains(field))
    {
      store(character).set(field, value);
      if (field == 'cameraPosition') cameraShifts.set(character, (value : Array<Float>).copy());
    }
    return value;
  }

  public static function set(character:BaseCharacter, field:String, value:Dynamic):Bool
  {
    if (character.psychShift != null)
    {
      switch (field)
      {
        case 'x':
          character.x = LuaFunctions.toFloat(value, PsychLuaFunctions.psychX(character)) - character.psychShift.x;
          return true;
        case 'y':
          character.y = LuaFunctions.toFloat(value, PsychLuaFunctions.psychY(character)) - character.psychShift.y;
          return true;
        default:
      }
    }
    switch (field)
    {
      case 'singDuration':
        character.singTimeSteps = LuaFunctions.toFloat(value, 4) * SING_FACTOR;
        return true;
      case 'danceIdle':
        character.shouldAlternate = value == true;
        return true;
      case 'danceEveryNumBeats':
        character.danceEvery = Math.max(1, LuaFunctions.toFloat(value, 2));
        return true;
      case 'danced':
        character.hasDanced = value == true;
        return true;
      case 'cameraPosition':
        get(character, field);
      default:
        if (!DEFAULTS.exists(field) && PsychLuaFunctions.characterField(character, field) == PsychLuaFunctions.NOT_FOUND) return false;
    }
    store(character).set(field, value);
    return true;
  }

  public static function method(character:BaseCharacter, name:String):Dynamic
  {
    return switch (name)
    {
      case 'playAnim': (anim:String, ?force:Bool, ?reversed:Bool, ?frame:Int) -> playAnim(character, anim, force == true, reversed == true, frame ?? 0);
      case 'getAnimationName': () -> character.getCurrentAnimation();
      case 'isAnimationNull': () -> character.animation.curAnim == null;
      case 'isAnimationFinished': () -> character.animation.curAnim == null || character.animation.curAnim.finished;
      case 'finishAnimation': () -> character.animation.finish();
      case 'recalculateDanceIdle': () -> character.shouldAlternate = character.hasAnimation('danceLeft${character.idleSuffix}')
          && character.hasAnimation('danceRight${character.idleSuffix}');
      case 'addOffset': (anim:String, ?x:Float, ?y:Float) -> character.setAnimationOffsets(anim, x ?? 0, y ?? 0);
      case 'quickAnimAdd': (anim:String, prefix:String) -> character.animation.addByPrefix(anim, prefix, 24, false);
      case 'loadMappedAnims' | 'copyAtlasValues' | 'destroyAtlas': () -> null;
      case 'setPosition': (?x:Float, ?y:Float) -> character.setPosition((x ?? 0) - (character.psychShift?.x ?? 0), (y ?? 0) - (character.psychShift?.y ?? 0));
      default: null;
    };
  }

  public static function playAnim(character:BaseCharacter, anim:String, force:Bool, reversed:Bool, frame:Int):Void
  {
    character.specialAnim = false;
    character.playAnimation(anim, force, false, reversed);
    if (frame > 0 && character.animation.curAnim != null) character.animation.curAnim.curFrame = frame;
  }

  public static function isStunned(character:Null<BaseCharacter>):Bool
  {
    return character != null && stored(character, 'stunned') == true;
  }

  public static function barColor(character:Null<BaseCharacter>):Null<flixel.util.FlxColor>
  {
    if (character == null) return null;
    final colors:Dynamic = get(character, 'healthColorArray');
    if (!Std.isOfType(colors, Array) || colors.length < 3) return null;
    return flixel.util.FlxColor.fromRGB(Std.int(LuaFunctions.toFloat(colors[0])), Std.int(LuaFunctions.toFloat(colors[1])), Std.int(LuaFunctions.toFloat(colors[2])));
  }

  public static function update(elapsed:Float):Void
  {
    for (character => values in stores)
    {
      if (character == null || character.animation == null) continue;
      updateHey(character, values, elapsed);
      updateCamera(character, values);
    }
  }

  static function updateHey(character:BaseCharacter, values:Map<String, Dynamic>, elapsed:Float):Void
  {
    final left:Float = LuaFunctions.toFloat(values.get('heyTimer'));
    if (left <= 0) return;
    values.set('heyTimer', left - elapsed);
    if (left - elapsed > 0) return;
    final anim:String = character.getCurrentAnimation();
    if (character.specialAnim && (anim == 'hey' || anim == 'cheer'))
    {
      character.specialAnim = false;
      character.dance(true);
    }
    values.set('heyTimer', 0.0);
  }

  static function updateCamera(character:BaseCharacter, values:Map<String, Dynamic>):Void
  {
    final wanted:Dynamic = values.get('cameraPosition');
    final last:Null<Array<Float>> = cameraShifts.get(character);
    if (last == null || !Std.isOfType(wanted, Array) || character.cameraFocusPoint == null) return;
    final x:Float = LuaFunctions.toFloat(wanted[0]);
    final y:Float = LuaFunctions.toFloat(wanted[1]);
    if (x == last[0] && y == last[1]) return;
    final player:Bool = Std.string(character.characterType) == 'BF';
    character.cameraFocusPoint.x += (x - last[0]) * (player ? -1 : 1);
    character.cameraFocusPoint.y += y - last[1];
    last[0] = x;
    last[1] = y;
  }
}
#end
