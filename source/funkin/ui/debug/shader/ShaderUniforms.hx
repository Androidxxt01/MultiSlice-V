package funkin.ui.debug.shader;

typedef ShaderUniform =
{
  var name:String;
  var type:String;
  var size:Int;
  var min:Float;
  var max:Float;
  var step:Float;
  var color:Bool;
  var defaults:Array<Float>;
}

class ShaderUniforms
{
  public static final TIME_NAMES:Array<String> = ['iTime', 'uTime', 'time', 'iGlobalTime'];

  public static final AUTO_NAMES:Array<String> = [
    'iTime', 'uTime', 'time', 'iGlobalTime', 'iTimeDelta', 'iFrame', 'iResolution', 'iMouse', 'uScreenResolution', 'uCameraBounds', 'uFrameBounds'
  ];

  static final DECLARATION:EReg = ~/\buniform\s+(?:(?:lowp|mediump|highp)\s+)?(\w+)\s+([^;{}]+);[ \t]*(?:\/\/([^\n]*))?/g;

  static final RANGE:EReg = ~/(-?\d+(?:\.\d+)?)\s*(?:\.\.|to)\s*(-?\d+(?:\.\d+)?)/;

  static final DEFAULT:EReg = ~/(?:default|=)\s*[=:]?\s*(-?\d+(?:\.\d+)?)/;

  static final COLOR_HINT:EReg = ~/\bcolou?r\b/i;

  static final COLOR_NAME:EReg = ~/(colou?r|tint|rgb)/i;

  public static function stripComments(source:String):String
  {
    return ~/\/\*[\s\S]*?\*\/|\/\/[^\n]*/g.replace(source, ' ');
  }

  static function hideDisabled(source:String):String
  {
    final blocks:String = ~/\/\*[\s\S]*?\*\//g.replace(source, ' ');
    return ~/^[ \t]*\/\/[^\n]*$/gm.replace(blocks, '');
  }

  public static function componentCount(type:String):Int
  {
    return switch (type)
    {
      case 'vec2' | 'ivec2' | 'bvec2': 2;
      case 'vec3' | 'ivec3' | 'bvec3': 3;
      case 'vec4' | 'ivec4' | 'bvec4': 4;
      case 'float' | 'int' | 'bool' | 'sampler2D': 1;
      default: 0;
    }
  }

  public static function isWhole(type:String):Bool
  {
    return type == 'int' || type.startsWith('ivec');
  }

  public static function isSwitch(type:String):Bool
  {
    return type == 'bool' || type.startsWith('bvec');
  }

  public static function parse(source:String):Array<ShaderUniform>
  {
    final found:Array<ShaderUniform> = [];
    final names:Map<String, Bool> = [];
    final text:String = hideDisabled(source);
    var position:Int = 0;
    while (DECLARATION.matchSub(text, position))
    {
      final matched = DECLARATION.matchedPos();
      position = matched.pos + matched.len;
      final type:String = DECLARATION.matched(1);
      final hint:String = DECLARATION.matched(3) ?? '';
      final size:Int = componentCount(type);
      if (size == 0) continue;
      final list:String = DECLARATION.matched(2);
      for (entry in (list.contains('(') ? [list] : list.split(',')))
      {
        if (entry.contains('[')) continue;
        final parts:Array<String> = entry.split('=');
        final name:String = parts[0].trim();
        if (name.length == 0 || names.exists(name)) continue;
        names.set(name, true);
        final uniform:ShaderUniform = describe(name, type, size, hint, parts.length > 1 ? Std.parseFloat(parts[1].trim()) : Math.NaN);
        if (parts.length > 1 && size > 1) writeDefaults(uniform, parts[1]);
        found.push(uniform);
      }
    }
    return found;
  }

  static function writeDefaults(uniform:ShaderUniform, text:String):Void
  {
    final numbers:Array<Float> = [];
    final open:Int = text.indexOf('(');
    for (part in text.substr(open + 1).split(','))
    {
      final value:Float = Std.parseFloat(part.trim());
      if (!Math.isNaN(value)) numbers.push(value);
    }
    if (numbers.length == 0) return;
    for (i in 0...uniform.size) uniform.defaults[i] = numbers[Std.int(Math.min(i, numbers.length - 1))];
  }

  static function describe(name:String, type:String, size:Int, hint:String, written:Float):ShaderUniform
  {
    final whole:Bool = isWhole(type);
    var fallback:Float = written;
    if (Math.isNaN(fallback) && DEFAULT.match(hint)) fallback = Std.parseFloat(DEFAULT.matched(1));
    final defaults:Array<Float> = if (!Math.isNaN(fallback)) [for (_ in 0...size) fallback]; else if (size == 1) [ShaderTemplates.getDefaultUniform(name)]; else
      ShaderTemplates.getDefaultVector(name, size);

    var min:Float = Math.min(0, defaults[0] * 2);
    var max:Float = niceMax(Math.abs(defaults[0]) * 2, whole);
    if (RANGE.match(hint))
    {
      final a:Float = Std.parseFloat(RANGE.matched(1));
      final b:Float = Std.parseFloat(RANGE.matched(2));
      if (a != b)
      {
        min = Math.min(a, b);
        max = Math.max(a, b);
        for (i in 0...defaults.length) defaults[i] = Math.max(min, Math.min(max, defaults[i]));
      }
    }
    final color:Bool = (type == 'vec3' || type == 'vec4') && (COLOR_HINT.match(hint) || COLOR_NAME.match(name));
    if (color && Math.isNaN(fallback)) for (i in 0...defaults.length) defaults[i] = 1;
    return {
      name: name,
      type: type,
      size: size,
      min: min,
      max: max,
      step: whole ? 1 : stepFor(max - min),
      color: color,
      defaults: defaults
    };
  }

  static function niceMax(value:Float, whole:Bool):Float
  {
    for (candidate in [1.0, 2, 5, 10, 20, 50, 100, 200, 500, 1000])
      if (value <= candidate && (!whole || candidate >= 10)) return candidate;
    return value;
  }

  public static function stepFor(range:Float):Float
  {
    if (range <= 2) return 0.01;
    if (range <= 20) return 0.05;
    if (range <= 200) return 0.5;
    return 1;
  }

  public static function toColor(values:Array<Float>):Int
  {
    var color:Int = 0;
    for (i in 0...3) color = (color << 8) | Std.int(Math.max(0, Math.min(255, Math.round(values[i] * 255))));
    return color;
  }

  public static function fromColor(color:Int, values:Array<Float>):Void
  {
    values[0] = ((color >> 16) & 0xFF) / 255;
    values[1] = ((color >> 8) & 0xFF) / 255;
    values[2] = (color & 0xFF) / 255;
  }
}
