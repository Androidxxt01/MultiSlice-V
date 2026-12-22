package funkin.modding.psych;

import funkin.data.song.SongData.SongNoteData;
import funkin.play.notes.NoteSprite;

@:keep
class PsychRGBReference
{
  final note:Null<NoteSprite>;

  final data:Null<SongNoteData>;

  public var r(get, set):Int;
  public var g(get, set):Int;
  public var b(get, set):Int;
  public var mult(get, set):Float;
  public var enabled(get, set):Bool;

  public function new(note:Null<NoteSprite>, ?data:SongNoteData)
  {
    this.note = note;
    this.data = data ?? note?.noteData;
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
    mult = Reflect.getProperty(other, 'mult') ?? 1;
  }

  function read(key:String):Dynamic
  {
    return PsychNoteFlags.getRgb(data, 'rgbShader.$key');
  }

  public function write(key:String, value:Dynamic):Void
  {
    final shader = PsychNoteFlags.setRgb(data, 'rgbShader.$key', value);
    if (note == null) return;
    final disabled:Bool = PsychNoteFlags.rgbDisabled(data);
    note.shader = disabled ? null : shader ?? note.shader;
    if (note.holdNoteSprite != null) note.holdNoteSprite.shader = disabled ? funkin.play.notes.Strumline.NO_COLOR_SHADER : shader;
  }

  function get_r():Int
    return read('r');

  function set_r(value:Int):Int
  {
    write('r', value);
    return value;
  }

  function get_g():Int
    return read('g');

  function set_g(value:Int):Int
  {
    write('g', value);
    return value;
  }

  function get_b():Int
    return read('b');

  function set_b(value:Int):Int
  {
    write('b', value);
    return value;
  }

  function get_mult():Float
    return read('mult');

  function set_mult(value:Float):Float
  {
    write('mult', value);
    return value;
  }

  function get_enabled():Bool
    return read('enabled');

  function set_enabled(value:Bool):Bool
  {
    write('enabled', value);
    return value;
  }
}
