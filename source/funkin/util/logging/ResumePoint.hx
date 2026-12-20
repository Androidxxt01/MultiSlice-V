package funkin.util.logging;

import flixel.FlxG;
import flixel.util.FlxSave;
import funkin.play.PlayState;
import funkin.ui.transition.Transition;

/**
 * Remembers where the player was in a song, so after a crash the game can offer to continue from there.
 *
 * While a song plays, a small save is written every few seconds. Leaving the song normally deletes it.
 * If the game crashes or closes during a song, the save stays, and the next time the main menu opens
 * (or from Safe Mode) the player is asked whether to continue a few seconds before that point.
 */
@:access(funkin.play.PlayState)
class ResumePoint
{
  /**
   * Turn off to stop saving resume points.
   */
  public static var enabled:Bool = true;

  /**
   * Seconds between two saves while a song plays.
   */
  public static var interval:Float = 5;

  /**
   * Resume points older than this many hours are ignored.
   */
  public static var maxAgeHours:Float = 48;

  /**
   * Milliseconds before the saved point where the song starts again, so the player can get ready.
   */
  public static var rewindMs:Float = 3000;

  static var save:Null<FlxSave> = null;
  static var timer:Float = 0;
  static var keep:Bool = false;
  static var offered:Bool = false;
  static var started:Bool = false;

  public static function init():Void
  {
    if (started) return;
    started = true;
    try
    {
      final bound:FlxSave = new FlxSave();
      bound.bind('multislice-resume');
      save = bound;
    }
    catch (e:Dynamic)
    {
      trace('ResumePoint: could not open the save: $e');
    }
    FlxG.signals.postUpdate.add(update);
    FlxG.signals.preStateSwitch.add(onLeaveState);
    FlxG.signals.postStateSwitch.add(() ->
    {
      if (Std.isOfType(FlxG.state, funkin.ui.mainmenu.MainMenuState)) offer();
    });
  }

  /**
   * Keeps the current resume point even if the song is left now, because the game is recovering from a crash.
   */
  public static function markCrash():Void
  {
    if (!enabled || PlayState.instance == null) return;
    keep = true;
    offered = false;
    write(true);
  }

  /**
   * The saved resume point, or `null` when there is none, it is too old, or its song is gone.
   */
  public static function pending():Null<ResumeData>
  {
    if (save == null || save.data == null || save.data.point == null) return null;
    final point:ResumeData = save.data.point;
    final ageHours:Float = (Date.now().getTime() - point.time) / 3600000;
    if (ageHours < 0 || ageHours > maxAgeHours) return null;
    if (funkin.data.song.SongRegistry.instance.fetchEntry(point.song, {variation: point.variation}) == null) return null;
    return point;
  }

  /**
   * A short text about the resume point, like "bopeebo (hard) at 1:23".
   */
  public static function describe(point:ResumeData):String
  {
    final seconds:Int = Std.int(Math.max(0, point.position) / 1000);
    final clock:String = '${Std.int(seconds / 60)}:${StringTools.lpad(Std.string(seconds % 60), '0', 2)}';
    return '${point.song} (${point.difficulty}) at $clock';
  }

  /**
   * Starts the saved song a little before the saved point.
   * @return Whether the song could be started.
   */
  public static function resume(?point:ResumeData):Bool
  {
    point ??= pending();
    if (point == null) return false;
    final song:Null<funkin.play.song.Song> = funkin.data.song.SongRegistry.instance.fetchEntry(point.song, {variation: point.variation});
    if (song == null) return false;
    clear();
    funkin.play.PlayStatePlaylist.isStoryMode = false;
    funkin.ui.transition.Transition.openPlayState({
      targetSong: song,
      targetDifficulty: point.difficulty,
      targetVariation: point.variation,
      targetInstrumental: point.instrumental,
      practiceMode: point.practice,
      botPlayMode: point.botplay,
      minimalMode: false,
      startTimestamp: Math.max(0, point.position - rewindMs)
    }, {
      transition: LoadingScreen(None, Fade(South)),
      shouldStopMusic: true
    }, false);
    return true;
  }

  /**
   * Asks the player once per launch whether to continue a song the game closed during.
   */
  public static function offer():Void
  {
    if (offered || !enabled) return;
    offered = true;
    final point:Null<ResumeData> = pending();
    if (point == null) return;
    final state = FlxG.state;
    if (state == null) return;
    final prompt = new funkin.ui.Prompt('Continue the song\nthat was cut short?\n\n${describe(point)}', Yes_No);
    prompt.createBgFromMargin(100, 0xFF16161C);
    prompt.onYes = () ->
    {
      state.closeSubState();
      resume(point);
    };
    prompt.onNo = () ->
    {
      clear();
      state.closeSubState();
    };
    state.openSubState(prompt);
  }

  /**
   * Deletes the resume point.
   */
  public static function clear():Void
  {
    keep = false;
    if (save == null || save.data == null) return;
    save.data.point = null;
    save.flush();
  }

  static function update():Void
  {
    if (!enabled || save == null) return;
    final play:Null<PlayState> = PlayState.instance;
    if (play == null || FlxG.state != play) return;
    timer += FlxG.elapsed;
    if (timer < interval) return;
    timer = 0;
    if (!isPlaying(play)) return;
    write(false);
  }

  static function isPlaying(play:PlayState):Bool
  {
    return !play.isGamePaused && !play.isInCountdown && !play.isPlayerDying && !play.startingSong && !play.criticalFailure && !play.isChartingMode
      && !play.isMinimalMode && !play.isInCutscene;
  }

  static function write(crashed:Bool):Void
  {
    final play:Null<PlayState> = PlayState.instance;
    if (play == null || save == null || play.currentSong == null) return;
    try
    {
      final point:ResumeData = {
        song: play.currentSong.id,
        difficulty: play.currentDifficulty,
        variation: play.currentVariation,
        instrumental: play.currentInstrumental,
        position: funkin.Conductor.instance.songPosition,
        practice: play.isPracticeMode,
        botplay: play.isBotPlayMode,
        mods: funkin.modding.PolymodHandler.loadedModIds.copy(),
        time: Date.now().getTime(),
        crashed: crashed
      };
      save.data.point = point;
      save.flush();
    }
    catch (e:Dynamic)
    {
      trace('ResumePoint: could not save: $e');
    }
  }

  static function onLeaveState():Void
  {
    if (PlayState.instance == null || FlxG.state != PlayState.instance) return;
    if (keep)
    {
      keep = false;
      return;
    }
    clear();
  }
}

typedef ResumeData =
{
  var song:String;
  var difficulty:String;
  var variation:String;
  var instrumental:String;
  var position:Float;
  var practice:Bool;
  var botplay:Bool;
  var mods:Array<String>;
  var time:Float;
  var crashed:Bool;
}
