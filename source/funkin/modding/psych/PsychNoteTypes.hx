package funkin.modding.psych;

import funkin.data.song.SongData.SongNoteData;

using StringTools;

typedef PsychNoteProperty =
{
  var name:String;
  var value:Dynamic;
}

class PsychNoteTypes
{
  public static function apply(notes:Array<SongNoteData>):Void
  {
    final loaded:Map<String, Array<PsychNoteProperty>> = [];
    for (note in notes)
    {
      final kind:Null<String> = note?.kind;
      if (kind == null || kind.length == 0) continue;
      var list:Null<Array<PsychNoteProperty>> = loaded.get(kind);
      if (list == null)
      {
        list = load(kind);
        loaded.set(kind, list);
      }
      for (property in list) setProperty(note, property);
    }
  }

  static function load(kind:String):Array<PsychNoteProperty>
  {
    final path:String = 'assets/custom_notetypes/$kind.txt';
    if (!openfl.utils.Assets.exists(path)) return [];
    return parse(openfl.utils.Assets.getText(path));
  }

  public static function parse(content:String):Array<PsychNoteProperty>
  {
    final result:Array<PsychNoteProperty> = [];
    for (raw in content.replace('\r', '').split('\n'))
    {
      final line:String = raw.trim();
      var separator:Int = line.indexOf(':');
      if (separator < 0) separator = line.indexOf('=');
      if (separator <= 0) continue;
      final name:String = [for (part in line.substr(0, separator).split('.')) part.trim()].join('.');
      if (name.length > 0 && name != 'noteType') result.push({name: name, value: readValue(line.substr(separator + 1).trim())});
    }
    return result;
  }

  static function readValue(text:String):Dynamic
  {
    final first:String = text.charAt(0);
    if (first == '"' || first == "'") return text.substring(1, Std.int(Math.max(1, text.length - 1)));
    return switch (text)
    {
      case 'true': true;
      case 'false': false;
      case 'null': null;
      default:
        if (text.contains('.')) Std.parseFloat(text);
        else
          Std.parseInt(text);
    };
  }

  static function setProperty(note:SongNoteData, property:PsychNoteProperty):Void
  {
    if (PsychNoteFlags.isRgbField(property.name)) PsychNoteFlags.setRgb(note, property.name, property.value);
    else if (property.name == 'texture')
    {
      final style:Null<String> = PsychNoteSkin.styleFor(property.value == null ? null : Std.string(property.value));
      if (style != null) PsychNoteFlags.set(note, 'noteStyle', style);
    }
    else
      PsychNoteFlags.set(note, property.name, property.value);
  }
}
