package funkin.ui.debug.stats;

import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.text.TextField;

/**
 * A titled list of names and values, with an optional bar under each one.
 */
class StatRows extends Sprite
{
  public static inline final ROW:Int = 15;
  public static inline final TITLE:Int = 17;

  static inline final SIZE:Int = 12;
  static inline final CHARACTER:Float = SIZE * 0.54;

  public final rowsWidth:Int;

  final names:Array<TextField> = [];
  final values:Array<TextField> = [];
  final bars:Null<Shape>;
  final top:Int;
  final levels:Array<Float> = [];
  final colors:Array<Int> = [];
  final nameWidth:Int;

  public function new(title:Null<String>, width:Int, count:Int, nameWidth:Int, withBars:Bool)
  {
    super();
    rowsWidth = width;
    this.nameWidth = nameWidth;
    top = title == null ? 0 : TITLE;
    if (title != null)
    {
      final heading:TextField = StatStyle.field(10, StatStyle.ACCENT, width, TITLE);
      heading.text = title.toUpperCase();
      heading.x = -2;
      addChild(heading);
      graphics.beginFill(StatStyle.LINE);
      final start:Float = title.length * 10 * 0.54 + 8;
      graphics.drawRect(start, 8, width - start, 1);
      graphics.endFill();
    }
    bars = withBars ? new Shape() : null;
    if (bars != null) addChild(bars);
    for (index in 0...count)
    {
      final name:TextField = StatStyle.field(SIZE, StatStyle.DIM, nameWidth, ROW + 4);
      name.x = -2;
      name.y = top + index * ROW - 2;
      final value:TextField = StatStyle.field(SIZE, StatStyle.TEXT, width - nameWidth + 2, ROW + 4, withBars ? RIGHT : LEFT);
      value.x = nameWidth;
      value.y = name.y;
      addChild(name);
      addChild(value);
      names.push(name);
      values.push(value);
      levels.push(-1);
      colors.push(0);
    }
  }

  public var rowsHeight(get, never):Int;

  function get_rowsHeight():Int return top + names.length * ROW;

  public function set(index:Int, name:String, value:String, color:Int = StatStyle.TEXT):Void
  {
    if (index < 0 || index >= names.length) return;
    StatStyle.setText(names[index], fit(name, nameWidth));
    StatStyle.setText(values[index], fit(value, rowsWidth - nameWidth));
    StatStyle.setColor(values[index], color);
  }

  /**
   * A line that uses the whole width, without a value.
   */
  public function setLine(index:Int, text:String):Void
  {
    if (index < 0 || index >= names.length) return;
    names[index].width = rowsWidth;
    StatStyle.setText(names[index], fit(text, rowsWidth));
    StatStyle.setText(values[index], '');
  }

  public function clearFrom(index:Int):Void
  {
    for (i in index...names.length)
    {
      StatStyle.setText(names[i], '');
      StatStyle.setText(values[i], '');
    }
  }

  /**
   * Draws the bar of a row, from `0` to `1`.
   */
  public function level(index:Int, value:Float, color:Int):Void
  {
    if (index < 0 || index >= levels.length) return;
    levels[index] = Math.isNaN(value) ? 0 : Math.max(0, Math.min(1, value));
    colors[index] = color;
  }

  public function drawLevels():Void
  {
    if (bars == null) return;
    final graphics = bars.graphics;
    graphics.clear();
    for (index in 0...levels.length)
    {
      if (levels[index] < 0) continue;
      final y:Float = top + index * ROW + ROW - 2;
      graphics.beginFill(StatStyle.LINE);
      graphics.drawRect(0, y, rowsWidth, 1);
      graphics.endFill();
      graphics.beginFill(colors[index]);
      graphics.drawRect(0, y, Math.max(1, rowsWidth * levels[index]), 1);
      graphics.endFill();
    }
  }

  static function fit(text:String, width:Float):String
  {
    final limit:Int = Std.int(width / CHARACTER);
    return text.length > limit && limit > 1 ? text.substr(0, limit - 1) + '…' : text;
  }
}
