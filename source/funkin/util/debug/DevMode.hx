package funkin.util.debug;

import flixel.FlxState;

/**
 * Dev Mode, from Options > Misc. While it is off the editors, the debug menu and the debug panel stay locked,
 * whichever way they are opened (menus, hotkeys, files opened with the game, launch options or mods).
 */
class DevMode
{
  /**
   * The message shown when something tries to open a locked editor.
   */
  public static final LOCKED_MESSAGE:String = 'Turn on Dev Mode in Options > Misc to use the editors';

  public static var enabled(get, set):Bool;

  static var initialized:Bool = false;

  /**
   * Watches state switches so a locked editor never stays open.
   */
  public static function init():Void
  {
    if (initialized) return;
    initialized = true;
    FlxG.signals.preStateCreate.add(function(state:FlxState):Void
    {
      if (enabled || !isEditor(state)) return;
      notifyLocked();
      FlxG.switchState(() -> new funkin.ui.mainmenu.MainMenuState());
    });
  }

  /**
   * Returns true when the editors may be opened, and tells the player why not otherwise.
   */
  public static function check():Bool
  {
    if (enabled) return true;
    notifyLocked();
    return false;
  }

  /**
   * True for the editors and the debug menu. Playing a chart file is not locked.
   */
  public static function isEditor(state:Null<FlxState>):Bool
  {
    if (state == null) return false;
    final name:Null<String> = Type.getClassName(Type.getClass(state));
    return name != null && name.startsWith('funkin.ui.debug.') && !name.startsWith('funkin.ui.debug.playtest.');
  }

  static function notifyLocked():Void
  {
    funkin.util.mobile.DeviceSupport.toast(LOCKED_MESSAGE);
    funkin.util.logging.AntiCrash.notifyLater(LOCKED_MESSAGE);
  }

  static function get_enabled():Bool
  {
    return Preferences.devMode;
  }

  static function set_enabled(value:Bool):Bool
  {
    Preferences.devMode = value;
    return value;
  }
}
