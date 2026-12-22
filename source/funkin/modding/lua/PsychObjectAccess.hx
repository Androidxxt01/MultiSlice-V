package funkin.modding.lua;

#if FEATURE_LUA
import flixel.FlxSprite;
import funkin.modding.psych.PsychCharacterAccess;
import funkin.modding.psych.PsychClass;
import funkin.modding.psych.PsychHealthBar;
import funkin.play.character.BaseCharacter;
import funkin.play.components.HealthIcon;
import funkin.play.notes.NoteColors;
import funkin.play.notes.StrumlineNote;

class PsychObjectAccess
{
  public static final NOT_FOUND:Dynamic = {};

  static final offsets:haxe.ds.ObjectMap<FlxSprite, Map<String, Array<Float>>> = new haxe.ds.ObjectMap();

  static final resets:haxe.ds.ObjectMap<StrumlineNote, Float> = new haxe.ds.ObjectMap();

  static final icons:haxe.ds.ObjectMap<HealthIcon, FlxSprite> = new haxe.ds.ObjectMap();

  public static function clear():Void
  {
    offsets.clear();
    resets.clear();
    icons.clear();
    PsychCharacterAccess.clear();
  }

  public static function update(elapsed:Float):Void
  {
    PsychCharacterAccess.update(elapsed);
    for (strum => left in resets)
    {
      if (left - elapsed > 0)
      {
        resets.set(strum, left - elapsed);
        continue;
      }
      resets.remove(strum);
      if (strum.animation != null) strum.playStatic();
    }
    for (icon => target in icons)
      if (target.exists && icon.exists) icon.setPosition(target.x + target.width + 12, target.y - 30);
  }

  static inline function own(value:Dynamic, missing:Dynamic):Dynamic
  {
    return value == missing ? NOT_FOUND : value;
  }

  public static function get(target:Dynamic, field:String):Dynamic
  {
    if (target == null) return NOT_FOUND;
    if (Std.isOfType(target, PsychClass)) return (cast target : PsychClass).get(field);
    if (!Std.isOfType(target, FlxSprite)) return NOT_FOUND;
    if (Std.isOfType(target, BaseCharacter)) return own(PsychCharacterAccess.get(cast target, field), PsychCharacterAccess.NOT_FOUND);
    if (Std.isOfType(target, StrumlineNote)) return strumField(cast target, field);
    if (Std.isOfType(target, HealthIcon))
    {
      return switch (field)
      {
        case 'sprTracker': icons.get(cast target);
        case 'autoAdjustOffset': true;
        default: NOT_FOUND;
      };
    }
    if (Std.isOfType(target, flixel.ui.FlxBar) && PsychHealthBar.isHealthBar(target)) return own(PsychHealthBar.getField(cast target, field), PsychHealthBar.NOT_FOUND);
    return field == 'animOffsets' && !hasField(target, field) ? offsetsOf(cast target) : NOT_FOUND;
  }

  static function hasField(target:Dynamic, field:String):Bool
  {
    var cls:Null<Class<Dynamic>> = Type.getClass(target);
    return cls != null && Type.getInstanceFields(cls).contains(field);
  }

  static function offsetsOf(sprite:FlxSprite):Map<String, Array<Float>>
  {
    final existing:Null<Map<String, Array<Float>>> = offsets.get(sprite);
    if (existing != null) return existing;
    final created:Map<String, Array<Float>> = [];
    offsets.set(sprite, created);
    return created;
  }

  static function lineOf(strum:StrumlineNote):Null<funkin.play.notes.Strumline>
  {
    final game:Null<funkin.play.PlayState> = funkin.play.PlayState.instance;
    return game == null ? null : (funkin.modding.psych.PsychNoteSkin.isPlayerStrum(strum) ? game.playerStrumline : game.opponentStrumline);
  }

  static function strumField(strum:StrumlineNote, field:String):Dynamic
  {
    return switch (field)
    {
      case 'downScroll': lineOf(strum)?.isDownscroll ?? Preferences.downscroll;
      case 'resetAnim': resets.get(strum) ?? 0.0;
      case 'sustainReduce': true;
      case 'useRGBShader': NoteColors.enabled && !strum.colorsDisabled;
      case 'rgbShader': new PsychStrumColors(strum);
      case 'noteData': (strum.direction : Int);
      case 'player': funkin.modding.psych.PsychNoteSkin.isPlayerStrum(strum) ? 1 : 0;
      default: NOT_FOUND;
    };
  }

  public static function set(target:Dynamic, field:String, value:Dynamic):Bool
  {
    if (target == null) return false;
    if (Std.isOfType(target, PsychClass))
    {
      (cast target : PsychClass).set(field, value);
      return true;
    }
    if (!Std.isOfType(target, FlxSprite)) return false;
    if (Std.isOfType(target, BaseCharacter)) return PsychCharacterAccess.set(cast target, field, value);
    if (Std.isOfType(target, StrumlineNote)) return setStrumField(cast target, field, value);
    if (Std.isOfType(target, HealthIcon))
    {
      switch (field)
      {
        case 'sprTracker':
          if (value == null) icons.remove(cast target);
          else
            icons.set(cast target, value);
          return true;
        case 'autoAdjustOffset':
          return true;
        default:
          return false;
      }
    }
    if (Std.isOfType(target, flixel.ui.FlxBar) && PsychHealthBar.isHealthBar(target)) return PsychHealthBar.setField(cast target, field, value);
    return field == 'showPivot' && !hasField(target, field);
  }

  static function setStrumField(strum:StrumlineNote, field:String, value:Dynamic):Bool
  {
    switch (field)
    {
      case 'downScroll':
        lineOf(strum)?.setDownscroll(value == true);
      case 'resetAnim':
        resets.set(strum, Math.max(0, value == null ? 0 : (value : Float)));
        strum.active = true;
      case 'useRGBShader':
        strum.colorsDisabled = value == false;
        if (value == false) strum.shader = null;
      case 'sustainReduce' | 'noteData' | 'player':
      case 'rgbShader':
        new PsychStrumColors(strum).copyValues(value);
      default:
        return false;
    }
    return true;
  }

  public static function method(target:Dynamic, name:String):Dynamic
  {
    if (target == null) return null;
    if (Std.isOfType(target, PsychClass))
    {
      final value:Dynamic = (cast target : PsychClass).get(name);
      return Reflect.isFunction(value) ? value : null;
    }
    if (!Std.isOfType(target, FlxSprite)) return null;
    if (Std.isOfType(target, BaseCharacter)) return PsychCharacterAccess.method(cast target, name);
    if (Std.isOfType(target, StrumlineNote))
    {
      final strum:StrumlineNote = cast target;
      return switch (name)
      {
        case 'playAnim': (anim:String, ?force:Bool, ?reversed:Bool, ?frame:Int) -> playStrum(strum, anim, force == true, reversed == true, frame ?? 0);
        case 'playerPosition' | 'reloadNote': name == 'reloadNote' ? null : () -> null;
        default: null;
      };
    }
    final sprite:FlxSprite = cast target;
    return switch (name)
    {
      case 'playAnim' if (!hasField(target, name)): (anim:String, ?force:Bool, ?reversed:Bool, ?frame:Int) -> playSprite(sprite, anim, force == true, reversed == true,
          frame ?? 0);
      case 'addOffset' if (!hasField(target, name)): (anim:String, ?x:Float, ?y:Float) -> offsetsOf(sprite).set(anim, [x ?? 0, y ?? 0]);
      default: null;
    };
  }

  static function playStrum(strum:StrumlineNote, anim:String, force:Bool, reversed:Bool, frame:Int):Void
  {
    final wanted:String = anim == 'pressed' ? 'press' : anim;
    switch (wanted)
    {
      case 'static': strum.playStatic();
      case 'press': strum.playPress();
      case 'confirm': strum.playConfirm();
      default: strum.playAnimation(wanted, force, reversed, frame);
    }
  }

  static function playSprite(sprite:FlxSprite, anim:String, force:Bool, reversed:Bool, frame:Int):Void
  {
    if (!sprite.animation.exists(anim)) return;
    sprite.animation.play(anim, force, reversed, frame);
    final offset:Null<Array<Float>> = offsets.get(sprite)?.get(anim);
    if (offset != null) sprite.offset.set(offset[0], offset[1]);
  }
}

@:keep
class PsychStrumColors
{
  public var r(get, set):Dynamic;

  public var g(get, set):Dynamic;

  public var b(get, set):Dynamic;

  public var mult(get, set):Float;

  public var enabled(get, set):Bool;

  final strum:StrumlineNote;

  public function new(strum:StrumlineNote)
  {
    this.strum = strum;
  }

  function shader():NoteColorShader
  {
    final colors:NoteColorShader = strum.colorOverride ?? NoteColors.customPsychShader(strum.direction);
    strum.colorOverride = colors;
    if (strum.getCurrentAnimation() != 'static' && NoteColors.isNoteColorShader(strum.shader)) strum.shader = colors;
    return colors;
  }

  function palette(index:Int):Int
  {
    return NoteColors.psychPalette(strum.direction)[index];
  }

  public function copyValues(other:Dynamic):Void
  {
    if (other == null)
    {
      enabled = false;
      return;
    }
    r = Reflect.getProperty(other, 'r');
    g = Reflect.getProperty(other, 'g');
    b = Reflect.getProperty(other, 'b');
  }

  function get_r():Dynamic
    return strum.colorOverride == null ? palette(0) : (strum.colorOverride.r : Int);

  function set_r(value:Dynamic):Dynamic
  {
    shader().r = @:privateAccess funkin.modding.psych.PsychNoteFlags.toColor(value);
    return value;
  }

  function get_g():Dynamic
    return strum.colorOverride == null ? palette(1) : (strum.colorOverride.g : Int);

  function set_g(value:Dynamic):Dynamic
  {
    shader().g = @:privateAccess funkin.modding.psych.PsychNoteFlags.toColor(value);
    return value;
  }

  function get_b():Dynamic
    return strum.colorOverride == null ? palette(2) : (strum.colorOverride.b : Int);

  function set_b(value:Dynamic):Dynamic
  {
    shader().b = @:privateAccess funkin.modding.psych.PsychNoteFlags.toColor(value);
    return value;
  }

  function get_mult():Float
    return strum.colorOverride?.mult ?? 1;

  function set_mult(value:Float):Float
    return shader().mult = value;

  function get_enabled():Bool
    return !strum.colorsDisabled;

  function set_enabled(value:Bool):Bool
  {
    strum.colorsDisabled = !value;
    if (!value) strum.shader = null;
    return value;
  }
}
#end
