import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

using StringTools;

class CppiaMod
{
  static final SOURCE_FOLDER:String = 'cppia-src';

  static final HELP:String = 'Makes and builds mods with compiled (cppia) scripts.

  haxe -cp scripts/cppia --run CppiaMod new <mod folder> [--name "My Mod"]
  haxe -cp scripts/cppia --run CppiaMod build <mod folder> [--target linux|windows|mac|android|ios] [--sdk <folder>] [--with <mod folder>]
  haxe -cp scripts/cppia --run CppiaMod watch <mod folder> [--target ...] [--sdk <folder>]
  haxe -cp scripts/cppia --run CppiaMod info <file.cppia>';

  static var others:Array<String> = [];

  static function main():Void
  {
    final args:Array<String> = Sys.args();
    final options:Map<String, String> = [];
    others = [];
    final values:Array<String> = [];
    var i:Int = 0;
    while (i < args.length)
    {
      if (args[i].startsWith('--') && i + 1 < args.length)
      {
        if (args[i] == '--with') others.push(args[i + 1]);
        else
          options.set(args[i].substr(2), args[i + 1]);
        i++;
      }
      else
        values.push(args[i]);
      i++;
    }

    if (values.length < 2) stop(HELP, values.length == 0 ? 0 : 1);
    switch (values[0])
    {
      case 'new':
        create(values[1], options);
      case 'build':
        Sys.exit(build(values[1], options) ? 0 : 1);
      case 'watch':
        watch(values[1], options);
      case 'info':
        info(values[1]);
      default:
        stop(HELP, 1);
    }
  }

  static function stop(message:String, code:Int):Void
  {
    Sys.println(message);
    Sys.exit(code);
  }

  static function gameRoot():String
  {
    var folder:String = Path.normalize(Sys.getCwd());
    while (folder.length > 1)
    {
      if (FileSystem.exists(Path.join([folder, 'project.hxp']))) return folder;
      final parent:String = Path.directory(folder);
      if (parent == folder) break;
      folder = parent;
    }
    stop('Run this from the folder of the MultiSlice source code (the one with project.hxp).', 1);
    return '';
  }

  static function modId(folder:String):String
  {
    return ~/[^a-z0-9]+/g.replace(Path.withoutDirectory(Path.removeTrailingSlashes(Path.normalize(folder))).toLowerCase(), '-');
  }

  static function className(id:String):String
  {
    final name:String = [for (part in id.split('-')) if (part.length > 0) part.charAt(0).toUpperCase() + part.substr(1)].join('');
    return ~/^[A-Z]/.match(name) ? name + 'Module' : 'Mod' + name + 'Module';
  }

  static function create(folder:String, options:Map<String, String>):Void
  {
    if (FileSystem.exists(folder) && FileSystem.readDirectory(folder).length > 0) stop('$folder already has files in it.', 1);
    final id:String = modId(folder);
    final type:String = className(id);
    FileSystem.createDirectory(Path.join([folder, SOURCE_FOLDER]));
    FileSystem.createDirectory(Path.join([folder, 'scripts']));
    File.saveContent(Path.join([folder, '_polymod_meta.json']), haxe.Json.stringify(
      {
        title: options.get('name') ?? id,
        description: 'A mod with compiled scripts.',
        contributors: [{name: 'Me'}],
        api_version: '0.9.0',
        mod_version: '1.0.0',
        license: 'Apache-2.0'
      }, null, '  '));
    File.saveContent(Path.join([folder, SOURCE_FOLDER, 'import.hx']), 'import funkin.util.ReflectUtil as Reflect;
import funkin.util.ReflectUtil as Type;
');
    File.saveContent(Path.join([folder, SOURCE_FOLDER, '$type.hx']), 'import funkin.modding.events.ScriptEvent;
import funkin.modding.module.Module;
import funkin.play.PlayState;

class $type extends Module
{
  public function new()
  {
    super("$id");
  }

  override public function onNoteHit(event:HitNoteScriptEvent):Void
  {
    super.onNoteHit(event);
    if (event.isComboBreak) return;
    PlayState.instance.camHUD.zoom += 0.01;
  }
}
');
    Sys.println('Created $folder. Edit $SOURCE_FOLDER/$type.hx, then run: haxe -cp scripts/cppia --run CppiaMod build $folder');
  }

  static function hostTarget():String
  {
    return switch (Sys.systemName())
    {
      case 'Windows': 'windows';
      case 'Mac': 'mac';
      default: 'linux';
    }
  }

  static function build(folder:String, options:Map<String, String>):Bool
  {
    final sources:String = Path.join([folder, SOURCE_FOLDER]);
    if (!FileSystem.exists(sources))
    {
      Sys.println('$folder has no $SOURCE_FOLDER folder.');
      return false;
    }
    final root:String = gameRoot();
    final target:String = options.get('target') ?? hostTarget();
    final tag:String = options.exists('target') ? '.$target' : '';
    final scripts:String = Path.join([folder, 'scripts']);
    FileSystem.createDirectory(scripts);
    final output:String = FileSystem.absolutePath(Path.join([scripts, '${modId(folder)}$tag.cppia']));

    final args:Array<String> = [];
    final sdk:Null<String> = options.get('sdk');
    if (sdk != null)
    {
      args.push('--sdk');
      args.push(sdk);
    }
    for (other in others)
    {
      final code:String = Path.join([other, SOURCE_FOLDER]);
      args.push('--with');
      args.push(FileSystem.absolutePath(FileSystem.exists(code) ? code : other));
    }
    args.push('--target');
    args.push(target);
    args.push(root);
    args.push(FileSystem.absolutePath(sources));
    args.push(output);

    final script:String = Path.join([root, 'scripts/cppia/build_cppia']);
    final code:Int = Sys.systemName() == 'Windows' ? Sys.command('powershell',
      ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', '$script.ps1'].concat(args)) : Sys.command('bash', ['$script.sh'].concat(args));
    if (code == 0) Sys.println('Reload the mods in the game (F5) to use it.');
    return code == 0;
  }

  static function stamp(folder:String):String
  {
    final result:StringBuf = new StringBuf();
    for (name in FileSystem.readDirectory(folder))
    {
      final path:String = Path.join([folder, name]);
      if (FileSystem.isDirectory(path)) result.add(stamp(path));
      else
        result.add('$path:${FileSystem.stat(path).mtime.getTime()};');
    }
    return result.toString();
  }

  static function watch(folder:String, options:Map<String, String>):Void
  {
    final sources:String = Path.join([folder, SOURCE_FOLDER]);
    if (!FileSystem.exists(sources)) stop('$folder has no $SOURCE_FOLDER folder.', 1);
    var known:String = '';
    while (true)
    {
      final now:String = stamp(sources);
      if (now != known)
      {
        known = now;
        build(folder, options);
        Sys.println('Waiting for changes in $sources...');
      }
      Sys.sleep(1);
    }
  }

  static function info(path:String):Void
  {
    if (!FileSystem.exists(path)) stop('$path does not exist.', 1);
    final data:haxe.io.Bytes = File.getBytes(path);
    final text:String = data.toString();
    if (!text.startsWith('CPPIA')) stop('$path is not a text cppia, so the game will not load it. Build it with this tool.', 1);

    var at:Int = 5;
    function token():String
    {
      while (at < data.length && data.get(at) <= 32) at++;
      final start:Int = at;
      while (at < data.length && data.get(at) > 32) at++;
      return data.getString(start, at - start);
    }
    function readString():String
    {
      final length:Int = Std.parseInt(token()) ?? 0;
      at++;
      final result:String = data.getString(at, length);
      at += length;
      return result;
    }

    final strings:Array<String> = [for (_ in 0...(Std.parseInt(token()) ?? 0)) readString()];
    var version:String = '?';
    for (value in strings) if (value.startsWith('polymod-cppia-stamp:')) version = value.substr('polymod-cppia-stamp:'.length);
    final types:Int = Std.parseInt(token()) ?? 0;
    Sys.println('$path');
    Sys.println('  size:           ${data.length} bytes');
    Sys.println('  script version: $version');
    Sys.println('  types used:     $types');
  }
}
