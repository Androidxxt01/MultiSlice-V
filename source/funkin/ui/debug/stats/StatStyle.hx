package funkin.ui.debug.stats;

import openfl.text.TextField;
import openfl.text.TextFormat;

/**
 * Colors, font and text helpers shared by the panels of the debug display.
 */
class StatStyle
{
  public static inline final GOOD:Int = 0x4CC38A;
  public static inline final WARN:Int = 0xF1A10D;
  public static inline final BAD:Int = 0xF2555A;
  public static inline final ACCENT:Int = 0x52A9FF;
  public static inline final TEXT:Int = 0xEDEDEF;
  public static inline final DIM:Int = 0x8F929B;
  public static inline final SURFACE:Int = 0x101216;
  public static inline final LINE:Int = 0x33363D;

  static inline final FONT_PATH:String = 'ui/fonts/Share Tech Mono';

  static var cachedFont:Null<String> = null;

  public static function font():String
  {
    if (cachedFont != null) return cachedFont;
    try
    {
      final path:String = Paths.font(FONT_PATH).toString();
      if (openfl.utils.Assets.exists(path, FONT)) cachedFont = openfl.utils.Assets.getFont(path).fontName;
    }
    catch (_:Dynamic) {}
    return cachedFont ?? '_typewriter';
  }

  public static function field(size:Int, color:Int, width:Float, height:Float, align:openfl.text.TextFormatAlign = LEFT):TextField
  {
    final field:TextField = new TextField();
    field.defaultTextFormat = new TextFormat(font(), size, color, false, false, false, null, null, align);
    field.selectable = false;
    field.mouseEnabled = false;
    field.multiline = true;
    field.wordWrap = false;
    field.width = width;
    field.height = height;
    return field;
  }

  /**
   * Changes the text only when it is different, because each change draws the text again.
   */
  public static inline function setText(field:TextField, text:String):Void
  {
    if (field.text != text) field.text = text;
  }

  public static function setColor(field:TextField, color:Int):Void
  {
    if (field.textColor != color) field.textColor = color;
  }

  /**
   * Green when `value` is within the target, yellow when it is close to it and red when it is far.
   */
  public static function byRatio(ratio:Float, good:Float, warn:Float):Int
  {
    return ratio <= good ? GOOD : (ratio <= warn ? WARN : BAD);
  }

  public static function ms(value:Float):String
  {
    if (value >= 100) return '${Math.round(value)} ms';
    final tenths:Int = Math.round(value * 10);
    return '${Std.int(tenths / 10)}.${tenths % 10} ms';
  }

  public static function bytes(value:Float):String
  {
    final mb:Float = value / 1048576;
    if (mb >= 1024) return '${Math.round(mb / 1024 * 100) / 100} GB';
    return mb >= 100 ? '${Math.round(mb)} MB' : '${Math.round(mb * 10) / 10} MB';
  }
}
