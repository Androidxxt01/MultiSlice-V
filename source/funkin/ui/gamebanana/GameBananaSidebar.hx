package funkin.ui.gamebanana;

#if (FEATURE_ONE_CLICK_INSTALL && sys)
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.ui.FlxPanel;
import flixel.util.FlxColor;
import funkin.modding.install.ModInstallQueue;

class GameBananaSidebar extends FlxSpriteGroup
{
  public final tabs:Array<GameBananaButton> = [];

  public final backButton:GameBananaButton;

  public final sideWidth:Float;

  final taskPanel:FlxPanel;

  final taskName:FlxText;

  final taskInfo:FlxText;

  final taskBarBack:FlxPanel;

  final taskBar:FlxPanel;

  final left:Float;

  var shown:Float = 0;

  var time:Float = 0;

  public function new(left:Float, width:Float, entries:Array<{id:String, name:String, icon:String, color:FlxColor}>, onTab:Int->Void, onBack:Void->Void)
  {
    super();
    this.left = left;
    sideWidth = left + width;
    final inner:Float = width - 28;
    final x:Float = left + 14;

    final back:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
    back.color = 0xFF0E111A;
    back.alpha = 0.88;
    back.setGraphicSize(Std.int(sideWidth), FlxG.height);
    back.updateHitbox();
    add(back);
    final edge:FlxSprite = new FlxSprite(sideWidth - 2, 0).makeGraphic(1, 1, FlxColor.WHITE);
    edge.color = GameBananaTheme.LINE;
    edge.setGraphicSize(2, FlxG.height);
    edge.updateHitbox();
    add(edge);

    final logo:FlxSprite = new FlxSprite(x, 0).loadGraphic(GameBananaTheme.image('button'));
    logo.setGraphicSize(Std.int(inner));
    logo.updateHitbox();
    final room:Float = FlxG.height - 84 - logo.height - 18 - entries.length * 58;
    logo.y = Math.max(24, Math.min(room, (Main.debugDisplayBottom(true) ?? 0) + 14));
    logo.antialiasing = true;
    add(logo);

    var y:Float = logo.y + logo.height + 18;
    for (index in 0...entries.length)
    {
      final entry = entries[index];
      final tab:GameBananaButton = new GameBananaButton(entry.id, x, y, inner, 50, entry.name, entry.icon, false, 16, entry.color, true);
      tab.onPress = () -> onTab(index);
      tabs.push(tab);
      add(tab);
      y += 58;
    }

    backButton = new GameBananaButton('back', x, FlxG.height - 66, inner, 48, 'Back', 'back', false, 16);
    backButton.onPress = onBack;
    add(backButton);

    final taskY:Float = backButton.y - 96;
    taskPanel = new FlxPanel(x, taskY, inner, 82, 10, GameBananaTheme.PANEL);
    taskPanel.setBorder(1, GameBananaTheme.LINE);
    add(taskPanel);
    taskName = GameBananaTheme.text(x + 12, taskY + 8, inner - 24, 13, GameBananaTheme.TEXT, true);
    taskName.wordWrap = false;
    add(taskName);
    taskInfo = GameBananaTheme.text(x + 12, taskY + 28, inner - 24, 11, GameBananaTheme.MUTED);
    add(taskInfo);
    taskBarBack = new FlxPanel(x + 12, taskY + 62, inner - 24, 8, 4, 0xFF0A0D14);
    add(taskBarBack);
    taskBar = new FlxPanel(x + 12, taskY + 62, inner - 24, 8, 4, GameBananaTheme.BLUE);
    add(taskBar);
    scrollFactor.set();
    refreshTask();
  }

  public function choose(index:Int):Void
  {
    for (i in 0...tabs.length)
      tabs[i].chosen = i == index;
  }

  function running():Null<ModInstallTask>
  {
    for (task in ModInstallQueue.tasks)
      if (task.running) return task;
    return null;
  }

  public function refreshTask():Void
  {
    final task:Null<ModInstallTask> = running();
    final pending:Int = ModInstallQueue.pending();
    for (part in ([taskPanel, taskName, taskInfo, taskBarBack, taskBar] : Array<FlxSprite>))
      part.visible = task != null;
    if (task == null) return;
    if (taskName.text != task.name) taskName.text = task.name;
    taskName.ellipsis(taskBarBack.width);
    final lines:Array<String> = [task.message];
    if (pending > 1) lines.push('+${pending - 1} waiting');
    else if (task.estimate().length > 0) lines.push(task.estimate());
    final text:String = lines.join('\n');
    if (taskInfo.text != text) taskInfo.text = text;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    time += elapsed;
    final task:Null<ModInstallTask> = running();
    if (task == null)
    {
      shown = 0;
      return;
    }
    shown = task.progress < shown ? task.progress : shown + (task.progress - shown) * (1 - Math.exp(-8 * elapsed));
    taskBar.fillAmount = shown;
    taskBar.alpha = 0.8 + Math.sin(time * 6) * 0.2;
  }

  public function downloadsX():Float
  {
    return tabs[tabs.length - 1].x + 26;
  }

  public function downloadsY():Float
  {
    return tabs[tabs.length - 1].y + 25;
  }

  public function bump():Void
  {
    final icon:Null<FlxSprite> = tabs[tabs.length - 1].icon;
    if (icon != null) FlxTween.punch(icon, 0.45, 0.4);
  }
}
#end
