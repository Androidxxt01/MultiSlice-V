package funkin.modding.psych;

import funkin.data.song.SongData.SongNoteData;
import funkin.play.PlayState;

using StringTools;

typedef PsychSection =
{
  var beat:Float;
  var beats:Float;
  var mustHit:Bool;
  var gf:Bool;
  var alt:Bool;
}

class PsychSong
{
  public static final SUFFIX:String = '-psych';

  static final DEFAULT_BEATS:Float = 4;

  static var owner:Null<PlayState> = null;

  static var ownerKey:String = '';

  static var song:Dynamic = null;

  static var sectionList:Array<PsychSection> = [];

  static var sectionOwner:Dynamic = null;

  public static function of(game:PlayState):Dynamic
  {
    final key:String = '${game.currentSong?.id}|${game.currentDifficulty}|${game.currentVariation}';
    if (owner == game && ownerKey == key && song != null) return song;
    owner = game;
    ownerKey = key;
    sectionOwner = null;
    song = load(game) ?? build(game);
    fillDefaults(game, song);
    return song;
  }

  public static function clear():Void
  {
    owner = null;
    ownerKey = '';
    song = null;
    sectionOwner = null;
    sectionList = [];
  }

  static function entries(game:PlayState):Dynamic
  {
    final id:Null<String> = game.currentSong?.id;
    if (id == null) return null;
    final path:Null<String> = funkin.modding.compat.RegistryData.findEntryPath(id, SUFFIX, 'gameplay/songs/', true);
    if (path == null || !openfl.utils.Assets.exists(path)) return null;
    try
    {
      return haxe.Json.parse(openfl.utils.Assets.getText(path));
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  static function load(game:PlayState):Dynamic
  {
    final raw:Dynamic = entries(game);
    return raw == null ? null : Reflect.field(raw, game.currentDifficulty);
  }

  public static function difficultyName(game:PlayState, difficulty:String):Null<String>
  {
    final entry:Dynamic = difficulty == game.currentDifficulty ? of(game) : Reflect.field(entries(game) ?? {}, difficulty);
    return entry == null ? null : Reflect.field(entry, 'difficultyName');
  }

  static function build(game:PlayState):Dynamic
  {
    final notes:Array<Dynamic> = [];
    final events = game.currentChart?.events;
    final focus:Array<{beat:Float, char:Int}> = [];
    if (events != null)
    {
      for (event in events)
      {
        if (event == null || event.eventKind != 'FocusCamera' || event.value == null) continue;
        final char:Int = Std.isOfType(event.value, Int) ? event.value : Std.int(PsychChartConverter.toFloat(Reflect.field(event.value, 'char'), -1));
        if (char >= 0) focus.push({beat: Conductor.instance.getTimeInSteps(event.time) / Constants.STEPS_PER_BEAT, char: char});
      }
    }
    final length:Float = lastNoteTime(game);
    final beats:Float = Conductor.instance.getTimeInSteps(length) / Constants.STEPS_PER_BEAT;
    var index:Int = 0;
    var char:Int = 1;
    var beat:Float = 0;
    while (beat <= beats)
    {
      while (index < focus.length && focus[index].beat < beat + 0.5) char = focus[index++].char;
      notes.push({sectionBeats: DEFAULT_BEATS, mustHitSection: char == 0, gfSection: char == 2, altAnim: false});
      beat += DEFAULT_BEATS;
    }
    return {notes: notes, format: 'psych_v1_convert'};
  }

  static function lastNoteTime(game:PlayState):Float
  {
    final notes:Null<Array<SongNoteData>> = game.currentChart?.notes;
    return notes == null || notes.length == 0 ? 0 : notes[notes.length - 1].time;
  }

  static function fillDefaults(game:PlayState, target:Dynamic):Void
  {
    final chart = game.currentChart;
    final fallback = (field:String, value:Dynamic) -> if (Reflect.field(target, field) == null) Reflect.setField(target, field, value);
    fallback('song', game.currentSong?.songName ?? '');
    fallback('bpm', chart == null ? Conductor.instance.bpm : chart.getStartingBPM());
    fallback('speed', chart?.scrollSpeed ?? 1.0);
    fallback('offset', 0);
    fallback('needsVoices', true);
    fallback('player1', ModIdClaims.originalId(CHARACTER, chart?.characters?.player ?? 'bf'));
    fallback('player2', ModIdClaims.originalId(CHARACTER, chart?.characters?.opponent ?? 'dad'));
    fallback('gfVersion', ModIdClaims.originalId(CHARACTER, chart?.characters?.girlfriend ?? 'gf'));
    fallback('stage', ModIdClaims.originalId(STAGE, game.currentStageId));
    fallback('events', []);
    fallback('notes', []);
    fallback('format', 'psych_v1');
    fillNotes(game, target);
  }

  static function fillNotes(game:PlayState, target:Dynamic):Void
  {
    final sections:Array<Dynamic> = Reflect.field(target, 'notes');
    final starts:Array<PsychSection> = parseSections(sections);
    for (section in sections) if (Reflect.field(section, 'sectionNotes') == null) Reflect.setField(section, 'sectionNotes', []);
    final notes:Null<Array<SongNoteData>> = game.currentChart?.notes;
    if (notes == null || sections.length == 0) return;
    final ends:Array<Float> = [for (entry in starts) Conductor.instance.getBeatTimeInMs(entry.beat + entry.beats)];
    var index:Int = 0;
    for (note in notes)
    {
      while (index < sections.length - 1 && note.time >= ends[index] - 1) index++;
      (Reflect.field(sections[index], 'sectionNotes') : Array<Dynamic>).push(([note.time, note.data, note.length, note.kind ?? ''] : Array<Dynamic>));
    }
  }

  static function parseSections(list:Array<Dynamic>):Array<PsychSection>
  {
    final result:Array<PsychSection> = [];
    var beat:Float = 0;
    for (raw in list)
    {
      final beats:Float = Math.max(0.25, PsychChartConverter.floatField(raw, 'sectionBeats', DEFAULT_BEATS));
      result.push({
        beat: beat,
        beats: beats,
        mustHit: Reflect.field(raw, 'mustHitSection') == true,
        gf: Reflect.field(raw, 'gfSection') == true,
        alt: Reflect.field(raw, 'altAnim') == true
      });
      beat += beats;
    }
    return result;
  }

  public static function sections(game:PlayState):Array<PsychSection>
  {
    final data:Dynamic = of(game);
    final notes:Dynamic = Reflect.field(data, 'notes');
    if (sectionOwner != notes)
    {
      sectionOwner = notes;
      sectionList = Std.isOfType(notes, Array) ? parseSections(notes) : [];
    }
    return sectionList;
  }

  public static function indexAt(game:PlayState, beat:Float):Int
  {
    final list:Array<PsychSection> = sections(game);
    if (beat < 0) return -1;
    if (list.length == 0) return Std.int(beat / DEFAULT_BEATS);
    var low:Int = 0;
    var high:Int = list.length - 1;
    while (low < high)
    {
      final middle:Int = (low + high + 1) >> 1;
      if (list[middle].beat <= beat + 0.001) low = middle;
      else
        high = middle - 1;
    }
    final last:PsychSection = list[low];
    final over:Float = beat + 0.001 - (last.beat + last.beats);
    return over < 0 ? low : low + 1 + Std.int(over / DEFAULT_BEATS);
  }

  public static function sectionAt(game:PlayState, index:Int):Null<PsychSection>
  {
    final list:Array<PsychSection> = sections(game);
    return index >= 0 && index < list.length ? list[index] : null;
  }
}
