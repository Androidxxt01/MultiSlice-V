package funkin.modding.psych;

/**
 * Makes the HScript files of Psych Engine mods ready for the script parser.
 *
 * SScript (0.7) and Iris (1.0) accept `package`, `using` and modifiers such as `public` or `static` outside of a class.
 * Every line stays on the same line number, so errors point to the right place.
 */
class PsychScriptSource
{
  static final IMPORT:EReg = ~/^[ \t]*import[ \t]+([A-Za-z0-9_.]+?)(\.\*)?(?:[ \t]+(?:as|in)[ \t]+([A-Za-z0-9_]+))?[ \t]*;/gm;

  static final PACKAGE:EReg = ~/^[ \t]*package\b[A-Za-z0-9_. \t]*;/gm;

  static final USING:EReg = ~/^[ \t]*using[ \t]+([A-Za-z0-9_.]+)[ \t]*;/gm;

  static final MODIFIERS:EReg = ~/^([ \t]*)((?:(?:public|private|static|inline|override|dynamic|extern)[ \t]+)+)(?=(?:var|final|function)\b)/gm;

  /**
   * @param onImport Gets the path and the alias of every `import`.
   * @param onUsing Gets the path of every `using`.
   * @return The script without what the parser does not know.
   */
  public static function clean(source:String, onImport:(path:String, alias:Null<String>) -> Void, onUsing:String->Void):String
  {
    var result:String = StringTools.replace(source, '\r\n', '\n');
    if (result.charCodeAt(0) == 0xFEFF) result = result.substr(1);
    if (result.indexOf('import') >= 0)
    {
      result = IMPORT.map(result, rule ->
      {
        if (rule.matched(2) == null) onImport(rule.matched(1), rule.matched(3));
        return '';
      });
    }
    if (result.indexOf('package') >= 0) result = PACKAGE.replace(result, '');
    if (result.indexOf('using') >= 0)
    {
      result = USING.map(result, rule ->
      {
        onUsing(rule.matched(1));
        return '';
      });
    }
    return MODIFIERS.replace(result, '$1');
  }
}
