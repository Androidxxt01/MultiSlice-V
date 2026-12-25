package funkin.ui.gamebanana;

#if (FEATURE_ONE_CLICK_INSTALL && sys)
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.group.FlxGroup;
import flixel.input.FlxDragScroll;
import flixel.input.FlxPointers;
import flixel.math.FlxMath;
import flixel.math.FlxRect;
import flixel.text.FlxText;
import flixel.ui.FlxScrollBar;
import flixel.util.FlxColor;
import flixel.util.FlxDirection;
import funkin.ui.gamebanana.GameBananaAPI.GameBananaMod;

class GameBananaGrid extends FlxGroup
{
  static final GAP:Float = 16;

  static final MIN_CARD:Float = 224;

  static final HOLD_TIME:Float = 0.5;

  public final view:FlxRect;

  public final camera2D:FlxCamera;

  public final scroller:FlxDragScroll;

  public var columns(default, null):Int;

  public var mods(default, null):Array<GameBananaMod> = [];

  public var selected(default, null):Int = 0;

  public var focused:Bool = false;

  public var enabled:Bool = true;

  public var loading(default, set):Bool = false;

  public var onOpen:Null<GameBananaMod->Void> = null;

  public var onHold:Null<GameBananaMod->Void> = null;

  public var onNearEnd:Null<Void->Void> = null;

  public var onLeave:Null<FlxDirection->Void> = null;

  public var onTouched:Null<Void->Void> = null;

  final thumbs:GameBananaThumbs;

  final cardWidth:Float;

  final cardHeight:Float;

  final visibleCards:Map<Int, GameBananaCard> = [];

  final spare:Array<GameBananaCard> = [];

  final cardLayer:FlxTypedGroup<GameBananaCard>;

  final bar:FlxScrollBar;

  final notice:FlxText;

  var freshFrom:Int = 0;

  var freshTime:Float = 0;

  var asked:Int = -1;

  var held:Bool = false;

  var hovered:Int = -1;

  public function new(x:Float, y:Float, width:Float, height:Float, thumbs:GameBananaThumbs)
  {
    super();
    this.thumbs = thumbs;
    view = FlxRect.get(x, y, width, height);
    final inner:Float = width - 24;
    columns = Std.int(FlxMath.bound(Math.floor((inner + GAP) / (MIN_CARD + GAP)), 2, 7));
    cardWidth = Math.ffloor((inner - GAP * (columns - 1)) / columns);
    cardHeight = GameBananaCard.heightFor(cardWidth);

    camera2D = new FlxCamera(x - 14, y, Std.int(width + 28), Std.int(height));
    camera2D.bgColor = FlxColor.TRANSPARENT;
    FlxG.cameras.add(camera2D, false);

    scroller = new FlxDragScroll(Y, view, camera2D);
    scroller.wheelStep = cardHeight * 0.6;
    add(scroller);

    cardLayer = new FlxTypedGroup<GameBananaCard>();
    cardLayer.cameras = [camera2D];
    add(cardLayer);

    bar = new FlxScrollBar(x + width - 10, y + 8, height - 16, height, scroller, 6, true, GameBananaTheme.MUTED);
    add(bar);
    scroller.canDrag = state -> state.x < bar.track.x - bar.padding;

    notice = GameBananaTheme.text(x, y + height / 2 - 40, width, 22, GameBananaTheme.MUTED, true, CENTER);
    add(notice);
    resize();
  }

  public function setNotice(text:String):Void
  {
    if (notice.text != text) notice.text = text;
  }

  public function setMods(list:Array<GameBananaMod>, keepPlace:Bool = false):Void
  {
    mods = list.copy();
    release();
    freshFrom = keepPlace ? mods.length : 0;
    freshTime = 0;
    asked = -1;
    if (!keepPlace)
    {
      selected = 0;
      scroller.scrollTo(0, 0, 0);
    }
    selected = Std.int(FlxMath.bound(selected, 0, Math.max(0, mods.length - 1)));
    resize();
  }

  public function append(list:Array<GameBananaMod>):Void
  {
    freshFrom = mods.length;
    freshTime = 0;
    for (mod in list)
      mods.push(mod);
    for (index in [for (index in visibleCards.keys()) index])
      if (index >= freshFrom) putAway(index);
    resize();
  }

  function set_loading(value:Bool):Bool
  {
    if (loading == value) return value;
    loading = value;
    if (!value)
    {
      for (index in [for (index in visibleCards.keys()) index])
        if (index >= mods.length) putAway(index);
    }
    resize();
    return value;
  }

  function placeholders():Int
  {
    if (!loading) return 0;
    if (mods.length == 0) return columns * 4;
    return columns * 2 - mods.length % columns;
  }

  function total():Int
  {
    return mods.length + placeholders();
  }

  function resize():Void
  {
    final rows:Int = Math.ceil(total() / columns);
    scroller.setContentSize(view.width, rows * (cardHeight + GAP) + 16, view.width, view.height);
  }

  function putAway(index:Int):Void
  {
    final card:Null<GameBananaCard> = visibleCards.get(index);
    if (card == null) return;
    visibleCards.remove(index);
    card.kill();
    spare.push(card);
  }

  function release():Void
  {
    for (index in [for (index in visibleCards.keys()) index])
      putAway(index);
  }

  function rowY(row:Int):Float
  {
    return 10 + row * (cardHeight + GAP);
  }

  function layout():Void
  {
    final count:Int = total();
    final step:Float = cardHeight + GAP;
    final first:Int = Std.int(Math.max(0, Math.floor((scroller.scrollY - 30) / step))) * columns;
    final last:Int = Std.int(Math.min(count, (Math.floor((scroller.scrollY + view.height + 30) / step) + 1) * columns));
    for (index in [for (index in visibleCards.keys()) index])
      if (index < first || index >= last) putAway(index);
    for (index in first...last)
    {
      var card:Null<GameBananaCard> = visibleCards.get(index);
      if (card == null)
      {
        card = spare.pop();
        if (card == null)
        {
          card = new GameBananaCard(cardWidth, cardHeight, thumbs);
          cardLayer.add(card);
        }
        card.revive();
        card.alpha = 1;
        card.place(14 + (index % columns) * (cardWidth + GAP), rowY(Std.int(index / columns)));
        card.bind(index < mods.length ? mods[index] : null, index);
        visibleCards.set(index, card);
        if (index >= freshFrom && index < mods.length && freshTime < 0.3) card.enter((index - freshFrom) * 0.025);
      }
      card.chosen = focused && enabled && index == selected && index < mods.length;
    }
  }

  override public function update(elapsed:Float):Void
  {
    scroller.active = enabled;
    super.update(elapsed);
    freshTime += elapsed;
    layout();
    if (!loading && mods.length > 0 && asked != mods.length && scroller.scrollY + view.height > scroller.maxY + view.height - cardHeight * 2.5)
    {
      asked = mods.length;
      if (onNearEnd != null) onNearEnd();
    }
    if (enabled) handlePointer();
  }

  public function askAgain():Void
  {
    asked = -1;
  }

  function indexAt(x:Float, y:Float):Int
  {
    if (!view.containsXY(x, y)) return -1;
    final contentX:Float = x - view.x;
    final contentY:Float = y - view.y + scroller.scrollY - rowY(0);
    if (contentY < 0) return -1;
    final column:Int = Math.floor(contentX / (cardWidth + GAP));
    final row:Int = Math.floor(contentY / (cardHeight + GAP));
    if (column >= columns || contentX - column * (cardWidth + GAP) > cardWidth || contentY - row * (cardHeight + GAP) > cardHeight) return -1;
    final index:Int = row * columns + column;
    return index < mods.length ? index : -1;
  }

  function handlePointer():Void
  {
    for (state in FlxPointers.list)
    {
      if (state.justPressed) held = false;
      if (state.pressed && !held && !state.isMouse && state.holdTime >= HOLD_TIME && state.maxDistance < 14 && !scroller.isMoving)
      {
        final index:Int = indexAt(state.startX, state.startY);
        if (index < 0) continue;
        held = true;
        select(index, false);
        if (onHold != null) onHold(mods[index]);
      }
    }

    #if FLX_MOUSE
    if (FlxG.mouse.justMoved && !scroller.isDragging && FlxG.mouse.released)
    {
      final index:Int = indexAt(FlxG.mouse.viewX, FlxG.mouse.viewY);
      if (index != hovered)
      {
        hovered = index;
        if (index >= 0)
        {
          if (onTouched != null) onTouched();
          if (index != selected)
          {
            selected = index;
            GameBananaTheme.playMove();
          }
        }
      }
    }
    if (FlxG.mouse.justPressedRight)
    {
      final index:Int = indexAt(FlxG.mouse.viewX, FlxG.mouse.viewY);
      if (index >= 0 && onHold != null) onHold(mods[index]);
    }
    #end

    if (!scroller.isTap || held) return;
    for (state in FlxPointers.list)
    {
      if (!state.justReleased) continue;
      final index:Int = indexAt(state.x, state.y);
      if (index < 0) continue;
      if (onTouched != null) onTouched();
      select(index, false);
      openSelected();
      return;
    }
  }

  public function openSelected():Void
  {
    if (selected < mods.length && onOpen != null) onOpen(mods[selected]);
  }

  public function current():Null<GameBananaMod>
  {
    return mods[selected];
  }

  public function select(index:Int, reveal:Bool = true):Void
  {
    if (mods.length == 0) return;
    selected = Std.int(FlxMath.bound(index, 0, mods.length - 1));
    if (!reveal) return;
    final top:Float = rowY(Std.int(selected / columns));
    scroller.reveal(Math.max(0, top - 10), top + cardHeight + 14, view.height);
    if (selected + 1 < mods.length) GameBananaAPI.prefetchDetails(mods[selected].id);
  }

  public function move(direction:FlxDirection):Void
  {
    if (mods.length == 0)
    {
      if (onLeave != null && (direction == LEFT || direction == UP)) onLeave(direction);
      return;
    }
    final column:Int = selected % columns;
    final next:Int = switch (direction)
    {
      case LEFT: column == 0 ? -1 : selected - 1;
      case RIGHT: column == columns - 1 || selected + 1 >= mods.length ? selected : selected + 1;
      case UP: selected - columns;
      case DOWN:
        final below:Int = selected + columns;
        below < mods.length ? below : (Std.int(selected / columns) < Std.int((mods.length - 1) / columns) ? mods.length - 1 : selected);
    };
    if (next < 0)
    {
      if (onLeave != null) onLeave(direction);
      return;
    }
    if (next == selected) return;
    select(next);
    GameBananaTheme.playMove();
  }

  public function page(amount:Int):Void
  {
    if (mods.length == 0) return;
    select(selected + amount * columns * Std.int(Math.max(1, Math.floor(view.height / (cardHeight + GAP)))));
    GameBananaTheme.playMove();
  }

  public function refreshStatus():Void
  {
    for (card in visibleCards)
      card.refreshStatus();
  }

  public function cardFor(modId:Int):Null<GameBananaCard>
  {
    for (card in visibleCards)
      if (card.mod != null && card.mod.id == modId) return card;
    return null;
  }

  public function screenX(card:GameBananaCard):Float
  {
    return camera2D.x + card.x;
  }

  public function screenY(card:GameBananaCard):Float
  {
    return camera2D.y + card.y - scroller.scrollY;
  }

  public function show(value:Bool):Void
  {
    visible = value;
    active = value;
    camera2D.visible = value;
  }

  override public function destroy():Void
  {
    view.put();
    super.destroy();
  }
}
#end
