package funkin.modding.lua;

#if FEATURE_LUA
import flixel.FlxBasic;
import flixel.FlxObject;
import funkin.data.song.SongData.SongEventData;
import funkin.play.PlayState;
import funkin.play.character.BaseCharacter;

@:access(funkin.modding.lua.LuaFunctions)
@:access(funkin.modding.lua.LuaScriptManager)
@:access(funkin.modding.lua.PsychLuaFunctions)
@:access(funkin.play.PlayState)
class PsychGameMethods
{
  static function focus(target:Int):Void
  {
    funkin.data.event.SongEventRegistry.handleEvent(new SongEventData(Conductor.instance.songPosition, 'FocusCamera', {char: target}));
  }

  static function characters(game:PlayState):Array<BaseCharacter>
  {
    final stage = game.currentStage;
    if (stage == null) return [];
    return [for (character in [stage.getGirlfriend(), stage.getBoyfriend(), stage.getDad()]) if (character != null) character];
  }

  static function removeNotes(game:PlayState, before:Null<Float>):Void
  {
    for (strumline in [game.opponentStrumline, game.playerStrumline])
    {
      if (strumline == null) continue;
      for (note in strumline.notes.members)
      {
        if (note == null || !note.alive || (before != null && note.strumTime - 350 >= before)) continue;
        strumline.killNote(note);
      }
    }
    final chart = game.currentChart;
    if (before == null && chart != null) for (strumline in [game.opponentStrumline, game.playerStrumline]) strumline?.applyNoteData([]);
  }

  static function insertBehind(game:PlayState, target:Null<BaseCharacter>, object:FlxBasic):FlxBasic
  {
    final stage = game.currentStage;
    if (target != null && stage != null && Std.isOfType(object, flixel.FlxSprite) && stage.members.contains(target))
    {
      final sprite:flixel.FlxSprite = cast object;
      sprite.zIndex = target.zIndex - 1;
      stage.add(sprite);
      stage.refresh();
      return object;
    }
    return game.add(object);
  }

  public static function triggerEvent(manager:LuaScriptManager, name:String, value1:Null<String>, value2:Null<String>, ?time:Float):Void
  {
    final at:Float = time ?? Conductor.instance.songPosition;
    final first:String = value1 ?? '';
    final second:String = value2 ?? '';
    final target:String = name == 'Change Character' ? funkin.modding.psych.ModIdClaims.resolveFor(CHARACTER, StringTools.trim(second), manager.songOwner()) : second;
    final converted:Null<SongEventData> = funkin.modding.psych.PsychChartConverter.convertEvent(at, name, first, target, null);
    if (converted != null) funkin.data.event.SongEventRegistry.handleEvent(converted);
    manager.callAll('onEvent', [name, first, second, at]);
  }

  public static function find(manager:LuaScriptManager, name:String):Dynamic
  {
    final game:PlayState = manager.game;
    return switch (name)
    {
      case 'triggerEvent':
        (event:String, ?value1:String, ?value2:String, ?time:Float) -> triggerEvent(manager, event, value1, value2, time);
      case 'moveCamera':
        (isDad:Bool) -> focus(isDad ? 1 : 0);
      case 'moveCameraToGirlfriend':
        () -> focus(2);
      case 'moveCameraSection':
        (?index:Int) ->
        {
          final section = funkin.modding.psych.PsychSong.sectionAt(game, index ?? Std.int(Math.max(0, manager.currentSection)));
          if (section != null) focus(section.gf ? 2 : (section.mustHit ? 0 : 1));
        };
      case 'addCharacterToList':
        (id:String, ?type:Int) ->
        {
          final wanted:String = funkin.modding.psych.ModIdClaims.resolveFor(CHARACTER, id, manager.songOwner());
          funkin.play.event.ChangeCharacterSongEvent.preload(wanted);
          manager.loadCharacterScripts(wanted);
        };
      case 'startCharacterPos':
        (character:Dynamic, ?isGf:Bool) -> null;
      case 'addBehindGF':
        (object:FlxBasic) -> insertBehind(game, game.currentStage?.getGirlfriend(), object);
      case 'addBehindBF':
        (object:FlxBasic) -> insertBehind(game, game.currentStage?.getBoyfriend(), object);
      case 'addBehindDad':
        (object:FlxBasic) -> insertBehind(game, game.currentStage?.getDad(), object);
      case 'KillNotes':
        () -> removeNotes(game, null);
      case 'clearNotesBefore':
        (time:Float) -> removeNotes(game, time);
      case 'reloadHealthBarColors':
        () -> game.setHealthBarColors(funkin.modding.psych.PsychCharacterAccess.barColor(game.currentStage?.getDad()),
          funkin.modding.psych.PsychCharacterAccess.barColor(game.currentStage?.getBoyfriend()));
      case 'addTextToDebug':
        (text:String, ?color:flixel.util.FlxColor) -> LuaScriptManager.showMessage(text, color ?? flixel.util.FlxColor.WHITE);
      case 'initLuaShader':
        (name:String, ?version:Int) -> Preferences.useShaders && LuaFunctions.createShader(manager, name) != null;
      case 'setSongTime':
        (time:Float) ->
        {
          if (flixel.FlxG.sound.music != null) flixel.FlxG.sound.music.time = Math.max(0, time);
          game.resyncVocals();
        };
      case 'doDeathCheck':
        (?force:Bool) ->
        {
          if (force == true) game.health = funkin.util.Constants.HEALTH_MIN;
          return game.health <= funkin.util.Constants.HEALTH_MIN;
        };
      case 'updateScoreText':
        () -> manager.updateScoreText();
      case 'startCharacterScripts':
        (id:String) -> manager.loadCharacterScripts(funkin.modding.psych.ModIdClaims.resolveFor(CHARACTER, id, manager.songOwner()));
      case 'fullComboFunction':
        () -> manager.ratings.remove('ratingFC');
      case 'cacheCountdown' | 'cachePopUpScore' | 'createCountdownSprite':
        (?ignored:Dynamic) -> null;
      case 'RecalculateRating':
        (?miss:Bool, ?bop:Bool) -> manager.refreshScore(miss == true, bop != false);
      case 'updateScore':
        (?miss:Bool, ?bop:Bool) -> manager.updateScoreNow(miss == true, bop != false);
      case 'doScoreBop':
        () -> manager.scoreBop();
      case 'updateIconsScale':
        (elapsed:Float) -> manager.psychHud?.scaleIcons(elapsed);
      case 'updateIconsPosition':
        () -> manager.psychHud?.placeIcons();
      case 'checkEventNote' | 'stagesFunc' | 'resetRPC':
        (?ignored:Dynamic) -> null;
      case 'characterBopper':
        (?beat:Int) -> for (character in characters(game)) character.dance(false);
      case 'playerDance':
        () -> game.currentStage?.getBoyfriend()?.dance(true);
      case 'tweenCamIn':
        () -> game.tweenCameraZoom(1.3, Conductor.instance.stepLengthMs * 4 / 1000, true, flixel.tweens.FlxEase.elasticInOut);
      case 'startAndEnd':
        () -> manager.ending ? game.endSong(true) : game.startCountdown();
      case 'finishSong':
        (?ignoreOffset:Bool) -> game.endSong(true);
      case 'startVideo':
        (file:String, ?midSong:Bool, ?canSkip:Bool, ?loop:Bool, ?play:Bool) -> PsychLuaFunctions.startVideo(manager, file, midSong == true);
      case 'startDialogue':
        (file:Dynamic, ?music:String) ->
        {
          final lines = funkin.modding.psych.PsychDialogue.readLines(file);
          if (lines != null) PsychApi.startDialogue(manager, lines, music);
        };
      case 'startNextDialogue':
        () -> manager.callAll('onNextDialogue', [++manager.dialogueCount]);
      case 'skipDialogue':
        () -> manager.callAll('onSkipDialogue', [manager.dialogueCount]);
      case 'spawnNoteSplashOnNote':
        (note:Dynamic) ->
        {
          final data = funkin.modding.psych.PsychNoteAccess.dataOf(note);
          final strumline = data != null && !data.getMustHitNote() ? game.opponentStrumline : game.playerStrumline;
          if (data != null && strumline != null && !funkin.modding.psych.PsychSplash.handleHit(game, strumline, data)) strumline.playNoteSplash(data.getDirection());
        };
      case 'spawnNoteSplash':
        (?x:Float, ?y:Float, ?data:Int, ?note:Dynamic) -> game.playerStrumline?.playNoteSplash((data ?? 0) % 4);
      case 'strumPlayAnim':
        (isDad:Bool, id:Int, ?time:Float) -> (isDad ? game.opponentStrumline : game.playerStrumline)?.playConfirm(id % 4);
      case 'invalidateNote':
        (note:FlxObject) -> note.kill();
      case 'checkForAchievement':
        (?names:Array<String>) -> null;
      case 'exitSong':
        () -> PsychLuaFunctions.exitSong(game);
      case 'openPauseMenu':
        () -> game.pause();
      case 'startLuasNamed':
        (file:String) -> manager.addScript(file);
      case 'startHScriptsNamed' | 'initHScript':
        (file:String) -> manager.addHScriptFile(file);
      default:
        null;
    };
  }
}
#end
