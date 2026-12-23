package funkin.engine;

import flixel.util.FlxColor;
import funkin.engine.EngineField;
import haxe.Json;

/**
 * The engine's own settings: identity, gameplay rules, HUD and screens.
 * Values come from the code (`EngineDefaults`), then from `data/engine.json` in each loaded mod, in load order.
 * Edit them in game with the Engine Editor.
 */
class EngineConfig
{
  public static final FILE_PATH:String = 'data/engine.json';

  public static final SECTIONS:Array<String> = ['identity', 'gameplay', 'hud', 'screens', 'options'];

  public static final SECTION_NAMES:Map<String, String> = [
    'identity' => 'Identity',
    'gameplay' => 'Gameplay Rules',
    'hud' => 'HUD',
    'screens' => 'Screens',
    'options' => 'Options'
  ];

  public static var name:String = 'MultiSlice';
  public static var versionText:String = 'FNF {funkinVersion} | {name} {engineVersion} ({release})';
  public static var windowTitle:String = '';
  public static var icon:String = '';
  public static var storyColor:FlxColor = 0xFFF9CF51;
  public static var discordClientId:String = '';

  public static var perfectWindow:Float = 5.0;
  public static var killerWindow:Float = 12.5;
  public static var sickWindow:Float = 45.0;
  public static var goodWindow:Float = 90.0;
  public static var badWindow:Float = 135.0;
  public static var shitWindow:Float = 160.0;
  public static var maxScore:Int = 500;
  public static var minScore:Float = 9.0;
  public static var missScore:Int = -100;
  public static var ghostMissScore:Float = -10.0;
  public static var startingHealth:Float = 50.0;
  public static var killerHealth:Float = 2.0;
  public static var sickHealth:Float = 1.5;
  public static var goodHealth:Float = 0.75;
  public static var badHealth:Float = 0.0;
  public static var shitHealth:Float = -1.0;
  public static var holdHealth:Float = 6.0;
  public static var missHealth:Float = -4.0;
  public static var ghostMissHealth:Float = -4.0;
  public static var mineHealth:Float = -15.0;

  public static var scoreText:String = '';
  public static var botplayText:String = '';
  public static var healthBarPosition:String = 'auto';
  public static var opponentColor:FlxColor = 0xFFFF0000;
  public static var playerColor:FlxColor = 0xFF66FF33;
  public static var showIcons:Bool = true;
  public static var showScore:Bool = true;
  public static var popups:Bool = true;

  public static var startScreen:String = 'title';
  public static var titleIntro:Bool = true;

  /**
   * New default values for player options, applied once when they change.
   */
  public static var optionDefaults:Map<String, Dynamic> = [];

  /**
   * Options that always use their default value and are hidden from the Options menu.
   */
  public static var lockedOptions:Array<String> = [];

  /**
   * Option names hidden from the Options menu.
   */
  public static var hiddenOptions:Array<String> = [];

  /**
   * The mods whose `data/engine.json` changed something, in load order.
   */
  public static var sources(default, null):Array<String> = [];

  public static final OPTIONS:Array<EngineOption> = [
    {key: 'downscroll', name: 'Downscroll', type: BOOL},
    {key: 'middlescroll', name: 'Middlescroll', type: BOOL},
    {key: 'opponentNotes', name: 'Opponent Notes', type: BOOL},
    {key: 'ghostTapping', name: 'Ghost Tapping', type: BOOL},
    {key: 'modcharts', name: 'Modcharts', type: BOOL},
    {key: 'naughtyness', name: 'Naughtyness', type: BOOL},
    {key: 'noReset', name: 'Disable Reset Key', type: BOOL},
    {key: 'hitsoundVolume', name: 'Hitsound Volume', type: INT, min: 0, max: 100},
    {key: 'musicVolume', name: 'Music Volume', type: INT, min: 0, max: 100},
    {key: 'vocalsVolume', name: 'Vocals Volume', type: INT, min: 0, max: 100},
    {key: 'sfxVolume', name: 'SFX Volume', type: INT, min: 0, max: 100},
    {key: 'noteSplashes', name: 'Note Splashes', type: BOOL},
    {key: 'splashOpacity', name: 'Splash Opacity', type: INT, min: 0, max: 100},
    {key: 'holdCovers', name: 'Hold Covers', type: BOOL},
    {key: 'strumlineBackgroundOpacity', name: 'Strumline Background', type: INT, min: 0, max: 100},
    {key: 'hideHud', name: 'Hide HUD', type: BOOL},
    {key: 'healthBarOpacity', name: 'Health Bar Opacity', type: INT, min: 0, max: 100},
    {key: 'iconBop', name: 'Icon Bop', type: BOOL},
    {key: 'legacyHud', name: 'Legacy HUD', type: BOOL},
    {key: 'scoreZoom', name: 'Score Zoom', type: BOOL},
    {key: 'ratingPopups', name: 'Rating Popups', type: BOOL},
    {key: 'zoomCamera', name: 'Camera Zooms', type: BOOL},
    {key: 'flashingLights', name: 'Flashing Lights', type: BOOL},
    {key: 'galaxyMenu', name: 'Galaxy Menu', type: BOOL},
    {key: 'loadingScreen', name: 'Loading Screen', type: TEXT},
    {key: 'stickerSpeed', name: 'Stickers', type: TEXT},
    {key: 'subtitles', name: 'Subtitles', type: BOOL},
    {key: 'lowQuality', name: 'Low Quality', type: BOOL},
    {key: 'shaders', name: 'Shaders', type: BOOL},
    {key: 'antialiasing', name: 'Antialiasing', type: BOOL},
    {key: 'spriteQuality', name: 'Adaptive Sprites', type: TEXT},
    {key: 'framerate', name: 'FPS', type: INT, min: 30, max: 360},
    {key: 'unlockedFramerate', name: 'Unlocked Framerate', type: BOOL},
    {key: 'autoPause', name: 'Pause on Unfocus', type: BOOL},
    {key: 'autoFullscreen', name: 'Launch in Fullscreen', type: BOOL},
    {key: 'enabledDiscordRPC', name: 'Discord RPC', type: BOOL},
    {key: 'stickDeadZone', name: 'Stick Dead Zone', type: INT, min: 0, max: 100},
    {key: 'stickDiagonals', name: 'Stick Diagonals', type: BOOL},
    {key: 'touchCursor', name: 'Touch Cursor', type: BOOL},
    {key: 'hitboxOpacity', name: 'Hitbox Opacity', type: INT, min: 0, max: 100},
    {key: 'invisibleHitbox', name: 'Invisible Hitbox', type: BOOL},
    {key: 'screenshotButton', name: 'Screenshot Button', type: BOOL}
  ];

  /**
   * Names of every option in the Options menus that can be hidden.
   */
  public static final OPTION_NAMES:Array<String> = [
    'Language', 'Naughtyness', 'Downscroll', 'Middlescroll', 'Opponent Notes', 'Ghost Tapping', 'Modcharts', 'Hitsound Volume', 'Music Volume',
    'Vocals Volume', 'SFX Volume', 'Disable Reset Key', 'Stick Dead Zone', 'Stick Diagonals', 'Bluetooth Controllers', 'Subtitles', 'Video Quality', 'Video Audio Language', 'Pause on Unfocus',
    'Launch in Fullscreen', 'Discord RPC', 'VSync', 'Low Latency', 'Unlocked Framerate',
    'FPS', 'Low Quality', 'Shaders', 'Antialiasing', 'Adaptive Sprites', 'Renderer', 'Resolution', 'Debug Display', 'Debug Display BG', 'FPS Boost', 'Note Splashes',
    'Splash Opacity', 'Hold Covers', 'Strumline Background', 'Hide HUD', 'Health Bar Opacity', 'Icon Bop', 'Legacy HUD', 'Score Zoom', 'Rating Popups',
    'Camera Zooms', 'Flashing Lights', 'Galaxy Menu', 'Loading Screen', 'Stickers', 'Hitbox Mode', 'Hitbox Opacity', 'Invisible Hitbox',
    'Invisible Pause Button', 'Chart Editor in Pause', 'Screenshot Button', 'Volume Buttons', 'Haptics', 'Haptics Intensity', 'Haptics Feel',
    'Hold Note Haptics', 'Miss Haptics', 'Opponent Haptics', 'Touch Cursor', 'Screen Style'
  ];

  static var fieldList:Null<Array<EngineField>> = null;

  /**
   * Every value the editor can change, with the value this build started with.
   */
  public static function fields():Array<EngineField>
  {
    if (fieldList != null) return fieldList;
    final list:Array<EngineField> = [];
    function add(id:String, label:String, description:String, type:EngineFieldType, read:Void->Dynamic, write:Dynamic->Void, ?min:Float,
        ?max:Float, ?step:Float, ?choices:Array<String>):Void
    {
      list.push({
        id: id,
        section: id.split('.')[0],
        label: label,
        description: description,
        type: type,
        factory: read(),
        read: read,
        write: write,
        min: min,
        max: max,
        step: step,
        choices: choices
      });
    }

    add('identity.name', 'Engine Name', 'Shown in the version text, window title, logs and charts it saves.', TEXT, () -> name, v -> name = v);
    add('identity.versionText', 'Version Text', 'The text in the corner of the main menu. {name}, {version}, {engineVersion}, {funkinVersion} and {release} are replaced.', TEXT, () -> versionText,
      v -> versionText = v);
    add('identity.windowTitle', 'Window Title', 'Title of the game window. Empty keeps the one from the project. {name} and {version} are replaced.', TEXT,
      () -> windowTitle, v -> windowTitle = v);
    add('identity.icon', 'Window Icon', 'A PNG in the mod or game files used as the window icon, like images/icon.png. Empty keeps the default.', TEXT,
      () -> icon, v -> icon = v);
    add('identity.storyColor', 'Story Menu Color', 'Background color of weeks that don\'t set their own.', COLOR, () -> storyColor, v -> storyColor = v);
    add('identity.discordClientId', 'Discord App ID', 'Your Discord application for Rich Presence. Empty uses the MultiSlice one. Applies on the next start.',
      TEXT, () -> discordClientId, v -> discordClientId = v);

    add('gameplay.perfectWindow', 'Perfect Window', 'Hits closer than this, in milliseconds, get the full score.', FLOAT, () -> perfectWindow,
      v -> perfectWindow = v, 0, 100, 0.5);
    add('gameplay.sickWindow', 'Sick Window', 'The largest timing, in milliseconds, that is still a Sick.', FLOAT, () -> sickWindow, v -> sickWindow = v, 1,
      300, 1);
    add('gameplay.goodWindow', 'Good Window', 'The largest timing, in milliseconds, that is still a Good.', FLOAT, () -> goodWindow, v -> goodWindow = v, 1,
      300, 1);
    add('gameplay.badWindow', 'Bad Window', 'The largest timing, in milliseconds, that is still a Bad.', FLOAT, () -> badWindow, v -> badWindow = v, 1, 300,
      1);
    add('gameplay.shitWindow', 'Shit Window', 'The largest timing, in milliseconds, that can still hit a note. Later is a miss.', FLOAT, () -> shitWindow,
      v -> shitWindow = v, 1, 400, 1);
    add('gameplay.maxScore', 'Max Score', 'Score for a perfect hit.', INT, () -> maxScore, v -> maxScore = v, 0, 100000, 10);
    add('gameplay.minScore', 'Min Score', 'Score added to every hit, even the latest.', FLOAT, () -> minScore, v -> minScore = v, 0, 10000, 1);
    add('gameplay.missScore', 'Miss Score', 'Score for a missed note.', INT, () -> missScore, v -> missScore = v, -100000, 0, 10);
    add('gameplay.ghostMissScore', 'Ghost Miss Score', 'Score for pressing with no note to hit when Ghost Tapping is off.', FLOAT, () -> ghostMissScore,
      v -> ghostMissScore = v, -100000, 0, 1);
    add('gameplay.startingHealth', 'Starting Health', 'Health at the start of a song, in percent.', FLOAT, () -> startingHealth, v -> startingHealth = v, 1,
      100, 1);
    add('gameplay.sickHealth', 'Sick Health', 'Health for a Sick, in percent.', FLOAT, () -> sickHealth, v -> sickHealth = v, -100, 100, 0.25);
    add('gameplay.goodHealth', 'Good Health', 'Health for a Good, in percent.', FLOAT, () -> goodHealth, v -> goodHealth = v, -100, 100, 0.25);
    add('gameplay.badHealth', 'Bad Health', 'Health for a Bad, in percent.', FLOAT, () -> badHealth, v -> badHealth = v, -100, 100, 0.25);
    add('gameplay.shitHealth', 'Shit Health', 'Health for a Shit, in percent.', FLOAT, () -> shitHealth, v -> shitHealth = v, -100, 100, 0.25);
    add('gameplay.holdHealth', 'Hold Health', 'Health per second while holding a sustain, in percent.', FLOAT, () -> holdHealth, v -> holdHealth = v, -100, 100,
      0.25);
    add('gameplay.missHealth', 'Miss Health', 'Health for a missed note, in percent.', FLOAT, () -> missHealth, v -> missHealth = v, -100, 0, 0.25);
    add('gameplay.ghostMissHealth', 'Ghost Miss Health', 'Health for pressing with no note to hit when Ghost Tapping is off, in percent.', FLOAT,
      () -> ghostMissHealth, v -> ghostMissHealth = v, -100, 0, 0.25);
    add('gameplay.mineHealth', 'Mine Health', 'Health for hitting a mine, in percent.', FLOAT, () -> mineHealth, v -> mineHealth = v, -100, 0, 0.25);

    add('hud.scoreText', 'Score Text', 'The text under the health bar. Empty keeps the default. Use {score}, {breaks}, {misses}, {accuracy}, {combo} and {rating}.',
      TEXT, () -> scoreText, v -> scoreText = v);
    add('hud.botplayText', 'Botplay Text', 'The text shown while Botplay is on. Empty keeps the default.', TEXT, () -> botplayText, v -> botplayText = v);
    add('hud.healthBarPosition', 'Health Bar Position', 'Auto follows Downscroll.', CHOICE, () -> healthBarPosition, v -> healthBarPosition = v, null, null,
      null, ['auto', 'bottom', 'top']);
    add('hud.opponentColor', 'Opponent Bar Color', 'Left side of the health bar when the character has no color.', COLOR, () -> opponentColor,
      v -> opponentColor = v);
    add('hud.playerColor', 'Player Bar Color', 'Right side of the health bar when the character has no color.', COLOR, () -> playerColor,
      v -> playerColor = v);
    add('hud.showIcons', 'Health Icons', 'Shows the character icons on the health bar.', BOOL, () -> showIcons, v -> showIcons = v);
    add('hud.showScore', 'Show Score', 'Shows the score text.', BOOL, () -> showScore, v -> showScore = v);
    add('hud.popups', 'Ratings and Combo', 'Shows the rating and combo popups. Players can still turn them off.', BOOL, () -> popups, v -> popups = v);

    add('screens.startScreen', 'Start Screen', 'The first screen after the game loads.', CHOICE, () -> startScreen, v -> startScreen = v, null, null, null,
      ['title', 'main-menu', 'freeplay', 'story-menu']);
    add('screens.titleIntro', 'Title Intro', 'Plays the intro texts before the title screen. Off goes straight to the logo.', BOOL, () -> titleIntro,
      v -> titleIntro = v);

    fieldList = list;
    return list;
  }

  public static function field(id:String):Null<EngineField>
  {
    for (entry in fields())
      if (entry.id == id) return entry;
    return null;
  }

  public static function option(key:String):Null<EngineOption>
  {
    for (entry in OPTIONS)
      if (entry.key == key) return entry;
    return null;
  }

  /**
   * The values this build starts with: the factory values plus `EngineDefaults`.
   */
  public static function baseValues():Map<String, Dynamic>
  {
    final result:Map<String, Dynamic> = factoryValues();
    for (key => value in EngineDefaults.VALUES)
      result.set(key, value);
    return normalize(result);
  }

  /**
   * Converts values read from files, like `#RRGGBB` colors, to the types the engine uses.
   */
  public static function normalize(values:Map<String, Dynamic>):Map<String, Dynamic>
  {
    for (entry in fields())
      if (values.exists(entry.id)) values.set(entry.id, coerce(entry, values.get(entry.id)));
    return values;
  }

  public static function factoryValues():Map<String, Dynamic>
  {
    final result:Map<String, Dynamic> = [];
    for (entry in fields())
      result.set(entry.id, entry.factory);
    result.set('options.defaults', {});
    result.set('options.locked', []);
    result.set('options.hidden', []);
    return result;
  }

  /**
   * The values in use right now.
   */
  public static function snapshot():Map<String, Dynamic>
  {
    final result:Map<String, Dynamic> = [];
    for (entry in fields())
      result.set(entry.id, entry.read());
    final defaults:Dynamic = {};
    for (key => value in optionDefaults)
      Reflect.setField(defaults, key, value);
    result.set('options.defaults', defaults);
    result.set('options.locked', lockedOptions.copy());
    result.set('options.hidden', hiddenOptions.copy());
    return result;
  }

  /**
   * Reads the code defaults and every loaded mod's `data/engine.json`, then applies them.
   */
  public static function reload():Void
  {
    final values:Map<String, Dynamic> = baseValues();
    sources = [];
    for (file in modFiles())
    {
      final parsed:Null<Dynamic> = parse(file.text);
      if (parsed == null) continue;
      merge(values, flatten(parsed));
      sources.push(file.id);
    }
    set(values);
    apply();
  }

  /**
   * Uses these values without reading any file.
   */
  public static function set(values:Map<String, Dynamic>):Void
  {
    for (entry in fields())
    {
      final value:Dynamic = coerce(entry, values.exists(entry.id) ? values.get(entry.id) : entry.factory);
      entry.write(value);
    }
    optionDefaults = [];
    final defaults:Dynamic = values.get('options.defaults');
    if (defaults != null && Reflect.isObject(defaults))
    {
      for (key in Reflect.fields(defaults))
        if (option(key) != null) optionDefaults.set(key, Reflect.field(defaults, key));
    }
    lockedOptions = stringList(values.get('options.locked')).filter(key -> optionDefaults.exists(key));
    hiddenOptions = stringList(values.get('options.hidden'));
  }

  /**
   * Pushes the values to the game: window, colors and player options.
   */
  public static function apply():Void
  {
    funkin.util.Constants.COLOR_HEALTH_BAR_RED = opponentColor;
    funkin.util.Constants.COLOR_HEALTH_BAR_GREEN = playerColor;
    applyWindow();
    applyOptions();
  }

  public static function isOptionHidden(optionName:String):Bool
  {
    if (hiddenOptions.contains(optionName)) return true;
    for (key in lockedOptions)
    {
      final entry:Null<EngineOption> = option(key);
      if (entry != null && entry.name == optionName) return true;
    }
    return false;
  }

  /**
   * Replaces `{key}` in a text with the given values.
   */
  public static function format(template:String, values:Dynamic):String
  {
    var result:String = template;
    for (key in Reflect.fields(values))
      result = StringTools.replace(result, '{' + key + '}', Std.string(Reflect.field(values, key)));
    return result;
  }

  public static function formatIdentity(template:String):String
  {
    return format(template, {
      name: name,
      version: funkin.util.Constants.VERSION,
      engineVersion: funkin.util.Constants.ENGINE_VERSION,
      funkinVersion: funkin.util.Constants.FUNKIN_VERSION,
      release: funkin.util.Constants.RELEASE_LABEL
    });
  }

  /**
   * The values that differ from `base`, as the nested JSON of `data/engine.json`.
   */
  public static function toJson(values:Map<String, Dynamic>, ?base:Map<String, Dynamic>):String
  {
    final reference:Map<String, Dynamic> = base ?? baseValues();
    final root:Dynamic = {};
    for (id in orderedIds(values))
    {
      final value:Dynamic = values.get(id);
      if (same(value, reference.get(id))) continue;
      final parts:Array<String> = id.split('.');
      var section:Dynamic = Reflect.field(root, parts[0]);
      if (section == null)
      {
        section = {};
        Reflect.setField(root, parts[0], section);
      }
      Reflect.setField(section, parts[1], toPlain(id, value));
    }
    return Json.stringify(root, null, '\t');
  }

  /**
   * The values that differ from the factory ones, as a new `EngineDefaults.hx`.
   */
  public static function toHaxe(values:Map<String, Dynamic>):String
  {
    final factory:Map<String, Dynamic> = factoryValues();
    final lines:Array<String> = [];
    for (id in orderedIds(values))
    {
      final value:Dynamic = values.get(id);
      if (same(value, factory.get(id))) continue;
      lines.push("    '" + id + "' => " + haxeLiteral(toPlain(id, value)));
    }
    final body:String = lines.length == 0 ? 'new Map<String, Dynamic>()' : '[\n' + lines.join(',\n') + '\n  ]';
    return 'package funkin.engine;\n\n/**\n * Values baked into this build of the engine. The Engine Editor writes this file with "Export to code".\n * Mods can still change them with `data/engine.json`.\n */\nclass EngineDefaults\n{\n  public static final VALUES:Map<String, Dynamic> = '
      + body + ';\n}\n';
  }

  public static function parse(text:Null<String>):Null<Dynamic>
  {
    if (text == null || StringTools.trim(text).length == 0) return null;
    try
    {
      final parsed:Dynamic = Json.parse(text);
      return Reflect.isObject(parsed) ? parsed : null;
    }
    catch (_:Dynamic)
    {
      return null;
    }
  }

  /**
   * Turns the nested JSON of `data/engine.json` into `section.key` values.
   */
  public static function flatten(data:Dynamic):Map<String, Dynamic>
  {
    final result:Map<String, Dynamic> = [];
    for (section in Reflect.fields(data))
    {
      final group:Dynamic = Reflect.field(data, section);
      if (group == null || !Reflect.isObject(group) || Std.isOfType(group, String) || Std.isOfType(group, Array)) continue;
      for (key in Reflect.fields(group))
        result.set('$section.$key', Reflect.field(group, key));
    }
    return result;
  }

  public static function merge(target:Map<String, Dynamic>, source:Map<String, Dynamic>):Void
  {
    for (key => value in source)
    {
      if (key == 'options.defaults' && Reflect.isObject(value))
      {
        final combined:Dynamic = Reflect.copy(target.get('options.defaults') ?? {});
        for (option in Reflect.fields(value))
          Reflect.setField(combined, option, Reflect.field(value, option));
        target.set(key, combined);
      }
      else if (key == 'options.locked' || key == 'options.hidden')
      {
        final combined:Array<String> = stringList(target.get(key));
        for (entry in stringList(value))
          if (!combined.contains(entry)) combined.push(entry);
        target.set(key, combined);
      }
      else
        target.set(key, value);
    }
  }

  public static function coerce(entry:EngineField, value:Dynamic):Dynamic
  {
    if (value == null) return entry.factory;
    return switch (entry.type)
    {
      case BOOL:
        Std.isOfType(value, Bool) ? value : Std.string(value) == 'true';
      case INT:
        final number:Null<Float> = toNumber(value);
        number == null ? entry.factory : Std.int(clamp(entry, number));
      case FLOAT:
        final number:Null<Float> = toNumber(value);
        number == null ? entry.factory : clamp(entry, number);
      case COLOR:
        toColor(value) ?? entry.factory;
      case CHOICE:
        final text:String = Std.string(value);
        entry.choices != null && entry.choices.contains(text) ? text : entry.factory;
      default:
        Std.string(value);
    }
  }

  public static function toColor(value:Dynamic):Null<FlxColor>
  {
    if (value == null) return null;
    if (Std.isOfType(value, Int)) return (value : Int);
    if (Std.isOfType(value, Float)) return Std.int(value);
    return FlxColor.fromString(Std.string(value));
  }

  public static function colorText(color:FlxColor):String
  {
    return '#' + StringTools.hex(color.red, 2) + StringTools.hex(color.green, 2) + StringTools.hex(color.blue, 2);
  }

  public static function getOption(key:String):Dynamic
  {
    try
    {
      return Reflect.getProperty(funkin.Preferences, key);
    }
    catch (_:Dynamic)
    {
      return null;
    }
  }

  public static function setOption(key:String, value:Dynamic):Bool
  {
    final entry:Null<EngineOption> = option(key);
    if (entry == null) return false;
    final converted:Dynamic = switch (entry.type)
    {
      case BOOL: Std.isOfType(value, Bool) ? value : Std.string(value) == 'true';
      case INT: Std.int(toNumber(value) ?? 0);
      default: Std.string(value);
    }
    try
    {
      if (same(getOption(key), converted)) return true;
      Reflect.setProperty(funkin.Preferences, key, converted);
      return true;
    }
    catch (_:Dynamic)
    {
      return false;
    }
  }

  static function applyWindow():Void
  {
    final window:Null<lime.ui.Window> = lime.app.Application.current?.window;
    if (window == null) return;
    if (windowTitle.length > 0) window.title = formatIdentity(windowTitle);
    if (icon.length > 0)
    {
      final path:String = StringTools.startsWith(icon, 'assets/') ? icon : 'assets/' + icon;
      try
      {
        if (openfl.utils.Assets.exists(path, IMAGE))
        {
          final image:Null<lime.graphics.Image> = lime.utils.Assets.getImage(path);
          if (image != null) window.setIcon(image);
        }
      }
      catch (_:Dynamic) {}
    }
  }

  static function applyOptions():Void
  {
    if (optionDefaults.keys().hasNext() == false) return;
    final save:flixel.util.FlxSave = new flixel.util.FlxSave();
    save.bind('engine-options', funkin.util.Constants.SAVE_PATH);
    var applied:Dynamic = save.data.applied;
    if (applied == null || !Reflect.isObject(applied)) applied = {};
    var changed:Bool = false;
    for (key => value in optionDefaults)
    {
      final text:String = Json.stringify(value);
      if (lockedOptions.contains(key))
      {
        setOption(key, value);
        continue;
      }
      if (Reflect.field(applied, key) == text) continue;
      if (setOption(key, value))
      {
        Reflect.setField(applied, key, text);
        changed = true;
      }
    }
    if (changed)
    {
      save.data.applied = applied;
      save.flush();
    }
    save.close();
  }

  static function modFiles():Array<{id:String, text:String}>
  {
    final result:Array<{id:String, text:String}> = [];
    #if sys
    for (mod in polymod.Polymod.getLoadedMods())
    {
      if (mod == null || mod.modPath == null) continue;
      final path:String = haxe.io.Path.join([mod.modPath, FILE_PATH]);
      if (!sys.FileSystem.exists(path)) continue;
      try
      {
        result.push({id: mod.id, text: sys.io.File.getContent(path)});
      }
      catch (_:Dynamic) {}
    }
    #end
    if (result.length == 0)
    {
      final assetPath:String = 'assets/' + FILE_PATH;
      if (openfl.utils.Assets.exists(assetPath, TEXT)) result.push({id: 'assets', text: openfl.utils.Assets.getText(assetPath)});
    }
    return result;
  }

  static function orderedIds(values:Map<String, Dynamic>):Array<String>
  {
    final ids:Array<String> = [for (entry in fields()) entry.id];
    for (extra in ['options.defaults', 'options.locked', 'options.hidden'])
      if (values.exists(extra)) ids.push(extra);
    return ids.filter(id -> values.exists(id));
  }

  static function toPlain(id:String, value:Dynamic):Dynamic
  {
    final entry:Null<EngineField> = field(id);
    if (entry != null && entry.type == COLOR)
    {
      final color:Null<FlxColor> = toColor(value);
      return color == null ? null : colorText(color);
    }
    return value;
  }

  static function haxeLiteral(value:Dynamic):String
  {
    if (value == null) return 'null';
    if (Std.isOfType(value, String)) return Json.stringify(value);
    if (Std.isOfType(value, Bool) || Std.isOfType(value, Int) || Std.isOfType(value, Float)) return Std.string(value);
    if (Std.isOfType(value, Array))
    {
      final items:Array<Dynamic> = value;
      return '[' + [for (item in items) haxeLiteral(item)].join(', ') + ']';
    }
    if (Reflect.isObject(value))
    {
      final keys:Array<String> = Reflect.fields(value);
      keys.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
      return '{' + [for (key in keys) '$key: ' + haxeLiteral(Reflect.field(value, key))].join(', ') + '}';
    }
    return Json.stringify(Std.string(value));
  }

  public static function same(a:Dynamic, b:Dynamic):Bool
  {
    if (a == b) return true;
    if (a == null || b == null) return false;
    if ((Std.isOfType(a, Float) || Std.isOfType(a, Int)) && (Std.isOfType(b, Float) || Std.isOfType(b, Int))) return Math.abs((a : Float) - (b : Float)) < 1e-9;
    return Json.stringify(a) == Json.stringify(b);
  }

  static function clamp(entry:EngineField, value:Float):Float
  {
    if (entry.min != null && value < entry.min) return entry.min;
    if (entry.max != null && value > entry.max) return entry.max;
    return value;
  }

  static function toNumber(value:Dynamic):Null<Float>
  {
    if (Std.isOfType(value, Int) || Std.isOfType(value, Float)) return (value : Float);
    final parsed:Float = Std.parseFloat(Std.string(value));
    return Math.isNaN(parsed) ? null : parsed;
  }

  static function stringList(value:Dynamic):Array<String>
  {
    if (value == null || !Std.isOfType(value, Array)) return [];
    final items:Array<Dynamic> = value;
    return [for (item in items) if (item != null) Std.string(item)];
  }
}
