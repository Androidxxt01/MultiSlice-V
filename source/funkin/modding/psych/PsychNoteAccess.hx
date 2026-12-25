package funkin.modding.psych;

import funkin.data.song.SongData.SongNoteData;
import funkin.play.notes.NoteSprite;

using StringTools;

class PsychNoteAccess
{
  public static final NOT_FOUND:Dynamic = {};

  static final EXTRA_FIELDS:Array<String> = ['hitsoundDisabled', 'hitsound', 'ratingDisabled', 'offsetX', 'offsetY', 'offsetAngle', 'copyX', 'copyY', 'copyAngle', 'copyAlpha', 'earlyHitMult', 'lateHitMult'];

  public static function isPending(target:Dynamic):Bool
  {
    return target != null && Type.getClass(target) == null && Reflect.isObject(target) && Reflect.hasField(target, '_note');
  }

  public static function isNote(target:Dynamic):Bool
  {
    return Std.isOfType(target, NoteSprite) || isPending(target);
  }

  public static function dataOf(target:Dynamic):Null<SongNoteData>
  {
    if (target == null) return null;
    if (Std.isOfType(target, NoteSprite)) return (cast target : NoteSprite).noteData;
    return isPending(target) ? Reflect.field(target, '_note') : null;
  }

  static function fallback(data:Null<SongNoteData>, field:String):Dynamic
  {
    return switch (field)
    {
      case 'gfNote': PsychNoteFlags.isGfNote(data);
      case 'noAnimation': PsychNoteFlags.noAnimation(data);
      case 'animSuffix': PsychNoteFlags.suffix(data) == '' ? '' : '-' + PsychNoteFlags.suffix(data);
      case 'multAlpha' | 'multSpeed' | 'earlyHitMult' | 'lateHitMult': 1.0;
      case 'hitHealth': 0.02;
      case 'missHealth': 0.1;
      case 'offsetX' | 'offsetY' | 'offsetAngle': 0.0;
      case 'copyX' | 'copyY' | 'copyAngle' | 'copyAlpha' | 'noteSplashData.useRGBShader': true;
      case 'noteSplashData.texture' | 'noteSplashTexture' | 'hitsound': '';
      case 'noteSplashData.a': 0.6;
      case 'noteSplashData.r' | 'noteSplashData.g' | 'noteSplashData.b': -1;
      case 'noteSplashHue' | 'noteSplashSat' | 'noteSplashBrt': 0;
      default: PsychNoteFlags.isExtra(field) ? null : false;
    };
  }

  static function isFlag(field:String):Bool
  {
    return PsychNoteFlags.handles(field) || EXTRA_FIELDS.contains(field);
  }

  public static function get(target:Dynamic, field:String):Dynamic
  {
    final data:Null<SongNoteData> = dataOf(target);
    if (PsychNoteFlags.isRgbField(field)) return PsychNoteFlags.getRgb(data, field);
    if (isPending(target) && Reflect.field(target, 'isSustainNote') == true)
    {
      switch (field)
      {
        case 'isSustainNote' | 'wasGoodHit' | 'noteWasHit': return true;
        case 'strumTime' | 'sustainLength': return Reflect.field(target, field);
        case 'parent': return Reflect.field(target, 'parent');
        default:
      }
    }
    if (isFlag(field)) return PsychNoteFlags.has(data, field) ? PsychNoteFlags.get(data, field) : fallback(data, field);
    if (isPending(target) && PsychNoteLook.handles(field)) return PsychNoteLook.get(data, field);
    final sprite:Null<NoteSprite> = Std.isOfType(target, NoteSprite) ? cast target : null;
    return switch (field)
    {
      case 'strumTime': data?.time ?? sprite?.strumTime ?? 0.0;
      case 'noteData': data?.getDirection() ?? 0;
      case 'mustPress': data?.getMustHitNote() ?? false;
      case 'noteType': data?.kind ?? '';
      case 'isSustainNote': false;
      case 'sustainLength': data?.length ?? 0.0;
      case 'wasGoodHit' | 'hitByOpponent' | 'noteWasHit': sprite != null && sprite.hasBeenHit;
      case 'canBeHit': sprite != null && sprite.mayHit;
      case 'tooLate' | 'missed': sprite != null && (sprite.handledMiss || sprite.hasMissed);
      case 'spawned': sprite != null;
      case 'tail': ([] : Array<Dynamic>);
      case 'parent' | 'prevNote' | 'nextNote': null;
      case 'rating': 'unknown';
      case 'ratingMod': 0.0;
      case 'hitsoundVolume': 1.0;
      case 'hitsoundForce' | 'inEditor': false;
      case 'distance': (data?.time ?? 0) - funkin.Conductor.instance.songPosition;
      case 'rgbShader': data == null ? null : new PsychRGBReference(sprite, data);
      case 'noteSplashData': data == null ? null : new PsychSplashReference(data);
      case 'extraData': data == null ? null : extraFacade(data);
      case 'texture': sprite != null ? NOT_FOUND : Reflect.field(target, 'texture');
      default: NOT_FOUND;
    };
  }

  static function extraFacade(data:SongNoteData):Dynamic
  {
    return {
      get: (name:String) -> PsychNoteFlags.get(data, 'extraData.$name'),
      set: (name:String, value:Dynamic) -> PsychNoteFlags.set(data, 'extraData.$name', value),
      exists: (name:String) -> PsychNoteFlags.has(data, 'extraData.$name'),
      remove: (name:String) -> PsychNoteFlags.remove(data, 'extraData.$name')
    };
  }

  public static function set(target:Dynamic, field:String, value:Dynamic):Bool
  {
    final data:Null<SongNoteData> = dataOf(target);
    if (data == null) return false;
    final sprite:Null<NoteSprite> = Std.isOfType(target, NoteSprite) ? cast target : null;
    if (sprite == null)
    {
      if (PsychNoteLook.handles(field))
      {
        PsychNoteLook.set(data, field, value);
        return true;
      }
      if (!field.contains('.')) Reflect.setField(target, field, value);
    }
    if (PsychNoteFlags.isRgbField(field))
    {
      new PsychRGBReference(sprite, data).write(field.substr('rgbShader.'.length), value);
      return true;
    }
    if (field == 'noteSplashData.useRGB') field = 'noteSplashData.useRGBShader';
    if (isFlag(field))
    {
      final before:Float = PsychNoteFlags.float(data, field, 0);
      PsychNoteFlags.set(data, field, value);
      if (sprite != null) applyToSprite(sprite, data, field, value, before);
      return true;
    }
    switch (field)
    {
      case 'texture':
        final skin:String = value == null ? '' : Std.string(value);
        if (sprite != null) Reflect.setProperty(sprite, 'texture', skin);
        else
          PsychNoteSkin.apply(target, skin);
      case 'noteType':
        data.kind = value == null ? '' : Std.string(value);
      case 'strumTime':
        if (sprite == null) data.time = PsychChartConverter.toFloat(value, data.time);
      case 'sustainLength':
        if (sprite == null) data.length = PsychChartConverter.toFloat(value, data.length);
      case 'rgbShader':
        new PsychRGBReference(sprite, data).copyValues(value);
      case 'noteData' | 'mustPress' | 'isSustainNote' | 'wasGoodHit' | 'hitByOpponent' | 'noteWasHit' | 'canBeHit' | 'tooLate' | 'missed' | 'spawned':
      default:
        return sprite == null;
    }
    return true;
  }

  static function applyToSprite(note:NoteSprite, data:SongNoteData, field:String, value:Dynamic, before:Float):Void
  {
    switch (field)
    {
      case 'offsetX' | 'offsetY' | 'offsetAngle':
        PsychNoteLook.change(note, field, before, PsychChartConverter.toFloat(value, 0));
      case 'multAlpha':
        note.alpha = PsychChartConverter.toFloat(value, 1);
      case 'multSpeed':
        note.speedMultiplier = PsychNoteRules.speed(data);
        if (note.holdNoteSprite != null) note.holdNoteSprite.speedMultiplier = note.speedMultiplier;
      default:
    }
  }
}

@:keep
class PsychSplashReference
{
  final note:SongNoteData;

  public var disabled(get, set):Bool;
  public var texture(get, set):String;
  public var useRGBShader(get, set):Bool;
  public var useGlobalShader:Bool = false;
  public var antialiasing:Bool = true;
  public var a(get, set):Float;
  public var r(get, set):Int;
  public var g(get, set):Int;
  public var b(get, set):Int;

  public function new(note:SongNoteData)
  {
    this.note = note;
  }

  function read(key:String, fallback:Dynamic):Dynamic
  {
    return PsychNoteFlags.has(note, 'noteSplashData.$key') ? PsychNoteFlags.get(note, 'noteSplashData.$key') : fallback;
  }

  function write(key:String, value:Dynamic):Void
  {
    PsychNoteFlags.set(note, 'noteSplashData.$key', value);
  }

  function get_disabled():Bool
    return read('disabled', false) == true;

  function set_disabled(value:Bool):Bool
  {
    write('disabled', value);
    return value;
  }

  function get_texture():String
    return read('texture', null);

  function set_texture(value:String):String
  {
    write('texture', value);
    return value;
  }

  function get_useRGBShader():Bool
    return read('useRGBShader', true) != false;

  function set_useRGBShader(value:Bool):Bool
  {
    write('useRGBShader', value);
    return value;
  }

  function get_a():Float
    return PsychChartConverter.toFloat(read('a', 0.6), 0.6);

  function set_a(value:Float):Float
  {
    write('a', value);
    return value;
  }

  function get_r():Int
    return read('r', -1);

  function set_r(value:Int):Int
  {
    write('r', value);
    return value;
  }

  function get_g():Int
    return read('g', -1);

  function set_g(value:Int):Int
  {
    write('g', value);
    return value;
  }

  function get_b():Int
    return read('b', -1);

  function set_b(value:Int):Int
  {
    write('b', value);
    return value;
  }
}
