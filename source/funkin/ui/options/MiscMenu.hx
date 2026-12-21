package funkin.ui.options;

import funkin.ui.TextMenuList.TextMenuItem;
import funkin.util.DevMode;

/**
 * Options > Misc. Holds Dev Mode, which unlocks the editors.
 */
class MiscMenu extends Page<OptionsState.OptionsMenuPageName>
{
  var items:TextMenuList;

  var devModeItem:Null<TextMenuItem> = null;

  var hint:Null<flixel.text.FlxText> = null;

  public function new()
  {
    super();

    add(items = new TextMenuList());

    devModeItem = createItem(devModeLabel(), toggleDevMode, true);
    createItem('EXIT', exit);

    hint = new flixel.text.FlxText(0, FlxG.height - 70, FlxG.width, 'Dev Mode unlocks the editors and the debug panel.', 24);
    hint.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 24, 0xFFFFFFFF, CENTER, OUTLINE, 0xFF000000);
    hint.scrollFactor.set(0, 0);
    add(hint);
  }

  function createItem(name:String, callback:Void->Void, fireInstantly:Bool = false):TextMenuItem
  {
    var item:TextMenuItem = items.createItem(0, 100 + items.length * 100, name, BOLD, callback);
    item.fireInstantly = fireInstantly;
    item.screenCenter(X);
    return item;
  }

  function devModeLabel():String
  {
    return 'DEV MODE: ' + (DevMode.enabled ? 'ON' : 'OFF');
  }

  function toggleDevMode():Void
  {
    DevMode.enabled = !DevMode.enabled;
    if (devModeItem == null) return;
    devModeItem.setItem(devModeLabel());
    devModeItem.screenCenter(X);
  }

  override function set_enabled(value:Bool):Bool
  {
    items.enabled = value;
    return super.set_enabled(value);
  }
}
