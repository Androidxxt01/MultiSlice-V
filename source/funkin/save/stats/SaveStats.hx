package funkin.save.stats;

import funkin.save.Save;
import funkin.save.data.SaveDataStats;

/**
 * Keeps the numbers in `Save.instance.stats` up to date: play time, sessions, songs played and
 * cleared, notes hit and missed, game overs and the best combo.
 */
@:nullSafety
class SaveStats
{
  public static var initialized(default, null):Bool = false;

  static var inSong:Bool = false;

  public static function defaults():SaveDataStats
  {
    final now:Float = Date.now().getTime();
    return {
      playTime: 0,
      songTime: 0,
      sessions: 0,
      songsPlayed: 0,
      songsCleared: 0,
      notesHit: 0,
      notesMissed: 0,
      gameOvers: 0,
      bestCombo: 0,
      firstPlayed: now,
      lastPlayed: now,
      songPlays: new Map<String, Int>()
    };
  }

  /**
   * Fills in missing or broken stats in raw save data.
   */
  public static function repair(data:Dynamic):Void
  {
    if (data == null) return;
    var stats:Dynamic = data.stats;
    if (stats == null || Std.isOfType(stats, String) || Std.isOfType(stats, Float))
    {
      data.stats = defaults();
      return;
    }
    final base:SaveDataStats = defaults();
    for (field in Reflect.fields(base))
    {
      if (field == 'songPlays') continue;
      final value:Dynamic = Reflect.field(stats, field);
      if (value == null || !Std.isOfType(value, Float) || Math.isNaN(value)) Reflect.setField(stats, field, Reflect.field(base, field));
    }
    final plays:Dynamic = stats.songPlays;
    if (plays == null || !Std.isOfType(plays, haxe.ds.StringMap))
    {
      final map:Map<String, Int> = new Map<String, Int>();
      if (plays != null && !Std.isOfType(plays, String))
        for (field in Reflect.fields(plays))
        {
          final count:Dynamic = Reflect.field(plays, field);
          if (Std.isOfType(count, Float)) map.set(field, Std.int(count));
        }
      stats.songPlays = map;
    }
  }

  /**
   * Starts counting play time and counts this session. Called once when the game starts.
   */
  public static function init():Void
  {
    if (initialized) return;
    initialized = true;
    final stats:SaveDataStats = Save.instance.stats;
    stats.sessions++;
    stats.lastPlayed = Date.now().getTime();
    FlxG.signals.postUpdate.add(update);
  }

  static function update():Void
  {
    if (FlxG.elapsed <= 0 || FlxG.elapsed > 1) return;
    final stats:SaveDataStats = Save.instance.stats;
    stats.playTime += FlxG.elapsed;
    if (inSong) stats.songTime += FlxG.elapsed;
  }

  public static function songStarted(songId:String):Void
  {
    final stats:SaveDataStats = Save.instance.stats;
    stats.songsPlayed++;
    stats.lastPlayed = Date.now().getTime();
    stats.songPlays.set(songId, (stats.songPlays.get(songId) ?? 0) + 1);
    inSong = true;
  }

  public static function songCleared(songId:String):Void
  {
    Save.instance.stats.songsCleared++;
    inSong = false;
  }

  public static function songLeft():Void
  {
    inSong = false;
  }

  public static function noteHit(combo:Int = 0):Void
  {
    final stats:SaveDataStats = Save.instance.stats;
    stats.notesHit++;
    if (combo > stats.bestCombo) stats.bestCombo = combo;
  }

  public static function noteMissed():Void
  {
    Save.instance.stats.notesMissed++;
  }

  public static function gameOver():Void
  {
    Save.instance.stats.gameOvers++;
    inSong = false;
  }

  /**
   * How many times a song was started.
   */
  public static function timesPlayed(songId:String):Int
  {
    return Save.instance.stats.songPlays.get(songId) ?? 0;
  }

  /**
   * The most played songs, most first.
   */
  public static function mostPlayed(count:Int = 5):Array<{id:String, plays:Int}>
  {
    final plays:Map<String, Int> = Save.instance.stats.songPlays;
    final list:Array<{id:String, plays:Int}> = [for (id => value in plays) {id: id, plays: value}];
    list.sort((a, b) -> b.plays - a.plays);
    return list.slice(0, count);
  }

  /**
   * Notes hit out of notes played, from 0 to 1.
   */
  public static function accuracy():Float
  {
    final stats:SaveDataStats = Save.instance.stats;
    final total:Int = stats.notesHit + stats.notesMissed;
    return total == 0 ? 0 : stats.notesHit / total;
  }

  /**
   * Turns seconds into a short text like `12h 5m` or `4m 30s`.
   */
  public static function formatTime(seconds:Float):String
  {
    final total:Int = Std.int(Math.max(0, seconds));
    final hours:Int = Std.int(total / 3600);
    final minutes:Int = Std.int((total % 3600) / 60);
    final secs:Int = total % 60;
    if (hours > 0) return '${hours}h ${minutes}m';
    if (minutes > 0) return '${minutes}m ${secs}s';
    return '${secs}s';
  }
}
