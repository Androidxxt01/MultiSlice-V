package funkin.ui.gamebanana;

#if (FEATURE_ONE_CLICK_INSTALL && sys)
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.group.FlxGroup;
import flixel.group.FlxSpriteGroup;
import flixel.input.FlxDragScroll;
import flixel.input.FlxPointers;
import flixel.math.FlxMath;
import flixel.math.FlxRect;
import flixel.text.FlxText;
import flixel.ui.FlxPanel;
import flixel.ui.FlxScrollBar;
import flixel.util.FlxColor;
import flixel.util.FlxDirection;
import funkin.modding.install.ModInstallQueue;

class GameBananaDownloadRow extends FlxSpriteGroup
{
  public static final HEIGHT:Float = 74;

  public final task:ModInstallTask;

  public final action:GameBananaButton;

  public final discard:GameBananaButton;

  final panel:FlxPanel;

  final side:FlxPanel;

  final title:FlxText;

  final message:FlxText;

  final numbers:FlxText;

  final barBack:FlxPanel;

  final bar:FlxPanel;

  final rowWidth:Float;

  var shown:Float;

  public function new(task:ModInstallTask, width:Float)
  {
    super();
    this.task = task;
    rowWidth = width;
    shown = task.progress;
    panel = new FlxPanel(0, 0, width, HEIGHT, 12, GameBananaTheme.PANEL);
    panel.setBorder(2, FlxColor.TRANSPARENT);
    add(panel);
    side = new FlxPanel(10, 16, 6, HEIGHT - 32, 3, GameBananaTheme.BLUE);
    add(side);
    title = GameBananaTheme.text(28, 11, width * 0.5, 17, GameBananaTheme.TEXT, true);
    title.wordWrap = false;
    add(title);
    message = GameBananaTheme.text(28, 37, width * 0.5, 13, GameBananaTheme.MUTED);
    add(message);
    final buttonsWidth:Float = 188;
    numbers = GameBananaTheme.text(width * 0.5 + 30, 15, width * 0.5 - buttonsWidth - 46, 13, GameBananaTheme.MUTED, false, RIGHT);
    add(numbers);
    barBack = new FlxPanel(width * 0.5 + 30, 46, width * 0.5 - buttonsWidth - 46, 10, 5, 0xFF0A0D14);
    add(barBack);
    bar = new FlxPanel(barBack.x, barBack.y, barBack.width, 10, 5, GameBananaTheme.BLUE);
    add(bar);
    action = new GameBananaButton('action', width - buttonsWidth, 14, 122, 46, 'Cancel', 'close', true, 14);
    add(action);
    discard = new GameBananaButton('discard', width - 58, 14, 46, 46, '', 'trash');
    add(discard);
    sync();
  }

  public static function stageColor(stage:ModInstallStage):FlxColor
  {
    return switch (stage)
    {
      case Done: GameBananaTheme.GREEN;
      case Failed: GameBananaTheme.RED;
      case Cancelled: 0xFF8A93A8;
      case Waiting: GameBananaTheme.YELLOW;
      default: GameBananaTheme.BLUE;
    }
  }

  public function sync():Void
  {
    final name:String = '${task.requirement ? 'Needed: ' : ''}${task.name}';
    if (title.text != name)
    {
      title.text = name;
      title.ellipsis(rowWidth * 0.5 - 10);
    }
    if (message.text != task.message) message.text = task.message;
    final parts:Array<String> = [];
    if (task.total > 0 && task.running) parts.push('${GameBananaAPI.formatSize(task.loaded)} / ${GameBananaAPI.formatSize(task.total)}');
    else if (task.total > 0) parts.push(GameBananaAPI.formatSize(task.total));
    if (task.stage == Downloading && task.speed > 0) parts.push('${GameBananaAPI.formatSize(task.speed)}/s');
    final left:String = task.estimate();
    if (left.length > 0) parts.push(left);
    final text:String = parts.join('   ');
    if (numbers.text != text) numbers.text = text;
    final color:FlxColor = stageColor(task.stage);
    side.paint(color);
    bar.paint(color);
    message.color = task.stage == Failed ? GameBananaTheme.RED : GameBananaTheme.MUTED;
    barBack.visible = bar.visible = task.running || task.stage == Done;
    final again:Bool = task.stage == Failed || task.stage == Cancelled;
    action.visible = task.stage != Done;
    action.setIcon(again ? 'update' : 'close');
    action.setText(again ? 'Retry' : 'Cancel');
    discard.enabled = task.finished;
  }

  public function mark(chosen:Bool, onDiscard:Bool):Void
  {
    panel.borderColor = chosen ? GameBananaTheme.YELLOW : FlxColor.TRANSPARENT;
    action.focused = chosen && !onDiscard;
    discard.focused = chosen && onDiscard;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    final target:Float = task.stage == Done ? 1 : task.progress;
    shown = target < shown ? target : shown + (target - shown) * (1 - Math.exp(-8 * elapsed));
    bar.fillAmount = shown;
  }

  override function get_height():Float
  {
    return HEIGHT;
  }

  override function get_width():Float
  {
    return rowWidth;
  }
}

class GameBananaDownloads extends FlxGroup
{
  static final GAP:Float = 10;

  public var selected(default, null):Int = 0;

  public var focused:Bool = false;

  public var enabled:Bool = true;

  public var onLeave:Null<FlxDirection->Void> = null;

  public var onTouched:Null<Void->Void> = null;

  final view:FlxRect;

  final camera2D:FlxCamera;

  final scroller:FlxDragScroll;

  final bar:FlxScrollBar;

  final layer:FlxTypedGroup<GameBananaDownloadRow>;

  final notice:FlxText;

  var rows:Array<GameBananaDownloadRow> = [];

  var onDiscard:Bool = false;

  public function new(x:Float, y:Float, width:Float, height:Float)
  {
    super();
    view = FlxRect.get(x, y, width, height);
    camera2D = new FlxCamera(x, y, Std.int(width), Std.int(height));
    camera2D.bgColor = FlxColor.TRANSPARENT;
    FlxG.cameras.add(camera2D, false);
    scroller = new FlxDragScroll(Y, view, camera2D);
    add(scroller);
    layer = new FlxTypedGroup<GameBananaDownloadRow>();
    layer.cameras = [camera2D];
    add(layer);
    bar = new FlxScrollBar(x + width - 10, y + 8, height - 16, height, scroller, 6, true, GameBananaTheme.MUTED);
    scroller.canDrag = state -> state.x < bar.track.x - bar.padding;
    add(bar);
    notice = GameBananaTheme.text(x, y + height / 2 - 40, width, 22, GameBananaTheme.MUTED, true, CENTER);
    notice.text = 'Mods you download show up here.';
    add(notice);
    show(false);
  }

  public function sync():Void
  {
    final tasks:Array<ModInstallTask> = ModInstallQueue.tasks;
    var same:Bool = tasks.length == rows.length;
    if (same)
    {
      for (index in 0...tasks.length)
        if (rows[index].task != tasks[index]) same = false;
    }
    if (!same)
    {
      final old:Array<GameBananaDownloadRow> = rows;
      rows = [];
      for (task in tasks)
      {
        var row:Null<GameBananaDownloadRow> = null;
        for (candidate in old)
          if (candidate.task == task) row = candidate;
        if (row != null) old.remove(row);
        else
        {
          row = new GameBananaDownloadRow(task, view.width - 24);
          row.scrollFactor.set(1, 1);
          layer.add(row);
        }
        rows.push(row);
      }
      for (row in old)
      {
        layer.remove(row, true);
        row.destroy();
      }
      for (index in 0...rows.length)
        rows[index].setPosition(4, 8 + index * (GameBananaDownloadRow.HEIGHT + GAP));
      scroller.setContentSize(view.width, rows.length * (GameBananaDownloadRow.HEIGHT + GAP) + 12, view.width, view.height);
      selected = Std.int(FlxMath.bound(selected, 0, Math.max(0, rows.length - 1)));
    }
    notice.visible = rows.length == 0;
    for (row in rows)
      row.sync();
  }

  public function act(remove:Bool):Void
  {
    final row:Null<GameBananaDownloadRow> = rows[selected];
    if (row == null) return;
    final task:ModInstallTask = row.task;
    if (remove || task.stage == Done)
    {
      if (!task.finished) return;
      ModInstallQueue.remove(task);
      GameBananaTheme.playCancel();
    }
    else if (task.finished)
    {
      ModInstallQueue.retry(task);
      GameBananaTheme.playConfirm();
    }
    else
    {
      ModInstallQueue.cancel(task);
      GameBananaTheme.playCancel();
    }
    sync();
  }

  public function accept():Void
  {
    act(onDiscard);
  }

  public function move(direction:FlxDirection):Void
  {
    if (rows.length == 0 && (direction == UP || direction == LEFT) || direction == UP && selected == 0 || direction == LEFT && !onDiscard)
    {
      if (onLeave != null) onLeave(direction);
      return;
    }
    switch (direction)
    {
      case LEFT: onDiscard = false;
      case RIGHT: onDiscard = true;
      case UP: select(selected - 1);
      case DOWN: select(selected + 1);
    }
    GameBananaTheme.playMove();
  }

  function select(index:Int):Void
  {
    if (rows.length == 0) return;
    selected = Std.int(FlxMath.bound(index, 0, rows.length - 1));
    final top:Float = selected * (GameBananaDownloadRow.HEIGHT + GAP);
    scroller.reveal(top, top + GameBananaDownloadRow.HEIGHT + 18, view.height);
  }

  override public function update(elapsed:Float):Void
  {
    scroller.active = enabled;
    super.update(elapsed);
    for (index in 0...rows.length)
      rows[index].mark(focused && index == selected, onDiscard);
    if (enabled) handlePointer();
  }

  function handlePointer():Void
  {
    #if FLX_MOUSE
    if (FlxG.mouse.justMoved && FlxG.mouse.released) point(FlxG.mouse.viewX, FlxG.mouse.viewY);
    #end
    if (!scroller.isTap) return;
    for (state in FlxPointers.list)
    {
      if (!state.justReleased) continue;
      final button:Null<GameBananaButton> = point(state.x, state.y);
      if (button != null) act(button.id == 'discard');
      return;
    }
  }

  function point(x:Float, y:Float):Null<GameBananaButton>
  {
    if (!view.containsXY(x, y)) return null;
    final localX:Float = x - view.x;
    final localY:Float = y - view.y + scroller.scrollY;
    for (index in 0...rows.length)
    {
      final row:GameBananaDownloadRow = rows[index];
      if (localY < row.y || localY > row.y + GameBananaDownloadRow.HEIGHT) continue;
      if (onTouched != null) onTouched();
      selected = index;
      onDiscard = row.discard.contains(localX, localY);
      return onDiscard ? row.discard : (row.action.contains(localX, localY) ? row.action : null);
    }
    return null;
  }

  public function show(value:Bool):Void
  {
    visible = value;
    active = value;
    camera2D.visible = value;
    if (value) sync();
  }

  override public function destroy():Void
  {
    view.put();
    super.destroy();
  }
}
#end
