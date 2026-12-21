package funkin.save.profile;

import flixel.util.FlxSave;
import flixel.util.FlxSignal.FlxTypedSignal;
import funkin.save.Save;
import funkin.save.backup.AutoSave;

typedef SaveProfileInfo =
{
  /**
   * The save slot of the profile.
   */
  var slot:Int;

  var name:String;

  /**
   * Whether the slot has save data in it.
   */
  var exists:Bool;

  var current:Bool;

  /**
   * Seconds played on this profile, or 0 when unknown.
   */
  var playTime:Float;

  /**
   * When the profile was last played, as a `Date.getTime()` value, or 0 when unknown.
   */
  var lastPlayed:Float;
}

/**
 * Several save profiles side by side, each in its own save slot, so friends or family can share a
 * device. The game remembers the last profile used and loads it on start.
 */
@:nullSafety
@:access(funkin.save.Save)
class SaveProfiles
{
  /**
   * How many profiles there can be.
   */
  public static inline final MAX_PROFILES:Int = 5;

  /**
   * Called with the new save after `switchTo` loads another profile.
   */
  public static final onSwitched:FlxTypedSignal<Save->Void> = new FlxTypedSignal<Save->Void>();

  static var settings:Null<FlxSave> = null;

  static inline function firstSlot():Int
  {
    return Constants.BASE_SAVE_SLOT;
  }

  /**
   * Slots profiles can use, from the first one.
   */
  public static function slots():Array<Int>
  {
    return [for (i in 0...MAX_PROFILES) firstSlot() + i];
  }

  /**
   * The slot loaded when the game starts: the last profile used, or the first one.
   */
  public static function lastUsedSlot():Int
  {
    final value:Dynamic = Reflect.field(store().data, 'current');
    if (!Std.isOfType(value, Int)) return firstSlot();
    final slot:Int = value;
    return slots().contains(slot) ? slot : firstSlot();
  }

  /**
   * Every profile slot, used or empty.
   */
  public static function list():Array<SaveProfileInfo>
  {
    return [for (slot in slots()) info(slot)];
  }

  /**
   * Profiles that have save data.
   */
  public static function used():Array<SaveProfileInfo>
  {
    return list().filter(profile -> profile.exists);
  }

  public static function info(slot:Int):SaveProfileInfo
  {
    final current:Bool = slot == Save.currentSlot && Save._instance != null;
    if (current)
    {
      final save:Save = Save.instance;
      return {
        slot: slot,
        name: save.profileName,
        exists: true,
        current: true,
        playTime: save.stats.playTime,
        lastPlayed: save.stats.lastPlayed
      };
    }
    final raw:Null<Dynamic> = Save.fetchFromSlotRaw(slot);
    final stats:Null<Dynamic> = raw?.stats;
    final storedName:Null<String> = raw?.profileName;
    return {
      slot: slot,
      name: storedName ?? defaultName(slot),
      exists: raw != null,
      current: false,
      playTime: stats != null && Std.isOfType(stats.playTime, Float) ? stats.playTime : 0,
      lastPlayed: stats != null && Std.isOfType(stats.lastPlayed, Float) ? stats.lastPlayed : 0
    };
  }

  public static function defaultName(slot:Int):String
  {
    return 'Profile ' + (slot - firstSlot() + 1);
  }

  /**
   * Saves the current profile and loads the one in `slot`, creating it when it is empty.
   */
  public static function switchTo(slot:Int):Bool
  {
    if (!slots().contains(slot)) return false;
    if (slot == Save.currentSlot && Save._instance != null) return true;
    AutoSave.saveNow('profile switch', true);
    final save:Save = Save.switchSlot(slot);
    if (save.data.profileName == null)
    {
      save.data.profileName = defaultName(slot);
      Save.system.flush();
    }
    remember(slot);
    AutoSave.resetSignature();
    onSwitched.dispatch(save);
    return true;
  }

  /**
   * Makes a new profile in the first empty slot and returns its slot, or -1 when every slot is used.
   * It does not switch to it.
   */
  public static function create(name:String):Int
  {
    for (slot in slots())
    {
      if (info(slot).exists) continue;
      final fresh:FlxSave = new FlxSave();
      fresh.bind(Constants.SAVE_NAME + slot, Constants.SAVE_PATH);
      final data:Dynamic = Save.getDefaultData();
      data.profileName = cleanName(name, slot);
      fresh.mergeData(data, true);
      fresh.flush();
      return slot;
    }
    return -1;
  }

  public static function rename(slot:Int, name:String):Bool
  {
    if (!slots().contains(slot)) return false;
    if (slot == Save.currentSlot && Save._instance != null)
    {
      Save.instance.profileName = cleanName(name, slot);
      Save.system.flush();
      return true;
    }
    final target:FlxSave = new FlxSave();
    target.bind(Constants.SAVE_NAME + slot, Constants.SAVE_PATH);
    if (target.isEmpty()) return false;
    Reflect.setField(target.data, 'profileName', cleanName(name, slot));
    return target.flush();
  }

  /**
   * Deletes a profile. The data is first copied to a recovery slot, like other removed saves.
   * The current profile cannot be deleted; switch to another one first.
   */
  public static function delete(slot:Int):Bool
  {
    if (!slots().contains(slot) || slot == Save.currentSlot) return false;
    final target:FlxSave = new FlxSave();
    target.bind(Constants.SAVE_NAME + slot, Constants.SAVE_PATH);
    if (target.isEmpty()) return false;
    Save.system.archiveBadSaveData(target.data);
    target.erase();
    return true;
  }

  /**
   * Copies the profile in `from` into the empty slot `to`.
   */
  public static function copy(from:Int, to:Int, ?name:String):Bool
  {
    if (!slots().contains(from) || !slots().contains(to) || from == to) return false;
    if (info(to).exists) return false;
    if (from == Save.currentSlot) Save.system.flush();
    final source:Null<Dynamic> = Save.fetchFromSlotRaw(from);
    if (source == null) return false;
    final data:Dynamic = haxe.Unserializer.run(haxe.Serializer.run(source));
    data.profileName = cleanName(name ?? ((source.profileName ?? defaultName(from)) + ' (copy)'), to);
    final target:FlxSave = new FlxSave();
    target.bind(Constants.SAVE_NAME + to, Constants.SAVE_PATH);
    target.mergeData(data, true);
    return target.flush();
  }

  static function cleanName(name:Null<String>, slot:Int):String
  {
    final trimmed:String = StringTools.trim(name ?? '');
    if (trimmed.length == 0) return defaultName(slot);
    return trimmed.length > 24 ? trimmed.substr(0, 24) : trimmed;
  }

  static function remember(slot:Int):Void
  {
    Reflect.setField(store().data, 'current', slot);
    store().flush();
  }

  static function store():FlxSave
  {
    final existing:Null<FlxSave> = settings;
    if (existing != null) return existing;
    final result:FlxSave = new FlxSave();
    result.bind('profiles', 'MultiSlice');
    settings = result;
    return result;
  }
}
