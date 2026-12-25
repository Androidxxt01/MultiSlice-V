package funkin.ui.gamebanana;

#if (FEATURE_ONE_CLICK_INSTALL && sys)
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.ui.FlxPanel;
import flixel.util.FlxColor;

class GameBananaButton extends FlxSpriteGroup
{
  public final id:String;

  public final panel:FlxPanel;

  public final label:FlxText;

  public final icon:Null<FlxSprite>;

  public final counter:Null<FlxText>;

  public var onPress:Null<Void->Void> = null;

  public var enabled(default, set):Bool = true;

  public var focused(default, set):Bool = false;

  public var chosen(default, set):Bool = false;

  public var accent:FlxColor;

  public var strong(default, set):Bool = false;

  var iconName:String;

  final iconSize:Int;

  final centered:Bool;

  var buttonWidth:Float;

  var buttonHeight:Float;

  public function new(id:String, x:Float, y:Float, width:Float, height:Float, text:String, ?iconName:String, centered:Bool = true, fontSize:Int = 16,
    ?accent:FlxColor, hasCounter:Bool = false)
  {
    super(x, y);
    this.id = id;
    this.centered = centered;
    this.accent = accent ?? GameBananaTheme.YELLOW;
    this.iconName = iconName ?? '';
    buttonWidth = width;
    buttonHeight = height;
    iconSize = Std.int(Math.min(24, height * 0.5));

    panel = new FlxPanel(0, 0, width, height, Math.min(12, height / 2), GameBananaTheme.RAISED);
    panel.setBorder(2, FlxColor.TRANSPARENT);
    add(panel);
    icon = iconName == null ? null : GameBananaTheme.icon(iconName, 0, 0, iconSize);
    if (icon != null) add(icon);
    label = GameBananaTheme.text(0, 0, 0, fontSize, GameBananaTheme.TEXT, true);
    label.wordWrap = false;
    label.autoSize = true;
    add(label);
    counter = hasCounter ? GameBananaTheme.text(0, 0, 0, fontSize - 2, GameBananaTheme.MUTED) : null;
    if (counter != null) add(counter);
    setText(text);
    paint();
  }

  public function setText(text:String):GameBananaButton
  {
    if (label.text != text || label.text.length == 0) label.text = text;
    layout();
    return this;
  }

  public function setCounter(text:String):Void
  {
    if (counter == null || counter.text == text) return;
    counter.text = text;
    layout();
  }

  public function setIcon(name:String):Void
  {
    if (icon == null || iconName == name) return;
    iconName = name;
    GameBananaTheme.setIcon(icon, name, iconSize);
    layout();
  }

  public function resize(width:Float, height:Float):Void
  {
    buttonWidth = width;
    buttonHeight = height;
    panel.resize(width, height);
    layout();
  }

  function layout():Void
  {
    final hasText:Bool = label.text.length > 0;
    final iconSpace:Float = icon == null ? 0 : iconSize + (hasText ? 10 : 0);
    final counterSpace:Float = counter == null ? 0 : counter.width + 14;
    label.scale.x = 1;
    label.updateHitbox();
    final room:Float = buttonWidth - 20 - iconSpace - counterSpace;
    if (hasText && label.width > room)
    {
      label.scale.x = Math.max(0.5, room / label.width);
      label.updateHitbox();
    }
    final contentWidth:Float = iconSpace + (hasText ? label.width : 0);
    final start:Float = x + (centered ? (buttonWidth - contentWidth) / 2 : 14);
    if (icon != null) icon.setPosition(start, y + (buttonHeight - iconSize) / 2);
    label.setPosition(start + iconSpace, y + (buttonHeight - label.height) / 2);
    if (counter != null) counter.setPosition(x + buttonWidth - counter.width - 14, y + (buttonHeight - counter.height) / 2);
  }

  public function contains(pointX:Float, pointY:Float):Bool
  {
    return visible && pointX >= x && pointY >= y && pointX < x + buttonWidth && pointY < y + buttonHeight;
  }

  public function press():Bool
  {
    if (!enabled || onPress == null) return false;
    onPress();
    return true;
  }

  function paint():Void
  {
    final lit:Bool = focused && enabled;
    if (strong && enabled)
    {
      panel.paint(lit ? FlxColor.interpolate(accent, FlxColor.WHITE, 0.25) : accent);
      panel.borderColor = lit ? FlxColor.WHITE : FlxColor.TRANSPARENT;
      label.color = 0xFF10131C;
      if (icon != null) icon.color = 0xFF10131C;
      return;
    }
    panel.paint(chosen ? FlxColor.interpolate(GameBananaTheme.RAISED, accent, 0.28) : (lit ? GameBananaTheme.HOVER : GameBananaTheme.RAISED));
    panel.borderColor = lit ? accent : FlxColor.TRANSPARENT;
    final front:FlxColor = !enabled ? 0xFF6B748A : (chosen || lit ? FlxColor.WHITE : GameBananaTheme.TEXT);
    label.color = front;
    if (icon != null) icon.color = enabled && chosen ? accent : front;
  }

  public function repaint():Void
  {
    paint();
  }

  function set_enabled(value:Bool):Bool
  {
    if (enabled == value) return value;
    enabled = value;
    paint();
    return value;
  }

  function set_focused(value:Bool):Bool
  {
    if (focused == value) return value;
    focused = value;
    paint();
    return value;
  }

  function set_chosen(value:Bool):Bool
  {
    if (chosen == value) return value;
    chosen = value;
    paint();
    return value;
  }

  function set_strong(value:Bool):Bool
  {
    if (strong == value) return value;
    strong = value;
    paint();
    return value;
  }

  override function get_width():Float
  {
    return buttonWidth;
  }

  override function get_height():Float
  {
    return buttonHeight;
  }
}
#end
