package funkin.ui.options;

import funkin.ui.menu.Page;
import funkin.ui.menu.Prompt;
import funkin.ui.menu.TextMenuList;
import funkin.save.cloud.DiscordCloudSave;
import funkin.ui.menu.Prompt.ButtonStyle;
import funkin.ui.menu.TextMenuList.TextMenuItem;

class GameplayMenu extends Page<OptionsState.OptionsMenuPageName>
{
  var items:TextMenuList;

  var prompt:Null<Prompt> = null;

  var busy:Bool = false;

  var practiceItem:Null<TextMenuItem> = null;

  var botplayItem:Null<TextMenuItem> = null;

  var discordItem:Null<TextMenuItem> = null;

  var statusText:Null<flixel.text.FlxText> = null;

  public function new()
  {
    super();

    add(items = new TextMenuList());

    practiceItem = createItem(practiceLabel(), togglePracticeMode, true);
    botplayItem = createItem(botplayLabel(), toggleBotplayMode, true);
    discordItem = createItem(discordLabel(), selectDiscord);
    createItem('EXIT', exit);

    statusText = new flixel.text.FlxText(0, FlxG.height - 70, FlxG.width, '', 24);
    statusText.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 24, 0xFFFFFFFF, CENTER, OUTLINE, 0xFF000000);
    statusText.scrollFactor.set(0, 0);
    add(statusText);

    DiscordCloudSave.onStatus.add(onCloudStatus);
    onCloudStatus(DiscordCloudSave.status);
  }

  function discordLabel():String
  {
    if (DiscordCloudSave.loggedIn) return 'LOGOUT OF DISCORD';
    if (DiscordCloudSave.loggingIn) return 'LOGGING IN...';
    return 'LOGIN WITH DISCORD';
  }

  function refreshDiscordItem():Void
  {
    if (discordItem == null) return;
    discordItem.setItem(discordLabel());
    discordItem.screenCenter(X);
  }

  function onCloudStatus(text:String):Void
  {
    if (statusText != null) statusText.text = text;
    refreshDiscordItem();
  }

  function selectDiscord():Void
  {
    if (busy) return;
    if (DiscordCloudSave.loggedIn)
    {
      openConfirmPrompt('Log out of Discord?\nYour progress stays\nsaved in the cloud.', 'Log out', function():Void
      {
        DiscordCloudSave.logout();
        refreshDiscordItem();
      });
      return;
    }
    if (DiscordCloudSave.loggingIn)
    {
      DiscordCloudSave.cancelLogin();
      refreshDiscordItem();
      return;
    }
    DiscordCloudSave.login();
    refreshDiscordItem();
  }

  override function destroy():Void
  {
    DiscordCloudSave.onStatus.remove(onCloudStatus);
    super.destroy();
  }

  function createItem(name:String, callback:Void->Void, fireInstantly:Bool = false):TextMenuItem
  {
    var item:TextMenuItem = items.createItem(0, 100 + items.length * 100, name, BOLD, callback);
    item.fireInstantly = fireInstantly;
    item.screenCenter(X);
    return item;
  }

  function practiceLabel():String
  {
    return 'PRACTICE MODE: ' + (Preferences.practiceMode ? 'ON' : 'OFF');
  }

  function togglePracticeMode():Void
  {
    if (busy) return;
    Preferences.practiceMode = !Preferences.practiceMode;
    if (practiceItem != null)
    {
      practiceItem.setItem(practiceLabel());
      practiceItem.screenCenter(X);
    }
  }

  function botplayLabel():String
  {
    return 'BOTPLAY MODE: ' + (Preferences.botplayMode ? 'ON' : 'OFF');
  }

  function toggleBotplayMode():Void
  {
    if (busy) return;
    Preferences.botplayMode = !Preferences.botplayMode;
    if (botplayItem != null)
    {
      botplayItem.setItem(botplayLabel());
      botplayItem.screenCenter(X);
    }
  }

  override function update(elapsed:Float):Void
  {
    enabled = (prompt == null && !busy);
    super.update(elapsed);
  }

  override function set_enabled(value:Bool):Bool
  {
    items.enabled = value;
    return super.set_enabled(value);
  }

  function openMessagePrompt(text:String):Void
  {
    showPrompt(text, Ok, null);
  }

  function openConfirmPrompt(text:String, yesText:String, onYes:Void->Void):Void
  {
    showPrompt(text, Custom(yesText, 'Cancel'), onYes);
  }

  function showPrompt(text:String, style:ButtonStyle, onYes:Null<Void->Void>):Void
  {
    if (prompt != null) return;

    final newPrompt:Prompt = new Prompt(text, style);
    newPrompt.create();
    newPrompt.createBgFromMargin(100, 0xFFFAFD6D);
    newPrompt.back.scrollFactor.set(0, 0);
    FlxG.state.add(newPrompt);
    prompt = newPrompt;
    codex.currentPage.enabled = false;

    final closePrompt:Void->Void = function():Void
    {
      codex.currentPage.enabled = true;
      newPrompt.close();
      newPrompt.destroy();
      prompt = null;
    };

    newPrompt.onYes = function():Void
    {
      closePrompt();
      if (onYes != null) onYes();
    };

    newPrompt.onNo = closePrompt;
  }
}
