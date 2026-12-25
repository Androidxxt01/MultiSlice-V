package funkin.modding.lua;

#if FEATURE_LUA
import flixel.FlxG;
import funkin.modding.psych.PsychCharacterAccess;
import funkin.modding.psych.PsychClass;
import funkin.modding.psych.PsychObjectGroup;
import funkin.play.PlayState;
import funkin.play.PlayStatePlaylist;

@:access(funkin.modding.lua.LuaFunctions)
@:access(funkin.modding.lua.PsychLuaFunctions)
@:access(funkin.play.PlayState)
class PsychGameState
{
  public static final NOT_FOUND:Dynamic = PsychLuaFunctions.NOT_FOUND;

  public static final DEFAULT_RATINGS:Array<Dynamic> = [
    ['You Suck!', 0.2], ['Shit', 0.4], ['Bad', 0.5], ['Bruh', 0.6], ['Meh', 0.69], ['Nice', 0.7], ['Good', 0.8], ['Great', 0.9], ['Sick!', 1],
    ['Perfect!!', 1]
  ];

  public var ratingStuff:Array<Dynamic> = [for (entry in DEFAULT_RATINGS) (entry : Array<Dynamic>).copy()];

  final manager:LuaScriptManager;

  final game:PlayState;

  final fields:PsychClass = new PsychClass('PlayState');

  final values:Map<String, Dynamic> = [
    'autoUpdateRPC' => true,
    'camZoomingDecay' => 1.0,
    'cameraTwn' => null,
    'canPause' => true,
    'canReset' => true,
    'canResync' => true,
    'changedDifficulty' => false,
    'countdownGo' => null,
    'countdownReady' => null,
    'countdownSet' => null,
    'debugNum' => 0,
    'endCallback' => null,
    'finishTimer' => null,
    'gameOverTimer' => null,
    'guitarHeroSustains' => true,
    'healthGain' => 1.0,
    'healthLoss' => 1.0,
    'instakillOnMiss' => false,
    'introSoundsSuffix' => '',
    'luaDebugGroup' => null,
    'nextReloadAll' => false,
    'noteKillOffset' => 350.0,
    'pressMissDamage' => 0.05,
    'psychDialogue' => null,
    'showCombo' => false,
    'showComboNum' => true,
    'showRating' => true,
    'skipArrowStartTween' => false,
    'skipCountdown' => false,
    'songLength' => null,
    'songSpeedTween' => null,
    'songSpeedType' => 'multiplicative',
    'spawnTime' => 2000.0,
    'startCallback' => null,
    'startOnTime' => 0.0,
    'startTimer' => null,
    'stepsToDo' => 0,
    'storyDifficultyText' => '',
    'timePassedOnState' => 0.0,
    'transitioning' => false,
    'updateTime' => true,
    'videoCutscene' => null
  ];

  static final POSITIONS:Map<String, Array<Dynamic>> = [
    'BF_X' => ['boyfriend', 0, 770.0],
    'BF_Y' => ['boyfriend', 1, 100.0],
    'GF_X' => ['girlfriend', 0, 400.0],
    'GF_Y' => ['girlfriend', 1, 130.0],
    'DAD_X' => ['opponent', 0, 100.0],
    'DAD_Y' => ['opponent', 1, 100.0]
  ];

  static final STATIC_FIELDS:Array<String> = [
    'curStage', 'isStoryMode', 'chartingMode', 'storyDifficulty', 'storyWeek', 'campaignScore', 'stageUI', 'uiPrefix', 'uiPostfix', 'isPixelStage'
  ];

  var gfSpeed:Int = 1;

  var startCallbackUsed:Bool = false;

  var endCallbackUsed:Bool = false;

  public function new(manager:LuaScriptManager)
  {
    this.manager = manager;
    game = manager.game;
    values.set('strumsBlocked', ([] : Array<Dynamic>));
    values.set('stages', ([] : Array<Dynamic>));
    values.set('runtimeShaders', new Map<String, Dynamic>());
    values.set('ratingsData', [rating('sick', 350, 1, 45), rating('good', 200, 0.67, 90), rating('bad', 100, 0.34, 135), rating('shit', 50, 0, 180)]);
    final uiGroup:PsychObjectGroup = new PsychObjectGroup(game, () ->
    {
      final hud = manager.psychHud;
      return [
        game.healthBarBG, game.healthBar, game.iconP1, game.iconP2, hud?.scoreTxt ?? (game.scoreText : flixel.FlxBasic), hud?.botplayTxt, hud?.timeBar,
        hud?.timeTxt
      ];
    });
    final noteGroup:PsychObjectGroup = new PsychObjectGroup(game, () -> [game.opponentStrumline, game.playerStrumline]);
    fields.getter('uiGroup', () -> uiGroup)
      .getter('noteGroup', () -> noteGroup)
      .getter('songName', () -> funkin.modding.psych.PsychDataConverter.formatSongPath(game.currentSong?.songName ?? ''))
      .getter('curBeat', () -> Conductor.instance.currentBeat)
      .getter('curStep', () -> Conductor.instance.currentStep)
      .getter('songTime', () -> Conductor.instance.songPosition)
      .getter('curSong', () -> game.currentSong?.songName ?? '')
      .getter('songLength', () -> values.get('songLength') ?? (FlxG.sound.music?.length ?? 0.0), value -> values.set('songLength', value))
      .getter('isDead', () -> game.isPlayerDying)
      .getter('paused', () -> game.subState != null, _ -> {})
      .getter('opponentVocals', () -> game.vocals)
      .getter('campaignMisses', () -> 0)
      .getter('storyPlaylist', () -> PlayStatePlaylist.isStoryMode ? [game.currentSong?.id].concat(PlayStatePlaylist.playlistSongIds) : [game.currentSong?.id])
      .getter('luaArray', () -> [for (script in manager.scripts) script])
      .getter('hscriptArray', () -> [for (script in manager.hscripts) script])
      .getter('keysArray', () -> ['note_left', 'note_down', 'note_up', 'note_right'])
      .getter('botplaySine', () -> manager.psychHud?.botplaySine ?? 0.0, value ->
      {
        if (manager.psychHud != null) manager.psychHud.botplaySine = LuaFunctions.toFloat(value);
      })
      .getter('gfSpeed', () -> gfSpeed, value ->
      {
        gfSpeed = Std.int(Math.max(1, LuaFunctions.toFloat(value, 1)));
        final gf = game.currentStage?.getGirlfriend();
        if (gf != null) gf.danceEvery = gfSpeed;
      });
    for (name in STATIC_FIELDS) fields.getter(name, () -> PsychLuaFunctions.emulatedClassProperty(manager, 'PlayState', name));
  }

  static final COUNTDOWN_SPRITES:Array<Null<String>> = [null, 'countdownReady', 'countdownSet', 'countdownGo'];

  /**
   * Gives scripts the graphic of a step of the countdown.
   */
  public function setCountdownGraphic(index:Int, sprite:Null<flixel.FlxSprite>):Void
  {
    final name:Null<String> = COUNTDOWN_SPRITES[index];
    if (name != null) values.set(name, sprite);
  }

  public function syncRatings():Void
  {
    final list:Dynamic = values.get('ratingsData');
    if (!Std.isOfType(list, Array)) return;
    final tallies = funkin.Highscore.tallies;
    for (entry in (list : Array<Dynamic>))
    {
      if (entry == null) continue;
      switch (Std.string(entry.name))
      {
        case 'sick': entry.hits = tallies.sick;
        case 'good': entry.hits = tallies.good;
        case 'bad': entry.hits = tallies.bad;
        case 'shit': entry.hits = tallies.shit;
        default:
      }
    }
  }

  static function rating(name:String, score:Int, mod:Float, window:Float):Dynamic
  {
    return {
      name: name,
      image: name,
      score: score,
      ratingMod: mod,
      hitWindow: window,
      noteSplash: name == 'sick',
      hits: 0
    };
  }

  public function get(name:String):Dynamic
  {
    final position:Null<Array<Dynamic>> = POSITIONS.get(name);
    if (position != null && !values.exists(name))
      return PsychLuaFunctions.floatArray(Reflect.field(PsychLuaFunctions.stageFile(manager) ?? {}, position[0]), [position[2], position[2]])[position[1]];
    final value:Dynamic = fields.get(name);
    if (value != null || isField(name)) return value;
    return values.exists(name) ? values.get(name) : NOT_FOUND;
  }

  static final COMPUTED:Array<String> = ['opponentVocals', 'uiGroup', 'noteGroup', 'songName', 'curSong'];

  static function isField(name:String):Bool
  {
    return COMPUTED.contains(name) || STATIC_FIELDS.contains(name);
  }

  static final WRITABLE:Array<String> = ['songLength', 'paused', 'botplaySine', 'gfSpeed'];

  public function set(name:String, value:Dynamic):Bool
  {
    if (WRITABLE.contains(name))
    {
      fields.set(name, value);
      return true;
    }
    if (!values.exists(name) && !POSITIONS.exists(name)) return false;
    values.set(name, value);
    return true;
  }

  public function number(name:String, fallback:Float):Float
  {
    return LuaFunctions.toFloat(values.get(name), fallback);
  }

  public function flag(name:String):Bool
  {
    return values.get(name) == true;
  }

  public function healthChange(change:Float):Float
  {
    return change * number(change < 0 ? 'healthLoss' : 'healthGain', 1);
  }

  public function blocksPress(direction:Int):Bool
  {
    final blocked:Dynamic = values.get('strumsBlocked');
    if (Std.isOfType(blocked, Array) && blocked[direction] == true) return true;
    return PsychCharacterAccess.isStunned(game.currentStage?.getBoyfriend());
  }

  function runCallback(name:String):Bool
  {
    final callback:Dynamic = values.get(name);
    if (callback == null || !Reflect.isFunction(callback)) return false;
    try
    {
      Reflect.callMethod(null, callback, []);
      return true;
    }
    catch (e:Dynamic)
    {
      LuaScriptManager.showMessage('$name: $e', flixel.util.FlxColor.RED);
      return false;
    }
  }

  public function runStartCallback():Bool
  {
    if (startCallbackUsed) return false;
    startCallbackUsed = true;
    return runCallback('startCallback');
  }

  public function runEndCallback():Bool
  {
    if (endCallbackUsed) return false;
    endCallbackUsed = true;
    return runCallback('endCallback');
  }
}
#end
