package funkin.ui.debug.shader;

import flixel.addons.display.FlxRuntimeShader;
import funkin.graphics.shaders.RuntimePostEffectShader;
import openfl.display.Shader;

typedef ShaderIssue =
{
  var line:Int;
  var message:String;
  var vertex:Bool;
}

typedef ShaderResult =
{
  var shader:Null<FlxRuntimeShader>;
  var error:String;
  var issues:Array<ShaderIssue>;
}

@:access(openfl.display.Shader)
@:access(openfl.display3D.Context3D)
class ShaderCompiler
{
  static final POST_EFFECT:EReg = ~/\b(screenCoord|uScreenResolution|uCameraBounds|uFrameBounds|screenToWorld|worldToScreen|screenToFrame|screenToBitmap|bitmapCoordScale|sampleBitmapScreen|sampleBitmapWorld)\b/;

  static final PRETTY_SOURCE:EReg = ~/^\s*(\d+) \| (.*)$/;

  static final PRETTY_NOTE:EReg = ~/^\s*\|\s*(.*)$/;

  static final RAW_LINE:EReg = ~/^(?:[A-Za-z]+: ?)?\d+(?::(\d+)(?:\(\d+\))?|\((\d+)\)) ?:\s*(.+)$/;

  static final MAX_ISSUES:Int = 20;

  public static function usesPostEffect(fragment:String):Bool
  {
    return fragment.contains('#pragma header') && POST_EFFECT.match(ShaderUniforms.stripComments(fragment));
  }

  public static function compile(fragment:String, ?vertex:String):ShaderResult
  {
    final previous = Shader.onCompileError;
    final reports:Array<String> = [];
    Shader.onCompileError = function(_, _, message:String):Bool
    {
      reports.push(message);
      return true;
    };
    var compiled:Null<FlxRuntimeShader> = null;
    try
    {
      if (usesPostEffect(fragment) && (vertex == null || vertex.trim().length == 0)) compiled = new RuntimePostEffectShader(fragment);
      else
        compiled = new FlxRuntimeShader(fragment, vertex);
      final created:FlxRuntimeShader = compiled;
      created.__context = FlxG.stage.context3D;
      created.__init();
    }
    catch (e:Dynamic)
    {
      reports.push(Std.string(e));
    }
    Shader.onCompileError = previous;
    if (compiled != null && reports.length == 0) return {shader: compiled, error: '', issues: []};

    if (compiled != null) forget(compiled);
    final error:String = reports.length > 0 ? reports[0] : 'Unknown error';
    final issues:Array<ShaderIssue> = findIssues(error, fragment, vertex ?? '', compiled);
    return {shader: null, error: issues.length > 0 ? summary(issues) : shorten(error), issues: issues};
  }

  static function forget(broken:FlxRuntimeShader):Void
  {
    final program:Null<openfl.display3D.Program3D> = broken.program;
    final context:Null<openfl.display3D.Context3D> = broken.__context;
    if (program == null || context == null) return;
    for (key => known in context.__programs)
    {
      if (known != program) continue;
      context.__programs.remove(key);
      break;
    }
    broken.program = null;
    try
    {
      program.dispose();
    }
    catch (_:Dynamic) {}
  }

  static function summary(issues:Array<ShaderIssue>):String
  {
    return [for (issue in issues) describe(issue)].join('\n');
  }

  public static function describe(issue:ShaderIssue):String
  {
    final place:String = issue.vertex ? 'Vertex, line ${issue.line}' : 'Line ${issue.line}';
    return issue.line > 0 ? '$place: ${issue.message}' : issue.message;
  }

  static function shorten(error:String):String
  {
    final lines:Array<String> = [for (line in error.split('\n')) if (line.trim().length > 0) line.trim()];
    return lines.slice(0, 4).join('\n');
  }

  public static function findIssues(error:String, fragment:String, vertex:String, ?compiled:FlxRuntimeShader):Array<ShaderIssue>
  {
    final isVertex:Bool = error.startsWith('Error compiling vertex');
    final user:Array<String> = (isVertex ? vertex : fragment).split('\n');
    final lines:Array<String> = error.split('\n');
    var sourceStart:Int = -1;
    for (i in 0...lines.length)
    {
      if (!lines[i].startsWith('#version')) continue;
      sourceStart = i;
      break;
    }
    final processed:Array<String> = if (sourceStart >= 0) lines.slice(sourceStart); else if (compiled == null) []; else
      ((isVertex ? compiled.__processedVertexSource : compiled.__processedFragmentSource) ?? '').split('\n');
    final offset:Int = headerLines(processed, user);

    final issues:Array<ShaderIssue> = [];
    final seen:Map<String, Bool> = [];
    var pending:Int = 0;
    var pendingText:String = '';
    function add(reported:Int, source:String, message:String):Void
    {
      if (issues.length >= MAX_ISSUES) return;
      final line:Int = userLine(reported, source, offset, user);
      final cleaned:String = cleanMessage(message);
      if (seen.exists('$line$cleaned')) return;
      seen.set('$line$cleaned', true);
      issues.push({line: line, message: cleaned, vertex: isVertex});
    }

    for (text in (sourceStart >= 0 ? lines.slice(0, sourceStart) : lines))
    {
      if (pending > 0)
      {
        if (PRETTY_NOTE.match(text)) add(pending, pendingText, PRETTY_NOTE.matched(1));
        pending = 0;
        if (PRETTY_NOTE.match(text)) continue;
      }
      if (PRETTY_SOURCE.match(text))
      {
        pending = Std.parseInt(PRETTY_SOURCE.matched(1)) ?? 0;
        pendingText = PRETTY_SOURCE.matched(2);
        if (pending > processed.length && processed.length > 1)
        {
          add(pending, '', pendingText);
          pending = 0;
        }
      }
      else if (RAW_LINE.match(text.trim()))
      {
        final first:Null<String> = RAW_LINE.matched(1);
        final reported:Int = Std.parseInt(first == null || first.length == 0 ? RAW_LINE.matched(2) : first) ?? 0;
        add(reported, reported > 0 && reported <= processed.length ? processed[reported - 1] : '', RAW_LINE.matched(3));
      }
    }
    issues.sort((a, b) -> a.line - b.line);
    return issues;
  }

  static function headerLines(processed:Array<String>, user:Array<String>):Int
  {
    final places:Map<String, Int> = [];
    for (i in 0...processed.length)
    {
      final text:String = processed[i].trim();
      if (text.length > 3) places.set(text, places.exists(text) ? -1 : i);
    }
    final votes:Map<Int, Int> = [];
    var best:Int = Std.int(Math.max(0, processed.length - user.length));
    var bestVotes:Int = 0;
    for (i in 0...user.length)
    {
      final place:Null<Int> = places.get(user[i].trim());
      if (place == null || place < 0) continue;
      final offset:Int = place - i;
      final count:Int = (votes.get(offset) ?? 0) + 1;
      votes.set(offset, count);
      if (count >= bestVotes)
      {
        bestVotes = count;
        best = offset;
      }
    }
    return best;
  }

  static function userLine(reported:Int, source:String, offset:Int, user:Array<String>):Int
  {
    final expected:Int = reported - offset;
    final wanted:String = source.trim();
    if (wanted.length > 1)
    {
      var best:Int = 0;
      for (i in 0...user.length)
      {
        if (user[i].trim() != wanted) continue;
        if (best == 0 || Math.abs(i + 1 - expected) < Math.abs(best - expected)) best = i + 1;
      }
      if (best > 0) return best;
    }
    return expected >= 1 && expected <= user.length ? expected : 0;
  }

  static function cleanMessage(message:String):String
  {
    var result:String = message.trim();
    result = ~/^(error|warning)\s*(C\d+)?:\s*/i.replace(result, '');
    return result.length > 0 ? result.charAt(0).toUpperCase() + result.substr(1) : 'Unknown error';
  }
}
