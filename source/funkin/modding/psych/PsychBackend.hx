package funkin.modding.psych;

import flixel.util.FlxSave;

using StringTools;

typedef PsychAchievementData =
{
  var name:String;
  var description:String;
  var ?hidden:Bool;
  var ?maxScore:Float;
  var ?maxDecimals:Int;
  var ?mod:String;
}

class PsychAchievements
{
  static final BUILTIN:Array<Array<Dynamic>> = [
    ['friday_night_play', 'Freaky on a Friday Night', 0], ['week1_nomiss', 'She Calls Me Daddy Too', 0], ['week2_nomiss', 'No More Tricks', 0],
    ['week3_nomiss', 'Call Me The Hitman', 0], ['week4_nomiss', 'Lady Killer', 0], ['week5_nomiss', 'Missless Christmas', 0],
    ['week6_nomiss', 'Highscore!!', 0], ['week7_nomiss', 'God Effing Damn It!', 0], ['ur_bad', 'What a Funkin\' Disaster!', 0],
    ['ur_good', 'Perfectionist', 0], ['roadkill_enthusiast', 'Roadkill Enthusiast', 50], ['oversinging', 'Oversinging Much...?', 0],
    ['hype', 'Hyperactive', 0], ['two_keys', 'Just the Two of Us', 0], ['toastie', 'Toaster Gamer', 0], ['debugger', 'Debugger', 0],
    ['pessy_easter_egg', 'Engine Gal Pal', 0]
  ];

  public static final achievements:Map<String, PsychAchievementData> = [];

  public static var onUnlock:Null<(name:String, data:PsychAchievementData) -> Void> = null;

  static var save:Null<FlxSave> = null;

  static var loadedFor:Null<String> = null;

  static function store():FlxSave
  {
    if (save == null)
    {
      save = new FlxSave();
      save.bind('psych-achievements', 'MultiSlice');
      if (save.data.unlocked == null) save.data.unlocked = [];
      if (save.data.scores == null) save.data.scores = {};
    }
    return save;
  }

  public static function reload():Void
  {
    achievements.clear();
    for (entry in BUILTIN)
      achievements.set(entry[0], {name: entry[1], description: '', maxScore: entry[2], maxDecimals: 0});
    for (path in ['data/achievements.json', 'achievements.json'])
    {
      if (openfl.utils.Assets.exists('assets/$path')) read(openfl.utils.Assets.getText('assets/$path'), 'mod');
      for (mod in funkin.modding.MultiSlice.getEnabledMods()) read(funkin.modding.MultiSlice.readModFile(mod.id, path), mod.id);
    }
    loadedFor = modKey();
  }

  static function read(content:Null<String>, mod:String):Void
  {
    if (content == null) return;
    final list:Dynamic = funkin.util.file.JsonUtil.parseLenient(content);
    if (!Std.isOfType(list, Array)) return;
    for (raw in (list : Array<Dynamic>))
    {
      if (raw == null || raw.save == null) continue;
      final key:String = Std.string(raw.save).trim();
      if (key.length == 0) continue;
      achievements.set(key, {
        name: PsychChartConverter.stringField(raw, 'name', key),
        description: PsychChartConverter.stringField(raw, 'description', ''),
        hidden: raw.hidden == true,
        maxScore: PsychChartConverter.floatField(raw, 'maxScore', 0),
        maxDecimals: Std.int(PsychChartConverter.floatField(raw, 'maxDecimals', 0)),
        mod: mod
      });
    }
  }

  static function modKey():String
  {
    return funkin.modding.PolymodHandler.enabledModIds.join('|');
  }

  static function ensure():Void
  {
    if (loadedFor != modKey()) reload();
  }

  public static function exists(name:String):Bool
  {
    ensure();
    return achievements.exists(name);
  }

  public static function get(name:String):Null<PsychAchievementData>
  {
    ensure();
    return achievements.get(name);
  }

  public static function isUnlocked(name:String):Bool
  {
    final unlocked:Array<String> = store().data.unlocked;
    return unlocked.contains(name);
  }

  public static function unlock(name:String, autoStartPopup:Bool = true):Null<String>
  {
    final data:Null<PsychAchievementData> = get(name);
    if (data == null) return null;
    if (isUnlocked(name)) return name;
    final unlocked:Array<String> = store().data.unlocked;
    unlocked.push(name);
    store().flush();
    if (autoStartPopup)
    {
      funkin.audio.FunkinSound.playOnce(Paths.sound('confirmMenu'), 0.5);
      if (onUnlock != null) onUnlock(name, data);
    }
    return name;
  }

  public static function getScore(name:String):Float
  {
    final value:Dynamic = Reflect.field(store().data.scores, name);
    return value == null ? 0 : value;
  }

  public static function setScore(name:String, value:Float, saveIfNotUnlocked:Bool = true):Float
  {
    final data:Null<PsychAchievementData> = get(name);
    if (data == null) return -1;
    final maxScore:Float = data.maxScore ?? 0;
    if (maxScore < 1) return -1;
    if (isUnlocked(name)) return maxScore;
    var result:Float = value;
    if (result >= maxScore)
    {
      result = maxScore;
      unlock(name);
    }
    Reflect.setField(store().data.scores, name, result);
    if (saveIfNotUnlocked || result >= maxScore) store().flush();
    return result;
  }

  public static function addScore(name:String, value:Float = 1, saveIfNotUnlocked:Bool = true):Float
  {
    return setScore(name, getScore(name) + value, saveIfNotUnlocked);
  }

  public static function reset(name:String):Void
  {
    final unlocked:Array<String> = store().data.unlocked;
    unlocked.remove(name);
    Reflect.deleteField(store().data.scores, name);
    store().flush();
  }
}

class PsychDiscord
{
  public static var clientID:Null<String> = null;

  public static function changePresence(?details:String = 'In the Menus', ?state:String, ?smallImageKey:String, ?hasStartTimestamp:Bool, ?endTimestamp:Float,
      ?largeImageKey:String = 'icon'):Void
  {
    final remaining:Null<Float> = endTimestamp != null && endTimestamp > 0 ? endTimestamp / 1000 : null;
    funkin.api.discord.DiscordClient.DiscordClientSandboxed.setPresence({
      details: details,
      state: state ?? '',
      smallImageKey: smallImageKey,
      largeImageKey: largeImageKey == 'icon' ? null : largeImageKey,
      timeRemaining: remaining,
      showElapsed: hasStartTimestamp == true
    });
  }

  public static function resetClientID():Void
  {
    clientID = null;
  }
}

class PsychLanguage
{
  static final phrases:Map<String, String> = [];

  static var loadedLanguage:Null<String> = null;

  static final HIDDEN:EReg = ~/[~&\\\/;:<>#.,'"%?!]/g;

  public static function current():String
  {
    final locale:String = (extension.language.Language.current : String);
    return locale == null || locale.length == 0 ? 'en-US' : locale.replace('_', '-');
  }

  public static function reload():Void
  {
    loadedLanguage = null;
    phrases.clear();
  }

  static function ensure():Void
  {
    final language:String = current();
    final key:String = language + '|' + funkin.modding.PolymodHandler.enabledModIds.join('|');
    if (loadedLanguage == key) return;
    loadedLanguage = key;
    phrases.clear();
    for (name in fileNames(language))
    {
      final path:String = 'data/$name.lang';
      final seen:Array<String> = [];
      final read = (content:Null<String>) ->
      {
        if (content == null || content.length == 0 || seen.contains(content)) return;
        seen.push(content);
        parse(content);
      };
      if (openfl.utils.Assets.exists('assets/$path')) read(openfl.utils.Assets.getText('assets/$path'));
      for (mod in funkin.modding.MultiSlice.getEnabledMods()) read(funkin.modding.MultiSlice.readModFile(mod.id, path));
    }
  }

  static function fileNames(language:String):Array<String>
  {
    final dash:Int = language.indexOf('-');
    final base:String = (dash > 0 ? language.substr(0, dash) : language).toLowerCase();
    final exact:String = language.toLowerCase();
    final others:Array<String> = [];
    var found:Null<String> = null;
    for (path in openfl.utils.Assets.list())
    {
      if (!path.startsWith('assets/data/') || !path.toLowerCase().endsWith('.lang')) continue;
      final name:String = path.substring('assets/data/'.length, path.length - '.lang'.length);
      if (name.indexOf('/') >= 0) continue;
      final lower:String = name.toLowerCase();
      if (lower == exact) found = name;
      else if (lower == base || lower.startsWith('$base-')) others.push(name);
    }
    others.sort((a, b) -> rank(a) - rank(b));
    final result:Array<String> = found == null ? others.slice(0, 1) : [found];
    if (found != null && others.contains(base)) result.unshift(base);
    return result;
  }

  static final MAIN_REGIONS:Array<String> = ['en-us', 'pt-br', 'es-es', 'es-la', 'es-419', 'fr-fr', 'de-de', 'zh-cn'];

  static function rank(name:String):Int
  {
    final index:Int = MAIN_REGIONS.indexOf(name.toLowerCase());
    return index < 0 ? MAIN_REGIONS.length : index;
  }

  static function parse(content:String):Void
  {
    final lines:Array<String> = content.replace('\r', '').split('\n');
    for (index => raw in lines)
    {
      final line:String = raw.trim();
      if (line.length == 0 || line.startsWith('//')) continue;
      final colon:Int = line.indexOf(':');
      if (index == 0 && colon < 0)
      {
        phrases.set('language_name', line);
        continue;
      }
      if (line.length < 4 || colon < 0) continue;
      final value:String = line.substr(colon);
      final start:Int = value.indexOf('"');
      final end:Int = value.lastIndexOf('"');
      if (start < 0 || end <= start) continue;
      phrases.set(line.substr(0, colon).trim().toLowerCase(), value.substring(start + 1, end).replace('\\n', '\n'));
    }
  }

  public static function languageName():String
  {
    ensure();
    return phrases.get('language_name') ?? 'English (US)';
  }

  public static function getPhrase(key:String, ?defaultPhrase:String, ?values:Array<Dynamic>):String
  {
    ensure();
    final formatted:String = formatKey(key);
    var text:Null<String> = phrases.get(formatted);
    if (text == null && extension.language.Language.has(formatted)) text = extension.language.Language.get(formatted);
    if (text == null && extension.language.Language.has(key)) text = extension.language.Language.get(key);
    if (text == null) text = defaultPhrase ?? key;
    if (values != null)
      for (index => value in values)
        text = text.replace('{${index + 1}}', Std.string(value));
    return text;
  }

  public static function getFileTranslation(key:String):String
  {
    ensure();
    final lookup:String = key.trim().toLowerCase();
    final own:Null<String> = phrases.get(lookup);
    if (own != null) return own;
    return extension.language.Language.has(lookup) ? extension.language.Language.get(lookup) : key;
  }

  public static function formatKey(key:String):String
  {
    return HIDDEN.replace(key.replace(' ', '_'), '').toLowerCase().trim();
  }
}
