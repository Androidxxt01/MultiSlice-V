package funkin.modding.psych;

import funkin.modding.MultiSlice;
import funkin.ui.credits.CreditsData;

using StringTools;

class PsychCredits
{
  public static function entries():Array<CreditsDataRole>
  {
    final result:Array<CreditsDataRole> = [];
    final language:String = PsychBackend.PsychLanguage.current();
    for (mod in MultiSlice.getEnabledMods())
    {
      if (!PsychDataConverter.isPsychOwner(mod.id)) continue;
      final content:Null<String> = MultiSlice.readModFile(mod.id, 'data/credits-$language.txt') ?? MultiSlice.readModFile(mod.id, 'data/credits.txt');
      if (content != null) for (role in parse(content, mod.title)) result.push(role);
    }
    return result;
  }

  public static function parse(content:String, title:String):Array<CreditsDataRole>
  {
    final result:Array<CreditsDataRole> = [];
    var role:Null<CreditsDataRole> = null;
    for (raw in content.replace('\r', '').split('\n'))
    {
      final line:String = raw.trim();
      if (line.length == 0) continue;
      final parts:Array<String> = [for (part in line.replace('\\n', ' ').split('::')) part.trim()];
      if (parts.length <= 1)
      {
        role = {header: parts[0], body: [], appendBackers: false};
        result.push(role);
        continue;
      }
      if (role == null)
      {
        role = {header: title, body: [], appendBackers: false};
        result.push(role);
      }
      final description:String = parts.length > 2 ? parts[2] : '';
      role.body.push({line: description.length > 0 ? '${parts[0]} - $description' : parts[0]});
    }
    return result.filter(entry -> entry.body.length > 0);
  }
}
