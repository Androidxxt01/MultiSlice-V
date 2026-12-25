package funkin.modding.lua;

#if FEATURE_LUA
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.input.gamepad.FlxGamepadInputID;
import flixel.input.keyboard.FlxKey;
import flixel.util.FlxColor;
import funkin.modding.psych.PsychClass;
import funkin.modding.psych.PsychRating;

using StringTools;

/**
 * More classes of Psych Engine 0.6, 0.7 and 1.0 for scripts: the script helpers, the menus and the objects that mods make.
 */
@:access(funkin.modding.lua.LuaFunctions)
@:access(funkin.modding.lua.LuaScriptManager)
@:access(funkin.modding.lua.PsychApi)
@:access(funkin.modding.lua.PsychExtraFunctions)
@:access(funkin.modding.lua.PsychLuaFunctions)
class PsychLibrary
{
  public static final NAMES:Array<String> = [
    'LuaUtils', 'FunkinLua', 'CustomSubstate', 'MainMenuState', 'OptionsState', 'FreeplayState', 'StoryMenuState', 'TitleState', 'CreditsState',
    'ModsMenuState', 'AchievementsMenuState', 'Rating', 'InputFormatter', 'AttachedSprite', 'AttachedText', 'Bar', 'CutsceneHandler', 'ColorSwap',
    'NoteSplash', 'TJSON', 'StageData'
  ];

  static final MENUS:Array<String> = [
    'MainMenuState', 'OptionsState', 'FreeplayState', 'StoryMenuState', 'TitleState', 'CreditsState', 'ModsMenuState', 'AchievementsMenuState'
  ];

  final manager:LuaScriptManager;

  public function new(manager:LuaScriptManager)
  {
    this.manager = manager;
  }

  public function create(name:String):Null<PsychClass>
  {
    if (MENUS.contains(name)) return menu(name);
    return switch (name)
    {
      case 'LuaUtils': luaUtils(new PsychClass(name));
      case 'FunkinLua': funkinLua();
      case 'CustomSubstate': customSubstate();
      case 'Rating': new PsychClass(name, PsychRating).creates(args -> new PsychRating(Std.string(args[0])));
      case 'InputFormatter': inputFormatter();
      case 'AttachedSprite':
        new PsychClass(name).creates(args -> new funkin.modding.psych.PsychAttachedSprite(args[0], args[1], args[2], args[3] == true));
      case 'AttachedText':
        new PsychClass(name).creates(args -> new funkin.modding.psych.PsychAttachedSprite.PsychAttachedText(text(args[0]), number(args[1]), number(args[2]),
          args[3] == true, number(args[4], 1)));
      case 'Bar':
        new PsychClass(name).creates(args -> new funkin.modding.psych.PsychHud.PsychBar(number(args[0]), number(args[1]), args[2] == null ? 'healthBar' : text(args[2]),
          args[3], number(args[4]), number(args[5], 1)));
      case 'CutsceneHandler': new PsychClass(name).creates(args -> new funkin.modding.psych.PsychCutsceneHandler(args[0] != false));
      case 'ColorSwap': new PsychClass(name).creates(_ -> new funkin.modding.psych.PsychColorSwap());
      case 'NoteSplash': noteSplash();
      case 'TJSON': new PsychClass(name).value('parse', (json:String, ?file:String) -> funkin.util.file.JsonUtil.parseLenient(json))
          .value('encode', (data:Dynamic, ?style:Dynamic) -> haxe.Json.stringify(data, null, style == null ? null : '\t'));
      case 'StageData': stageData();
      default: null;
    };
  }

  static function text(value:Dynamic):String
  {
    return value == null ? '' : Std.string(value);
  }

  static function number(value:Dynamic, fallback:Float = 0):Float
  {
    return LuaFunctions.toFloat(value, fallback);
  }

  function luaUtils(result:PsychClass):PsychClass
  {
    return result.value('Function_Stop', LuaScript.FUNCTION_STOP)
      .value('Function_Continue', LuaScript.FUNCTION_CONTINUE)
      .value('Function_StopLua', LuaScript.FUNCTION_STOP_LUA)
      .value('Function_StopHScript', LuaScript.FUNCTION_STOP_HSCRIPT)
      .value('Function_StopAll', LuaScript.FUNCTION_STOP_ALL)
      .value('getObjectDirectly', (name:String, ?texts:Bool, ?maps:Bool) -> LuaFunctions.getPath(manager, name))
      .value('getTextObject', (name:String) -> LuaFunctions.textOf(manager, name))
      .value('getTargetInstance', () -> target())
      .value('getLowestCharacterGroup', () -> PsychDrawOrder.lowestCharacter(manager.game))
      .value('getPropertyLoop', (parts:Array<String>, ?texts:Bool, ?whole:Bool, ?maps:Bool) -> LuaFunctions.getPath(manager,
        (whole == false ? parts : parts.slice(0, Std.int(Math.max(1, parts.length - 1)))).join('.')))
      .value('getVarInArray', (instance:Dynamic, name:String, ?maps:Bool) -> readFrom(instance, name))
      .value('setVarInArray', (instance:Dynamic, name:String, value:Dynamic, ?maps:Bool) ->
      {
        writeTo(instance, name, value);
        return value;
      })
      .value('getGroupStuff', (item:Dynamic, name:String, ?maps:Bool) -> readFrom(item, name))
      .value('setGroupStuff', (item:Dynamic, name:String, value:Dynamic, ?maps:Bool) ->
      {
        writeTo(item, name, value);
        return value;
      })
      .value('isMap', (value:Dynamic) -> Std.isOfType(value, haxe.Constraints.IMap))
      .value('isOfTypes', (value:Dynamic, types:Array<Dynamic>) -> Lambda.exists(types, type -> Std.isOfType(value, type)))
      .value('isLuaSupported', (value:Dynamic) -> value == null || Lambda.exists(([Bool, Int, Float, String, Array] : Array<Dynamic>), type -> Std.isOfType(value, type)))
      .value('blendModeFromString', (name:String) -> blend(name))
      .value('cameraFromString', (name:String) -> manager.getCamera(name))
      .value('getTweenTypeByString', (?name:String) -> PsychApi.tweenType(name))
      .value('getTweenEaseByString', (?name:String) -> LuaFunctions.getEase(name))
      .value('getLuaTween', (options:Dynamic) -> options == null ? null : {
        type: PsychApi.tweenType(options.type),
        startDelay: number(options.startDelay),
        onUpdate: options.onUpdate,
        onStart: options.onStart,
        onComplete: options.onComplete,
        loopDelay: number(options.loopDelay),
        ease: LuaFunctions.getEase(options.ease)
      })
      .value('typeToString', (type:Int) -> 'unknown type')
      .value('formatVariable', (tag:String) -> LuaScriptManager.cleanTag(tag))
      .value('getBuildTarget', () -> MultiSlice.getPlatform() == 'web' ? 'browser' : MultiSlice.getPlatform())
      .value('getModSetting', (tag:String, ?mod:String) -> PsychLuaFunctions.modSetting(mod ?? '', tag))
      .value('loadFrames', (sprite:FlxSprite, image:String, ?type:String) -> PsychApi.loadFramesOf(null, message -> LuaScriptManager.showMessage(message,
        FlxColor.RED), manager, sprite, image, type ?? 'auto'))
      .value('addAnimByIndices', (tag:String, name:String, prefix:String, ?indices:Dynamic, ?framerate:Float, ?loop:Bool) ->
      {
        final sprite:Null<FlxSprite> = LuaFunctions.getObject(manager, tag);
        if (sprite == null) return false;
        sprite.animation.addByIndices(name, prefix, LuaFunctions.parseIndices(indices ?? '0'), '', framerate ?? 24, loop == true);
        if (sprite.animation.curAnim == null) sprite.animation.play(name, true);
        return true;
      })
      .value('cancelTween', (tag:String) ->
      {
        LuaFunctions.cancelTween(manager, tag);
        return null;
      })
      .value('cancelTimer', (tag:String) ->
      {
        manager.timers.get(tag)?.cancel();
        manager.timers.remove(tag);
        return null;
      })
      .value('tweenPrepare', (tag:String, path:String) ->
      {
        if (tag != null) LuaFunctions.cancelTween(manager, tag);
        return LuaFunctions.getPath(manager, path);
      })
      .value('resetSpriteTag', (tag:String) -> destroyObject(tag))
      .value('resetTextTag', (tag:String) -> destroyObject(tag))
      .value('destroyObject', (tag:String) -> destroyObject(tag));
  }

  function target():Dynamic
  {
    final over:Null<funkin.play.GameOverSubState> = funkin.play.GameOverSubState.instance;
    return manager.game.isPlayerDying && over != null ? over : manager.game;
  }

  function readFrom(instance:Dynamic, name:String):Dynamic
  {
    if (instance == null) return null;
    if (instance == manager.game) return LuaFunctions.getPath(manager, name);
    return LuaFunctions.getChain(instance, name);
  }

  function writeTo(instance:Dynamic, name:String, value:Dynamic):Void
  {
    if (instance == null) return;
    if (instance == manager.game) LuaFunctions.setPath(manager, name, value);
    else
      LuaFunctions.setChain(instance, name, value);
  }

  function destroyObject(tag:String):Dynamic
  {
    final object:Null<flixel.FlxBasic> = manager.sprites.get(tag) ?? (manager.texts.get(tag) : flixel.FlxBasic);
    if (object == null) return null;
    PsychDrawOrder.remove(manager.game, object, true);
    manager.sprites.remove(tag);
    manager.texts.remove(tag);
    object.destroy();
    return null;
  }

  public static function blend(name:Null<String>):openfl.display.BlendMode
  {
    return switch (text(name).toLowerCase().trim())
    {
      case 'add': ADD;
      case 'alpha': ALPHA;
      case 'darken': DARKEN;
      case 'difference': DIFFERENCE;
      case 'erase': ERASE;
      case 'hardlight': HARDLIGHT;
      case 'invert': INVERT;
      case 'layer': LAYER;
      case 'lighten': LIGHTEN;
      case 'multiply': MULTIPLY;
      case 'overlay': OVERLAY;
      case 'screen': SCREEN;
      case 'shader': SHADER;
      case 'subtract': SUBTRACT;
      default: NORMAL;
    };
  }

  /**
   * In Psych Engine 0.6 the functions of `LuaUtils` were in `FunkinLua`.
   */
  function funkinLua():PsychClass
  {
    return luaUtils(new PsychClass('FunkinLua')).value('customFunctions', new Map<String, Dynamic>())
      .getter('lastCalledScript', () -> manager.scripts[manager.scripts.length - 1])
      .value('getInstance', () -> target())
      .value('getPropertyLoopThingWhatever', (parts:Array<String>, ?texts:Bool, ?whole:Bool) -> LuaFunctions.getPath(manager,
        (whole == false ? parts : parts.slice(0, Std.int(Math.max(1, parts.length - 1)))).join('.')))
      .value('getBool', (name:String) -> manager.scripts[manager.scripts.length - 1]?.get(name) == true)
      .value('luaTrace', (message:String, ?ignoreCheck:Bool, ?deprecated:Bool, ?color:FlxColor) ->
      {
        LuaScriptManager.showMessage(message, color ?? FlxColor.WHITE);
        return null;
      });
  }

  function customSubstate():PsychClass
  {
    final substate = PsychExtraFunctions.PsychCustomSubstate;
    return new PsychClass('CustomSubstate').getter('instance', () -> substate.instance)
      .getter('name', () -> @:privateAccess substate.instance?.name ?? 'unnamed')
      .value('openCustomSubstate', (name:String, ?pauseGame:Bool) ->
      {
        substate.open(manager, name, pauseGame == true);
        return null;
      })
      .value('closeCustomSubstate', () -> substate.closeCurrent())
      .value('insertToCustomSubstate', (tag:String, ?position:Int) ->
      {
        final object:Null<flixel.FlxBasic> = LuaFunctions.getBasic(manager, tag);
        return object != null && substate.insertObject(position ?? -1, object);
      });
  }

  function menu(name:String):PsychClass
  {
    final result:PsychClass = new PsychClass(name).creates(_ -> new PsychMenuTarget(name)).value('leftState', false);
    switch (name)
    {
      case 'MainMenuState':
        result.value('psychEngineVersion', PsychLuaFunctions.PSYCH_VERSION).value('curSelected', 0);
      case 'OptionsState':
        result.value('onPlayState', false);
      case 'FreeplayState':
        result.value('vocals', null).value('opponentVocals', null).value('destroyFreeplayVocals', () -> null);
      case 'StoryMenuState':
        result.value('weekCompleted', new Map<String, Bool>());
      case 'TitleState':
        result.value('muteKeys', [FlxKey.ZERO])
          .value('volumeDownKeys', [FlxKey.NUMPADMINUS, FlxKey.MINUS])
          .value('volumeUpKeys', [FlxKey.NUMPADPLUS, FlxKey.PLUS])
          .value('initialized', true)
          .value('closedState', true)
          .value('updateVersion', '');
      default:
    }
    return result;
  }

  static final KEY_NAMES:Map<Int, String> = [
    FlxKey.BACKSPACE => 'BckSpc', FlxKey.CONTROL => 'Ctrl', FlxKey.ALT => 'Alt', FlxKey.CAPSLOCK => 'Caps', FlxKey.PAGEUP => 'PgUp',
    FlxKey.PAGEDOWN => 'PgDown', FlxKey.ZERO => '0', FlxKey.ONE => '1', FlxKey.TWO => '2', FlxKey.THREE => '3', FlxKey.FOUR => '4', FlxKey.FIVE => '5',
    FlxKey.SIX => '6', FlxKey.SEVEN => '7', FlxKey.EIGHT => '8', FlxKey.NINE => '9', FlxKey.NUMPADZERO => '#0', FlxKey.NUMPADONE => '#1',
    FlxKey.NUMPADTWO => '#2', FlxKey.NUMPADTHREE => '#3', FlxKey.NUMPADFOUR => '#4', FlxKey.NUMPADFIVE => '#5', FlxKey.NUMPADSIX => '#6',
    FlxKey.NUMPADSEVEN => '#7', FlxKey.NUMPADEIGHT => '#8', FlxKey.NUMPADNINE => '#9', FlxKey.NUMPADMULTIPLY => '#*', FlxKey.NUMPADPLUS => '#+',
    FlxKey.NUMPADMINUS => '#-', FlxKey.NUMPADPERIOD => '#.', FlxKey.SEMICOLON => ';', FlxKey.COMMA => ',', FlxKey.PERIOD => '.',
    FlxKey.GRAVEACCENT => '`', FlxKey.LBRACKET => '[', FlxKey.RBRACKET => ']', FlxKey.QUOTE => "'", FlxKey.PRINTSCREEN => 'PrtScrn', FlxKey.NONE => '---'
  ];

  static function readable(label:Null<String>):String
  {
    if (label == null || label.toLowerCase() == 'null' || label.toLowerCase() == 'none') return '---';
    return [for (part in label.split('_')) part.charAt(0).toUpperCase() + part.substr(1).toLowerCase()].join(' ');
  }

  static function inputFormatter():PsychClass
  {
    return new PsychClass('InputFormatter').value('getKeyName', (key:Int) -> KEY_NAMES.get(key) ?? readable(FlxKey.toStringMap.get(key)))
      .value('getGamepadName', (key:Int) -> readable(FlxGamepadInputID.toStringMap.get(key)));
  }

  function noteSplash():PsychClass
  {
    return new PsychClass('NoteSplash').value('defaultNoteSplash', 'noteSplashes/noteSplashes')
      .value('DEFAULT_SKIN', 'noteSplashes/noteSplashes')
      .value('configs', new Map<String, Dynamic>())
      .value('getSplashSkinPostfix', () -> '')
      .value('precacheConfig', (?skin:String) -> null);
  }

  function stageData():PsychClass
  {
    return new PsychClass('StageData').value('getStageFile', (stage:String) -> PsychLuaFunctions.stageFile(manager, stage))
      .value('vanillaSongStage', (song:String) -> funkin.modding.psych.PsychChartConverter.vanillaSongStage(song))
      .value('dummy', () -> PsychLuaFunctions.stageFile(manager, 'dummy'))
      .value('forceNextDirectory', null)
      .value('loadDirectory', (?song:Dynamic) -> null)
      .value('reservedNames', ['gf', 'gfGroup', 'dad', 'dadGroup', 'boyfriend', 'boyfriendGroup']);
  }

  /**
   * Leaves the song for the menu that a script made with `new`.
   */
  public static function openMenu(manager:LuaScriptManager, menu:PsychMenuTarget):Void
  {
    if (funkin.play.PlayStatePlaylist.isStoryMode) funkin.play.PlayStatePlaylist.reset();
    manager.game.deathCounter = 0;
    funkin.ui.transition.Transition.switchState(switch (menu.name)
    {
      case 'FreeplayState': () -> funkin.ui.freeplay.FreeplayState.build({forceSkipIntro: true});
      case 'StoryMenuState': () -> new funkin.ui.story.StoryMenuState();
      case 'OptionsState': () -> new funkin.ui.options.OptionsState();
      case 'TitleState': () -> new funkin.ui.title.TitleState();
      case 'CreditsState': () -> new funkin.ui.credits.CreditsState();
      case 'ModsMenuState': () -> new funkin.ui.modmenu.ModMenuState();
      default: () -> new funkin.ui.mainmenu.MainMenuState();
    }, {shouldStopMusic: true});
  }
}

/**
 * A menu of Psych Engine that a script wants to open.
 */
class PsychMenuTarget
{
  public final name:String;

  public function new(name:String)
  {
    this.name = name;
  }
}
#end
