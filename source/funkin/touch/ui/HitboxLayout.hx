package funkin.touch.ui;

import funkin.touch.ui.FunkinHitbox.FunkinHitboxControlSchemes;

typedef HitboxHintLayout =
{
  var x:Float;
  var y:Float;
  var scale:Float;
}

class HitboxLayout
{
  public static inline final MIN_SCALE:Float = 0.5;

  public static inline final MAX_SCALE:Float = 2.0;

  public static final EDITABLE:Array<String> = [FunkinHitboxControlSchemes.DoubleThumbDPad, FunkinHitboxControlSchemes.Arrows];

  static var cache:Null<Dynamic> = null;

  public static var preview:Null<Array<HitboxHintLayout>> = null;

  public static var previewScheme:Null<String> = null;

  public static function isEditable(scheme:String):Bool
  {
    return EDITABLE.contains(scheme);
  }

  static function load():Dynamic
  {
    if (cache != null) return cache;
    cache = {};
    final raw:Null<String> = Preferences.hitboxLayout;
    if (raw != null && raw.length > 0)
    {
      try
      {
        final parsed:Dynamic = haxe.Json.parse(raw);
        if (parsed != null) cache = parsed;
      }
      catch (e:Dynamic) {}
    }
    return cache;
  }

  public static function get(scheme:String):Null<Array<HitboxHintLayout>>
  {
    if (!isEditable(scheme)) return null;
    if (previewScheme == scheme) return preview;
    final value:Dynamic = Reflect.field(load(), scheme);
    if (value == null || !Std.isOfType(value, Array)) return null;
    final list:Array<HitboxHintLayout> = [];
    for (item in (value : Array<Dynamic>))
    {
      if (item == null) return null;
      final x:Null<Float> = item.x;
      final y:Null<Float> = item.y;
      final scale:Null<Float> = item.scale;
      if (x == null || y == null || scale == null || Math.isNaN(x) || Math.isNaN(y) || Math.isNaN(scale)) return null;
      list.push({x: x, y: y, scale: Math.max(MIN_SCALE, Math.min(MAX_SCALE, scale))});
    }
    return list.length > 0 ? list : null;
  }

  public static function hintAt(scheme:String, index:Int):Null<HitboxHintLayout>
  {
    final list:Null<Array<HitboxHintLayout>> = get(scheme);
    return list != null && index >= 0 && index < list.length ? list[index] : null;
  }

  public static function set(scheme:String, layout:Array<HitboxHintLayout>):Void
  {
    if (!isEditable(scheme)) return;
    Reflect.setField(load(), scheme, layout);
    save();
  }

  public static function clear(scheme:String):Void
  {
    Reflect.deleteField(load(), scheme);
    save();
  }

  static function save():Void
  {
    Preferences.hitboxLayout = haxe.Json.stringify(load());
  }
}
