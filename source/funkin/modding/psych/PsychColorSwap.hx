package funkin.modding.psych;

import flixel.addons.display.FlxRuntimeShader;

/**
 * The `ColorSwap` class of Psych Engine: shifts the hue, the saturation and the brightness of a sprite.
 */
@:keep
class PsychColorSwap
{
  static final FRAGMENT:String = '
    #pragma header

    uniform vec3 uShift;

    vec3 toHsv(vec3 color)
    {
      vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
      vec4 p = mix(vec4(color.bg, k.wz), vec4(color.gb, k.xy), step(color.b, color.g));
      vec4 q = mix(vec4(p.xyw, color.r), vec4(color.r, p.yzx), step(p.x, color.r));
      float d = q.x - min(q.w, q.y);
      return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1.0e-10)), d / (q.x + 1.0e-10), q.x);
    }

    vec3 toRgb(vec3 color)
    {
      vec3 p = abs(fract(color.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
      return color.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), color.y);
    }

    void main()
    {
      vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
      if (color.a > 0.0)
      {
        vec3 hsv = toHsv(color.rgb / color.a);
        hsv.x = fract(hsv.x + uShift.x);
        hsv.y = clamp(hsv.y + uShift.y, 0.0, 1.0);
        hsv.z = clamp(hsv.z * (1.0 + uShift.z), 0.0, 1.0);
        color.rgb = toRgb(hsv) * color.a;
      }
      gl_FragColor = color;
    }
  ';

  public final shader:FlxRuntimeShader = new FlxRuntimeShader(FRAGMENT);

  public var hue(default, set):Float = 0;

  public var saturation(default, set):Float = 0;

  public var brightness(default, set):Float = 0;

  public function new()
  {
    refresh();
  }

  function refresh():Void
  {
    shader.setFloatArray('uShift', [hue, saturation, brightness]);
  }

  function set_hue(value:Float):Float
  {
    hue = value;
    refresh();
    return value;
  }

  function set_saturation(value:Float):Float
  {
    saturation = value;
    refresh();
    return value;
  }

  function set_brightness(value:Float):Float
  {
    brightness = value;
    refresh();
    return value;
  }
}
