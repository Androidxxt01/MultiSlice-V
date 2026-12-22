package funkin.graphics.quality;

import funkin.util.macro.ConsoleMacro.ConsoleClass;
#if (lime_opengl || lime_opengles)
import lime.graphics.opengl.GL;
#end

/**
 * What the GPU and its driver can do: names, version, limits, texture formats and extensions,
 * plus a few quick tests that check those features really work.
 *
 * ```haxe
 * trace(GpuInfo.report());
 * trace(GpuInfo.runTests());
 * ```
 */
class GpuInfo implements ConsoleClass
{
  static var collected:Bool = false;

  public static var vendor(default, null):String = '';
  public static var renderer(default, null):String = '';
  public static var version(default, null):String = '';
  public static var shadingLanguage(default, null):String = '';
  public static var extensions(default, null):Array<String> = [];

  /**
   * Whether the driver is OpenGL ES (phones, tablets, web) instead of desktop OpenGL.
   */
  public static var isGLES(default, null):Bool = false;

  /**
   * The major version of OpenGL or OpenGL ES, `0` when unknown.
   */
  public static var majorVersion(default, null):Int = 0;

  public static var maxTextureSize(default, null):Int = 0;
  public static var maxRenderbufferSize(default, null):Int = 0;
  public static var maxTextureUnits(default, null):Int = 0;
  public static var maxSamples(default, null):Int = 0;

  /**
   * Bytes of video memory reported by the driver, `0` when it does not say.
   */
  public static var videoMemory(default, null):Float = 0;

  public static var supportsASTC(default, null):Bool = false;
  public static var supportsETC2(default, null):Bool = false;
  public static var supportsS3TC(default, null):Bool = false;
  public static var supportsBPTC(default, null):Bool = false;
  public static var supportsPVRTC(default, null):Bool = false;
  public static var supportsFloatTextures(default, null):Bool = false;
  public static var supportsHighpFragment(default, null):Bool = false;
  public static var supportsNPOT(default, null):Bool = false;
  public static var supportsInstancing(default, null):Bool = false;

  /**
   * Reads everything from the driver. Needs the window to exist. Safe to call again, it only runs once.
   */
  public static function collect(force:Bool = false):Void
  {
    if (collected && !force) return;
    #if (lime_opengl || lime_opengles)
    if (GL.context == null) return;
    collected = true;
    try
    {
      vendor = text(GL.getString(GL.VENDOR));
      renderer = text(GL.getString(GL.RENDERER));
      version = text(GL.getString(GL.VERSION));
      shadingLanguage = text(GL.getString(GL.SHADING_LANGUAGE_VERSION));
      isGLES = version.indexOf('OpenGL ES') >= 0 || version.indexOf('WebGL') >= 0;
      final versionMatch:EReg = ~/([0-9]+)\.[0-9]+/;
      majorVersion = versionMatch.match(version) ? Std.parseInt(versionMatch.matched(1)) ?? 0 : 0;
      final list:Null<Array<String>> = GL.getSupportedExtensions();
      extensions = list == null ? [] : list.copy();
      extensions.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
      maxTextureSize = integer(GL.MAX_TEXTURE_SIZE);
      maxRenderbufferSize = integer(GL.MAX_RENDERBUFFER_SIZE);
      maxTextureUnits = integer(GL.MAX_TEXTURE_IMAGE_UNITS);
      maxSamples = (isGLES && majorVersion < 3) ? 0 : integer(0x8D57);

      supportsASTC = hasExtension('GL_KHR_texture_compression_astc_ldr') || hasExtension('WEBGL_compressed_texture_astc');
      supportsETC2 = (isGLES && majorVersion >= 3) || hasExtension('GL_ARB_ES3_compatibility') || hasExtension('WEBGL_compressed_texture_etc');
      supportsS3TC = hasExtension('GL_EXT_texture_compression_s3tc') || hasExtension('WEBGL_compressed_texture_s3tc')
        || hasExtension('GL_EXT_texture_compression_dxt1');
      supportsBPTC = hasExtension('GL_ARB_texture_compression_bptc') || hasExtension('GL_EXT_texture_compression_bptc');
      supportsPVRTC = hasExtension('GL_IMG_texture_compression_pvrtc') || hasExtension('WEBGL_compressed_texture_pvrtc');
      supportsFloatTextures = !isGLES || majorVersion >= 3 || hasExtension('GL_OES_texture_float') || hasExtension('OES_texture_float');
      supportsNPOT = !isGLES || majorVersion >= 3 || hasExtension('GL_OES_texture_npot') || hasExtension('GL_ARB_texture_non_power_of_two');
      supportsInstancing = !isGLES || majorVersion >= 3 || hasExtension('GL_ANGLE_instanced_arrays') || hasExtension('ANGLE_instanced_arrays');
      supportsHighpFragment = !isGLES || highpFragment();
      videoMemory = readVideoMemory();
    }
    catch (e:Dynamic)
    {
      trace('GpuInfo: could not read the driver: $e');
    }
    #elseif lime_bgfx
    collected = true;
    renderer = lime.graphics.bgfx.BGFX.getRendererName(lime.graphics.bgfx.BGFX.getRendererType());
    version = 'bgfx';
    #end
  }

  /**
   * Whether the driver lists an extension.
   */
  public static function hasExtension(name:String):Bool
  {
    collect();
    return extensions.indexOf(name) >= 0;
  }

  /**
   * A readable summary.
   */
  public static function report():String
  {
    collect();
    final lines:Array<String> = [];
    lines.push('GPU: ${renderer.length > 0 ? renderer : 'unknown'}${vendor.length > 0 ? ' ($vendor)' : ''}');
    lines.push('API: $version');
    if (shadingLanguage.length > 0) lines.push('Shaders: $shadingLanguage${supportsHighpFragment ? '' : ' (no highp in fragment shaders)'}');
    lines.push('Max texture: $maxTextureSize, texture units: $maxTextureUnits, MSAA: ${maxSamples}x');
    if (videoMemory > 0) lines.push('Video memory: ${Math.round(videoMemory / (1024 * 1024))} MB');
    final formats:Array<String> = [];
    if (supportsASTC) formats.push('ASTC');
    if (supportsETC2) formats.push('ETC2');
    if (supportsS3TC) formats.push('S3TC/DXT');
    if (supportsBPTC) formats.push('BPTC');
    if (supportsPVRTC) formats.push('PVRTC');
    lines.push('Compressed textures on the GPU: ${formats.length > 0 ? formats.join(', ') : 'none'} (DDS, KTX and KTX2 are decoded on the CPU when needed)');
    final features:Array<String> = [];
    if (supportsFloatTextures) features.push('float textures');
    if (supportsNPOT) features.push('NPOT');
    if (supportsInstancing) features.push('instancing');
    lines.push('Features: ${features.join(', ')}');
    lines.push('Extensions: ${extensions.length}');
    return lines.join('\n');
  }

  /**
   * Runs quick checks: shader compile, render to texture, a big texture and the precision of fragment shaders.
   * Must run on the main thread with the window open.
   * @return One line per test with `OK` or `FAIL`.
   */
  public static function runTests():String
  {
    collect();
    final results:Array<GpuTestResult> = tests();
    return [for (r in results) '${r.passed ? 'OK  ' : 'FAIL'} ${r.name}${r.detail.length > 0 ? ': ${r.detail}' : ''}'].join('\n');
  }

  /**
   * The test results as data.
   */
  public static function tests():Array<GpuTestResult>
  {
    collect();
    final results:Array<GpuTestResult> = [];
    #if (lime_opengl || lime_opengles)
    if (GL.context == null) return [{name: 'OpenGL context', passed: false, detail: 'no context yet'}];
    results.push(run('Shader compile', testShader));
    results.push(run('Render to texture', testFramebuffer));
    results.push(run('Large texture (${Std.int(Math.min(4096, maxTextureSize))}px)', testLargeTexture));
    results.push({name: 'High precision in fragment shaders', passed: supportsHighpFragment, detail: ''});
    #else
    results.push({name: 'Tests', passed: true, detail: 'only available on OpenGL'});
    #end
    return results;
  }

  static function run(name:String, test:Void->String):GpuTestResult
  {
    try
    {
      final problem:String = test();
      return {name: name, passed: problem.length == 0, detail: problem};
    }
    catch (e:Dynamic)
    {
      return {name: name, passed: false, detail: Std.string(e)};
    }
  }

  #if (lime_opengl || lime_opengles)
  static function testShader():String
  {
    final source:String = (isGLES ? 'precision mediump float;\n' : '') + 'varying vec2 uv;\nuniform sampler2D tex;\nvoid main() { gl_FragColor = texture2D(tex, uv) * vec4(0.5); }';
    final shader = GL.createShader(GL.FRAGMENT_SHADER);
    GL.shaderSource(shader, source);
    GL.compileShader(shader);
    final ok:Bool = GL.getShaderParameter(shader, GL.COMPILE_STATUS) != 0;
    final log:String = ok ? '' : text(GL.getShaderInfoLog(shader));
    GL.deleteShader(shader);
    return ok ? '' : (log.length > 0 ? log : 'compile failed');
  }

  static function testFramebuffer():String
  {
    final previous = GL.getParameter(GL.FRAMEBUFFER_BINDING);
    final previousTexture = GL.getParameter(GL.TEXTURE_BINDING_2D);
    final texture = GL.createTexture();
    GL.bindTexture(GL.TEXTURE_2D, texture);
    GL.texImage2D(GL.TEXTURE_2D, 0, GL.RGBA, 256, 256, 0, GL.RGBA, GL.UNSIGNED_BYTE, #if (js && html5) null #else 0 #end);
    final framebuffer = GL.createFramebuffer();
    GL.bindFramebuffer(GL.FRAMEBUFFER, framebuffer);
    GL.framebufferTexture2D(GL.FRAMEBUFFER, GL.COLOR_ATTACHMENT0, GL.TEXTURE_2D, texture, 0);
    final status:Int = GL.checkFramebufferStatus(GL.FRAMEBUFFER);
    GL.bindFramebuffer(GL.FRAMEBUFFER, previous);
    GL.bindTexture(GL.TEXTURE_2D, previousTexture);
    GL.deleteFramebuffer(framebuffer);
    GL.deleteTexture(texture);
    return status == GL.FRAMEBUFFER_COMPLETE ? '' : 'framebuffer status 0x${StringTools.hex(status)}';
  }

  static function testLargeTexture():String
  {
    final size:Int = Std.int(Math.min(4096, maxTextureSize));
    if (size <= 0) return 'unknown max texture size';
    final previousTexture = GL.getParameter(GL.TEXTURE_BINDING_2D);
    while (GL.getError() != GL.NO_ERROR) {}
    final texture = GL.createTexture();
    GL.bindTexture(GL.TEXTURE_2D, texture);
    GL.texImage2D(GL.TEXTURE_2D, 0, GL.RGBA, size, size, 0, GL.RGBA, GL.UNSIGNED_BYTE, #if (js && html5) null #else 0 #end);
    final error:Int = GL.getError();
    GL.bindTexture(GL.TEXTURE_2D, previousTexture);
    GL.deleteTexture(texture);
    return error == GL.NO_ERROR ? '' : 'GL error 0x${StringTools.hex(error)}';
  }

  static function highpFragment():Bool
  {
    try
    {
      final format = GL.getShaderPrecisionFormat(GL.FRAGMENT_SHADER, GL.HIGH_FLOAT);
      return format != null && format.precision > 0;
    }
    catch (_)
    {
      return false;
    }
  }

  static function readVideoMemory():Float
  {
    if (hasExtensionRaw('GL_NVX_gpu_memory_info')) return integer(0x9048) * 1024.0;
    if (hasExtensionRaw('GL_ATI_meminfo'))
    {
      final values:Dynamic = GL.getParameter(0x87FC);
      if (values != null && Std.isOfType(values, Array)) return (values : Array<Int>)[0] * 1024.0;
    }
    return 0;
  }

  static function hasExtensionRaw(name:String):Bool
  {
    return extensions.indexOf(name) >= 0;
  }

  static function integer(name:Int):Int
  {
    try
    {
      final value:Dynamic = GL.getParameter(name);
      while (GL.getError() != GL.NO_ERROR) {}
      if (value == null) return 0;
      if (Std.isOfType(value, Int)) return value;
      if (Std.isOfType(value, Float)) return Std.int(value);
      if (Std.isOfType(value, Array)) return Std.int((value : Array<Dynamic>)[0]);
      return 0;
    }
    catch (_)
    {
      return 0;
    }
  }
  #end

  static function text(value:Null<String>):String
  {
    return value == null ? '' : StringTools.trim(value);
  }
}

typedef GpuTestResult =
{
  var name:String;
  var passed:Bool;
  var detail:String;
}
