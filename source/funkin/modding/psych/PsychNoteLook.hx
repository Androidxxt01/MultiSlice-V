package funkin.modding.psych;

import flixel.FlxSprite;
import flixel.util.FlxColor;
import funkin.data.song.SongData.SongNoteData;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.SustainTrail;

/**
 * How a script wants a note to look before the note is on the screen.
 *
 * Psych Engine makes every note when the song loads, so scripts change `unspawnNotes` in `onCreatePost`.
 * This engine makes the sprite of a note when it scrolls in, so the changes wait here until then.
 */
@:access(funkin.modding.psych.PsychNoteFlags)
class PsychNoteLook
{
  static final PREFIX:String = 'look.';

  static final FIELDS:Map<String, Dynamic> = [
    'alpha' => 1.0,
    'angle' => 0.0,
    'antialiasing' => null,
    'color' => 0xFFFFFF,
    'flipX' => false,
    'flipY' => false,
    'offset.x' => 0.0,
    'offset.y' => 0.0,
    'scale.x' => null,
    'scale.y' => null,
    'scrollFactor.x' => 0.0,
    'scrollFactor.y' => 0.0,
    'visible' => true
  ];

  static final looks:haxe.ds.WeakMap<FlxSprite, Bool> = new haxe.ds.WeakMap();

  /**
   * Whether a script changed the look of any note of this song.
   */
  public static var used(default, null):Bool = false;

  /**
   * The scale of a note at its normal size, which is 6 in pixel stages.
   */
  public static var baseScale:Float = 0.7;

  public static function clear():Void
  {
    used = false;
    baseScale = 0.7;
  }

  public static function handles(field:String):Bool
  {
    return FIELDS.exists(field);
  }

  public static function get(note:Null<SongNoteData>, field:String):Dynamic
  {
    final key:String = PREFIX + field;
    if (PsychNoteFlags.has(note, key)) return PsychNoteFlags.get(note, key);
    return switch (field)
    {
      case 'antialiasing': funkin.Preferences.antialiasing;
      case 'scale.x' | 'scale.y': baseScale;
      default: FIELDS.get(field);
    };
  }

  public static function set(note:Null<SongNoteData>, field:String, value:Dynamic):Void
  {
    if (note == null) return;
    used = true;
    PsychNoteFlags.set(note, PREFIX + field, value);
  }

  static function number(note:SongNoteData, field:String, fallback:Float):Float
  {
    return PsychNoteFlags.float(note, field, fallback);
  }

  /**
   * Gives a note sprite that just scrolled in the look that scripts asked for.
   */
  public static function apply(sprite:NoteSprite, note:SongNoteData):Void
  {
    if (looks.exists(sprite)) reset(sprite);
    if (!PsychNoteRules.active()) return;
    sprite.x += number(note, 'offsetX', 0);
    sprite.yOffset = number(note, 'offsetY', 0);
    final turned:Float = number(note, 'offsetAngle', 0);
    sprite.angle += turned;
    final faded:Float = number(note, 'multAlpha', 1);
    if (faded != 1) sprite.alpha = faded;
    if (turned != 0 || sprite.yOffset != 0) looks.set(sprite, true);
    if (!used) return;
    var changed:Bool = false;
    for (field in FIELDS.keys())
    {
      final key:String = PREFIX + field;
      if (!PsychNoteFlags.has(note, key)) continue;
      if ((field == 'angle' && follows(note, 'copyAngle')) || (field == 'alpha' && follows(note, 'copyAlpha'))) continue;
      changed = true;
      paint(sprite, field, PsychNoteFlags.get(note, key), number(note, key, 0));
    }
    if (changed) looks.set(sprite, true);
  }

  /**
   * Whether a note takes this from its strum, so its own value does not matter.
   */
  static function follows(note:SongNoteData, field:String):Bool
  {
    return !PsychNoteFlags.has(note, field) || PsychNoteFlags.bool(note, field);
  }

  static function paint(sprite:NoteSprite, field:String, value:Dynamic, amount:Float):Void
  {
    switch (field)
    {
      case 'alpha': sprite.alpha = amount;
      case 'angle': sprite.angle = amount;
      case 'antialiasing': sprite.antialiasing = value == true;
      case 'color': sprite.color = PsychNoteFlags.toColor(value);
      case 'flipX': sprite.flipX = value == true;
      case 'flipY': sprite.flipY = value == true;
      case 'offset.x': sprite.offset.x += amount;
      case 'offset.y': sprite.offset.y += amount;
      case 'scale.x': sprite.scale.x *= amount / baseScale;
      case 'scale.y': sprite.scale.y *= amount / baseScale;
      case 'scrollFactor.x': sprite.scrollFactor.x = amount;
      case 'scrollFactor.y': sprite.scrollFactor.y = amount;
      case 'visible': sprite.visible = value == true;
      default:
    }
  }

  static function reset(sprite:NoteSprite):Void
  {
    looks.remove(sprite);
    sprite.angle = 0;
    sprite.yOffset = 0;
    sprite.flipX = false;
    sprite.flipY = false;
    sprite.color = FlxColor.WHITE;
  }

  /**
   * Does the same for the trail of a hold note.
   */
  public static function applyHold(trail:SustainTrail, note:SongNoteData):Void
  {
    trail.yOffset = 0;
    if (!PsychNoteRules.active()) return;
    trail.x += number(note, 'offsetX', 0);
    trail.yOffset = number(note, 'offsetY', 0);
    final faded:Float = number(note, 'multAlpha', 1) * (used && !follows(note, 'copyAlpha') ? number(note, PREFIX + 'alpha', 1) : 1);
    if (faded != 1) trail.alpha = trail.baseAlpha = trail.baseAlpha * faded;
  }

  /**
   * Moves a note that is already on the screen when a script changes one of its offsets.
   */
  public static function change(sprite:NoteSprite, field:String, before:Float, value:Float):Void
  {
    switch (field)
    {
      case 'offsetX':
        sprite.x += value - before;
        if (sprite.holdNoteSprite != null) sprite.holdNoteSprite.x += value - before;
      case 'offsetY':
        sprite.yOffset = value;
        if (sprite.holdNoteSprite != null) sprite.holdNoteSprite.yOffset = value;
        looks.set(sprite, true);
      case 'offsetAngle':
        sprite.angle += value - before;
        looks.set(sprite, true);
      default:
    }
  }
}
