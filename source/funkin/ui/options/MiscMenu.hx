package funkin.ui.options;

import funkin.ui.menu.Page;
import funkin.ui.menu.TextMenuList;
import funkin.ui.menu.TextMenuList.TextMenuItem;
import funkin.save.Save;
import funkin.save.profile.SaveProfiles;
import funkin.save.stats.SaveStats;
import funkin.util.debug.DevMode;

/**
 * Options > Misc. Holds Dev Mode, which unlocks the editors, and the save profiles.
 */
class MiscMenu extends Page<OptionsState.OptionsMenuPageName>
{
  var items:TextMenuList;

  var devModeItem:Null<TextMenuItem> = null;

  var hint:Null<flixel.text.FlxText> = null;

  var profileItem:Null<TextMenuItem> = null;

  var switchItem:Null<TextMenuItem> = null;

  var targetSlot:Int = Save.currentSlot;

  var menuCamera:flixel.FlxCamera;

  public function new()
  {
    super();

    menuCamera = new funkin.graphics.FunkinCamera('miscMenu');
    FlxG.cameras.add(menuCamera, false);
    menuCamera.bgColor = 0x0;
    camera = menuCamera;

    add(items = new TextMenuList());

    devModeItem = createItem(devModeLabel(), toggleDevMode, true);
    profileItem = createItem(profileLabel(), nextProfile, true);
    switchItem = createItem(switchLabel(), switchProfile);
    createItem('EXIT', exit);

    hint = new flixel.text.FlxText(0, FlxG.height - 100, FlxG.width, '', 24);
    hint.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 24, 0xFFFFFFFF, CENTER, OUTLINE, 0xFF000000);
    hint.scrollFactor.set(0, 0);
    add(hint);

    items.onChange.add(_ -> refreshHint());
    refreshHint();
  }

  function refreshHint():Void
  {
    final text:Null<flixel.text.FlxText> = hint;
    if (text == null) return;
    final selected:Null<TextMenuItem> = items.selectedItem;
    if (selected != null && (selected == profileItem || selected == switchItem))
    {
      text.text = profileSummary(targetSlot);
      return;
    }
    text.text = 'Dev Mode unlocks the editors and the debug panel.';
  }

  function profileSummary(slot:Int):String
  {
    final info = SaveProfiles.info(slot);
    if (!info.exists) return 'Empty slot. Switching to it starts a new save.';
    if (!info.current) return '${info.name}: played ${SaveStats.formatTime(info.playTime)}.';
    final stats = Save.instance.stats;
    final accuracy:Int = Math.round(SaveStats.accuracy() * 100);
    return 'Played ${SaveStats.formatTime(stats.playTime)}, ${stats.songsCleared} of ${stats.songsPlayed} songs cleared\n'
      + '${accuracy}% notes hit, best combo ${stats.bestCombo}, ${stats.gameOvers} game overs';
  }

  function profileLabel():String
  {
    final info = SaveProfiles.info(targetSlot);
    final name:String = info.exists ? info.name.toUpperCase() : 'NEW PROFILE';
    return 'PROFILE: ' + name + (info.current ? ' *' : '');
  }

  function switchLabel():String
  {
    if (targetSlot == Save.currentSlot) return 'IN USE';
    return SaveProfiles.info(targetSlot).exists ? 'SWITCH PROFILE' : 'CREATE PROFILE';
  }

  function nextProfile():Void
  {
    final candidates:Array<Int> = [];
    var emptyAdded:Bool = false;
    for (slot in SaveProfiles.slots())
    {
      if (SaveProfiles.info(slot).exists) candidates.push(slot);
      else if (!emptyAdded)
      {
        emptyAdded = true;
        candidates.push(slot);
      }
    }
    if (candidates.length == 0) return;
    final index:Int = candidates.indexOf(targetSlot);
    targetSlot = candidates[(index + 1) % candidates.length];
    refreshProfileItems();
  }

  function refreshProfileItems():Void
  {
    if (profileItem != null)
    {
      profileItem.setItem(profileLabel());
      centerItem(profileItem);
    }
    if (switchItem != null)
    {
      switchItem.setItem(switchLabel());
      centerItem(switchItem);
    }
    refreshHint();
  }

  function switchProfile():Void
  {
    if (targetSlot == Save.currentSlot) return;
    if (!SaveProfiles.info(targetSlot).exists && SaveProfiles.create(SaveProfiles.defaultName(targetSlot)) < 0) return;
    if (!SaveProfiles.switchTo(targetSlot)) return;
    funkin.ui.transition.Transition.switchState(() -> new funkin.InitState(), {
      assetQuery: funkin.ui.transition.Transition.NO_ASSETS,
      transition: None
    });
  }

  function createItem(name:String, callback:Void->Void, fireInstantly:Bool = false):TextMenuItem
  {
    var item:TextMenuItem = items.createItem(0, 120 + items.length * 110, name, BOLD, callback);
    item.fireInstantly = fireInstantly;
    centerItem(item);
    return item;
  }

  function centerItem(item:TextMenuItem):Void
  {
    if (item.label != null)
    {
      item.width = item.label.width;
      item.height = item.label.height;
    }
    item.screenCenter(X);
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
    centerItem(devModeItem);
  }

  override function set_enabled(value:Bool):Bool
  {
    items.enabled = value;
    return super.set_enabled(value);
  }
}
