package funkin.modding.core;

import polymod.Polymod;
import polymod.mods.ModConditions;
import polymod.mods.ModSettings;

class GameConditions
{
  static var changed:Bool = false;

  public static function register():Void
  {
    ModConditions.register('game', (_, op, value, _) -> ModConditions.compareVersions(Constants.ENGINE_VERSION, op, value));
    ModConditions.register('funkin', (_, op, value, _) -> ModConditions.compareVersions(Constants.FUNKIN_VERSION, op, value));
    ModConditions.register('setting', checkSetting);
  }

  static function checkSetting(target:String, op:String, value:String, modId:Null<String>):Bool
  {
    final slash:Int = target.indexOf('/');
    final owner:Null<String> = slash > 0 ? target.substr(0, slash) : modId;
    if (owner == null || !Polymod.isModLoaded(owner)) return false;
    return ModConditions.compare(ModOptions.get(owner, target.substr(slash + 1)), op, value);
  }

  public static function onSettingChanged(modId:String, id:String, value:Dynamic):Void
  {
    changed = true;
    if (ModSettings.definition(modId, id) != null) ModSettings.set(modId, id, value);
  }

  public static function syncSettings():Void
  {
    changed = false;
    for (definition in ModOptions.listDefinitions())
    {
      if (ModSettings.definition(definition.modId, definition.id) == null) continue;
      final value:Dynamic = ModOptions.getCurrent(definition);
      if (Std.string(ModSettings.get(definition.modId, definition.id)) != Std.string(value)) ModSettings.set(definition.modId, definition.id, value);
    }
  }

  public static function refresh():Bool
  {
    if (!changed) return false;
    changed = false;
    return Polymod.refreshConditions();
  }
}
