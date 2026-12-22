package funkin.ui.debug.shader;

import funkin.ui.debug.shader.ShaderUniforms.ShaderUniform;

typedef ShaderTarget =
{
  var lua:String;
  var hx:String;
  var camera:Bool;
}

class ShaderExport
{
  public static function lua(name:String, targets:Array<ShaderTarget>, uniforms:Array<ShaderUniform>, values:Map<String, Array<Float>>):String
  {
    final lines:Array<String> = ['function onCreatePost()', '  initLuaShader(\'$name\')'];
    for (target in targets)
    {
      lines.push(target.camera ? '  setCameraShader(\'${target.lua}\', \'$name\')' : '  setSpriteShader(\'${target.lua}\', \'$name\')');
      for (entry in uniforms)
      {
        final line:Null<String> = luaLine(target.lua, entry, values.get(entry.name));
        if (line != null) lines.push('  $line');
      }
    }
    lines.push('end');
    final time:Null<String> = timeName(uniforms);
    if (time != null)
    {
      lines.push('');
      lines.push('function onUpdate(elapsed)');
      for (target in targets) lines.push('  setShaderFloat(\'${target.lua}\', \'$time\', getSongPosition() / 1000)');
      lines.push('end');
    }
    return lines.join('\n');
  }

  public static function hscript(name:String, targets:Array<ShaderTarget>, uniforms:Array<ShaderUniform>, values:Map<String, Array<Float>>,
      postEffect:Bool):String
  {
    final type:String = postEffect ? 'RuntimePostEffectShader' : 'FlxRuntimeShader';
    final lines:Array<String> = [
      postEffect ? 'import funkin.graphics.shaders.RuntimePostEffectShader;' : 'import flixel.addons.display.FlxRuntimeShader;',
      'import openfl.filters.ShaderFilter;',
      'import funkin.play.PlayState;',
      '',
      'var shader:$type = new $type(Assets.getText(Paths.frag(\'shaders/$name\')), null);'
    ];
    for (entry in uniforms)
    {
      final line:Null<String> = hscriptLine(entry, values.get(entry.name));
      if (line != null) lines.push(line);
    }
    for (target in targets) lines.push(target.camera ? '${target.hx}.filters = [new ShaderFilter(shader)];' : '${target.hx}.shader = shader;');
    final time:Null<String> = timeName(uniforms);
    if (time != null || postEffect)
    {
      lines.push('');
      lines.push('function onUpdate(event:UpdateScriptEvent):Void {');
      if (time != null) lines.push('  shader.setFloat(\'$time\', Conductor.instance.songPosition / 1000);');
      if (postEffect) lines.push('  shader.updateViewInfo(FlxG.width, FlxG.height, FlxG.camera);');
      lines.push('}');
    }
    return lines.join('\n');
  }

  static function timeName(uniforms:Array<ShaderUniform>):Null<String>
  {
    for (entry in uniforms)
      if (entry.type == 'float' && ShaderUniforms.TIME_NAMES.contains(entry.name)) return entry.name;
    return null;
  }

  static function number(value:Float):String
  {
    return EditorUI.formatNumber(value, 3);
  }

  static function luaLine(owner:String, entry:ShaderUniform, value:Null<Array<Float>>):Null<String>
  {
    if (ShaderUniforms.AUTO_NAMES.contains(entry.name)) return null;
    final start:String = '(\'$owner\', \'${entry.name}\', ';
    if (entry.type == 'sampler2D') return 'setShaderSampler2D$start\'yourImage\')';
    if (value == null) return null;
    return switch (entry.type)
    {
      case 'int': 'setShaderInt$start${Std.int(value[0])})';
      case 'bool': 'setShaderBool$start${value[0] != 0})';
      case 'float': 'setShaderFloat$start${number(value[0])})';
      case 'ivec2' | 'ivec3' | 'ivec4': 'setShaderIntArray$start{${[for (v in value) Std.string(Std.int(v))].join(', ')}})';
      case 'bvec2' | 'bvec3' | 'bvec4': 'setShaderBoolArray$start{${[for (v in value) Std.string(v != 0)].join(', ')}})';
      default: 'setShaderFloatArray$start{${[for (v in value) number(v)].join(', ')}})';
    }
  }

  static function hscriptLine(entry:ShaderUniform, value:Null<Array<Float>>):Null<String>
  {
    if (ShaderUniforms.AUTO_NAMES.contains(entry.name)) return null;
    if (entry.type == 'sampler2D') return 'shader.setBitmapData(\'${entry.name}\', Assets.getBitmapData(Paths.image(\'yourImage\')));';
    if (value == null) return null;
    return switch (entry.type)
    {
      case 'int': 'shader.setInt(\'${entry.name}\', ${Std.int(value[0])});';
      case 'bool': 'shader.setBool(\'${entry.name}\', ${value[0] != 0});';
      case 'float': 'shader.setFloat(\'${entry.name}\', ${number(value[0])});';
      case 'ivec2' | 'ivec3' | 'ivec4': 'shader.setIntArray(\'${entry.name}\', [${[for (v in value) Std.string(Std.int(v))].join(', ')}]);';
      case 'bvec2' | 'bvec3' | 'bvec4': 'shader.setBoolArray(\'${entry.name}\', [${[for (v in value) Std.string(v != 0)].join(', ')}]);';
      default: 'shader.setFloatArray(\'${entry.name}\', [${[for (v in value) number(v)].join(', ')}]);';
    }
  }
}
