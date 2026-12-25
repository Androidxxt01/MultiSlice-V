package funkin.ui.chess;

import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;
import funkin.assets.Paths;

class ChessStyle
{
  public static final FONT:String = 'ui/fonts/VCR OSD Mono';

  public static final TEAL:FlxColor = 0xFF88CBDC;

  public static final DEEP:FlxColor = 0xFF238199;

  public static final CARD:FlxColor = 0xFF33343D;

  public static final STONE:FlxColor = 0xFF4A4C57;

  public static final PALE:FlxColor = 0xFFD3D6E6;

  public static final DIM:FlxColor = 0xFF9FA3B9;

  public static final DANGER:FlxColor = 0xFFE0455F;

  public static function text(x:Float, y:Float, width:Float, size:Int, align:FlxTextAlign = LEFT, color:FlxColor = FlxColor.WHITE, border:Float = 2):FlxText
  {
    final result:FlxText = new FlxText(x, y, width, '', size);
    result.setFormat(Paths.font(FONT), size, color, align, border > 0 ? OUTLINE : NONE, FlxColor.BLACK);
    if (border > 0) result.borderSize = border;
    result.scrollFactor.set();
    return result;
  }

  public static function box(width:Float, height:Float, color:FlxColor, radius:Float = 14, border:Float = 5, line:FlxColor = FlxColor.BLACK):FlxSprite
  {
    final w:Int = Std.int(Math.max(4, width));
    final h:Int = Std.int(Math.max(4, height));
    final key:String = 'chess-box-$w-$h-${color.toHexString()}-$radius-$border-${line.toHexString()}';
    final sprite:FlxSprite = new FlxSprite();
    sprite.antialiasing = true;
    sprite.scrollFactor.set();
    final cached:Null<FlxGraphic> = FlxG.bitmap.get(key);
    if (cached != null)
    {
      sprite.loadGraphic(cached);
      return sprite;
    }
    sprite.makeGraphic(w, h, FlxColor.TRANSPARENT, false, key);
    FlxSpriteUtil.drawRoundRect(sprite, 0, 0, w, h, radius * 2, radius * 2, line);
    final inner:Float = Math.max(2, radius - border * 0.6);
    FlxSpriteUtil.drawRoundRect(sprite, border, border, w - border * 2, h - border * 2, inner * 2, inner * 2, color);
    return sprite;
  }

  public static function icon(piece:Int, size:Int, thickness:Float = 3):FlxSprite
  {
    final key:String = 'chess-icon-$piece-$size-$thickness';
    var graphic:Null<FlxGraphic> = FlxG.bitmap.get(key);
    if (graphic == null)
    {
      final color:FlxColor = piece & 8 == 0 ? 0xFFE6E8F4 : 0xFF6E7082;
      graphic = FlxG.bitmap.add(ChessPieces.drawIcon(piece & 7, size, color, FlxColor.BLACK, thickness), false, key);
    }
    final sprite:FlxSprite = new FlxSprite().loadGraphic(graphic);
    sprite.antialiasing = true;
    sprite.scrollFactor.set();
    return sprite;
  }

  public static function clock(seconds:Float):String
  {
    if (seconds < 10) return '0:0${Math.floor(seconds)}.${Math.floor(seconds * 10) % 10}';
    final whole:Int = Math.ceil(seconds);
    return '${Std.int(whole / 60)}:${StringTools.lpad(Std.string(whole % 60), '0', 2)}';
  }
}

class ChessButton extends FlxSpriteGroup
{
  public var enabled(default, set):Bool = true;

  public var focused(default, set):Bool = false;

  public var value(default, set):String = '';

  public var label(default, set):String = '';

  public final hitWidth:Float;

  public final hitHeight:Float;

  final idle:FlxSprite;

  final lit:FlxSprite;

  final labelText:FlxText;

  final valueText:FlxText;

  final changeable:Bool;

  final baseSize:Int;

  public function new(x:Float, y:Float, width:Float, height:Float, label:String, changeable:Bool = false, size:Int = 26)
  {
    super(x, y);
    scrollFactor.set();
    hitWidth = width;
    hitHeight = height;
    this.changeable = changeable;
    baseSize = size;
    idle = ChessStyle.box(width, height, ChessStyle.STONE);
    lit = ChessStyle.box(width, height, ChessStyle.DEEP);
    lit.visible = false;
    labelText = ChessStyle.text(16, 0, width - 32, size, changeable ? LEFT : CENTER);
    valueText = ChessStyle.text(16, 0, width - 32, size, RIGHT, ChessStyle.TEAL);
    labelText.wordWrap = false;
    valueText.wordWrap = false;
    add(idle);
    add(lit);
    add(labelText);
    add(valueText);
    valueText.visible = changeable;
    this.label = label;
  }

  function fit(text:FlxText, room:Float):Void
  {
    text.size = baseSize;
    while (text.size > 12 && text.textField.textWidth > room) text.size -= 1;
    text.y = y + (hitHeight - text.height) / 2;
  }

  function set_label(next:String):String
  {
    if (next == label) return next;
    label = next;
    labelText.text = next.toUpperCase();
    fit(labelText, hitWidth - 36);
    return next;
  }

  function set_value(next:String):String
  {
    if (next == value) return next;
    value = next;
    valueText.text = changeable ? '< ${next.toUpperCase()} >' : next.toUpperCase();
    fit(valueText, hitWidth * 0.62);
    return next;
  }

  function set_enabled(next:Bool):Bool
  {
    if (next == enabled) return next;
    enabled = next;
    alpha = next ? 1 : 0.45;
    return next;
  }

  function set_focused(next:Bool):Bool
  {
    if (next == focused) return next;
    focused = next;
    lit.visible = next;
    idle.visible = !next;
    return next;
  }

  public function contains(px:Float, py:Float):Bool
  {
    return visible && px >= x && py >= y && px < x + hitWidth && py < y + hitHeight;
  }
}

class ChessCard extends FlxSpriteGroup
{
  public static final HEIGHT:Float = 88;

  final back:FlxSprite;

  final turnBack:FlxSprite;

  final nameText:FlxText;

  final clockText:FlxText;

  final leadText:FlxText;

  final icons:FlxSpriteGroup;

  final cardWidth:Float;

  var signature:String = '';

  public function new(x:Float, y:Float, width:Float)
  {
    super(x, y);
    scrollFactor.set();
    cardWidth = width;
    back = ChessStyle.box(width, HEIGHT, ChessStyle.CARD);
    turnBack = ChessStyle.box(width, HEIGHT, ChessStyle.CARD, 14, 5, ChessStyle.TEAL);
    turnBack.visible = false;
    nameText = ChessStyle.text(16, 12, width - 130, 24);
    nameText.wordWrap = false;
    clockText = ChessStyle.text(width - 136, 10, 120, 28, RIGHT);
    leadText = ChessStyle.text(0, 56, 70, 20, LEFT, ChessStyle.PALE);
    icons = new FlxSpriteGroup();
    add(back);
    add(turnBack);
    add(nameText);
    add(clockText);
    add(leadText);
    add(icons);
  }

  public function show(name:String, clock:String, low:Bool, turn:Bool, taken:Array<Int>, takenColor:Int, lead:Int):Void
  {
    if (nameText.text != name)
    {
      nameText.text = name;
      nameText.size = 24;
      while (nameText.size > 12 && nameText.textField.textWidth > cardWidth - (clock.length > 0 ? 140 : 36)) nameText.size -= 1;
    }
    if (clockText.text != clock) clockText.text = clock;
    clockText.color = low ? ChessStyle.DANGER : (turn ? FlxColor.WHITE : ChessStyle.DIM);
    turnBack.visible = turn;
    back.visible = !turn;
    final next:String = '${taken.join(',')}|$takenColor|$lead';
    if (next == signature) return;
    signature = next;
    icons.clear();
    final size:Int = 46;
    var offset:Float = 8;
    var last:Int = -1;
    for (piece in taken)
    {
      offset += last < 0 ? 0 : (last == piece ? 15 : 27);
      last = piece;
      final icon:FlxSprite = ChessStyle.icon(piece | takenColor, size, 2.5);
      icon.setPosition(offset, 36);
      icons.add(icon);
    }
    leadText.text = lead > 0 ? '+$lead' : '';
    leadText.x = x + (last < 0 ? 16 : offset + size);
  }
}
