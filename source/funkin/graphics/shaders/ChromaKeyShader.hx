package funkin.graphics.shaders;

import flixel.system.FlxAssets.FlxShader;
import flixel.util.FlxColor;

/**
 * Removes a background color, like the green of a green screen video.
 *
 * ```haxe
 * videoSprite.shader = new ChromaKeyShader(0xFF00FF00);
 * ```
 */
class ChromaKeyShader extends FlxShader
{
  /**
   * The color that becomes transparent.
   */
  public var keyColor(default, set):FlxColor;

  /**
   * How close a color has to be to the key to vanish, from `0` to `1`.
   */
  public var similarity(default, set):Float;

  /**
   * How wide the soft edge around the key is, from `0` to `1`.
   */
  public var smoothness(default, set):Float;

  /**
   * How much of the key color is taken out of the edges that stay, from `0` to `1`.
   */
  public var spill(default, set):Float;

  @:glFragmentSource('
    #pragma header

    uniform vec3 uKeyColor;
    uniform float uSimilarity;
    uniform float uSmoothness;
    uniform float uSpill;

    vec2 toCbCr(vec3 rgb) {
      return vec2(
        -0.168736 * rgb.r - 0.331264 * rgb.g + 0.5 * rgb.b,
        0.5 * rgb.r - 0.418688 * rgb.g - 0.081312 * rgb.b
      );
    }

    void main() {
      vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
      if (color.a <= 0.0) {
        gl_FragColor = color;
        return;
      }

      vec3 rgb = color.rgb / color.a;
      float dist = length(toCbCr(rgb) - toCbCr(uKeyColor));
      float keep = smoothstep(uSimilarity, uSimilarity + uSmoothness + 0.0001, dist);

      float spillAmount = pow(clamp(dist / (uSimilarity + uSmoothness + 0.0001), 0.0, 1.0), 1.5);
      float gray = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
      rgb = mix(mix(vec3(gray), rgb, spillAmount), rgb, 1.0 - uSpill);

      float alpha = color.a * keep;
      gl_FragColor = vec4(rgb * alpha, alpha);
    }
  ')
  public function new(keyColor:FlxColor = 0xFF00FF00, similarity:Float = 0.1, smoothness:Float = 0.08, spill:Float = 0.5)
  {
    super();

    this.keyColor = keyColor;
    this.similarity = similarity;
    this.smoothness = smoothness;
    this.spill = spill;
  }

  function set_keyColor(value:FlxColor):FlxColor
  {
    uKeyColor.value = [value.redFloat, value.greenFloat, value.blueFloat];
    return keyColor = value;
  }

  function set_similarity(value:Float):Float
  {
    uSimilarity.value = [value];
    return similarity = value;
  }

  function set_smoothness(value:Float):Float
  {
    uSmoothness.value = [value];
    return smoothness = value;
  }

  function set_spill(value:Float):Float
  {
    uSpill.value = [value];
    return spill = value;
  }
}
