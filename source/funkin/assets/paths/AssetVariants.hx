package funkin.assets.paths;

using StringTools;

/**
 * Picks a version of an asset made for the player's language, device or quality setting, when one exists.
 *
 * A variant sits next to the normal file with a tag before the extension:
 * `menuBG.pt-BR.png`, `menuBG.pt.png`, `menuBG.android.png`, `menuBG.mobile.png`, `menuBG.low.png`.
 * The first tag found in `tags()` wins, so language beats device and device beats quality.
 *
 * Spritesheets stay matched: a variant image is only used when its `.xml`, `.txt` or `.json` has the same variant, and the other way around.
 * Variant images are drawn at their own size, so a `.low` spritesheet needs its own data file.
 *
 * Mods can also use folders: `_variants/<tag>/images/menuBG.png` inside the mod.
 */
@:nullSafety
class AssetVariants
{
  /**
   * Turn off to always load the normal files.
   */
  public static var enabled:Bool = true;

  /**
   * Extra tags tried before every other one, for example `['christmas']` during an event.
   */
  public static var extraTags(default, set):Array<String> = [];

  static final IMAGE_EXTENSIONS:Array<String> = ['png', 'astc', 'ktx2', 'ktx', 'dds', 'jpg', 'jpeg', 'webp', 'bmp', 'tga', 'qoi'];
  static final DATA_EXTENSIONS:Array<String> = ['xml', 'txt', 'json'];

  static var cachedTags:Null<Array<String>> = null;
  static var picks:Map<String, String> = [];

  /**
   * The tags tried right now, best first.
   */
  public static function tags():Array<String>
  {
    if (cachedTags != null) return cachedTags;
    final result:Array<String> = [];
    for (tag in extraTags)
      push(result, tag);

    final language:String = currentLanguage();
    if (language.length > 0)
    {
      push(result, language);
      final dash:Int = language.indexOf('-');
      if (dash > 0) push(result, language.substr(0, dash));
    }

    final platforms:Array<String> = funkin.modding.PolymodHandler.platformVariants();
    var i:Int = platforms.length;
    while (i-- > 0)
      push(result, platforms[i]);

    if (lowQuality()) push(result, 'low');

    cachedTags = result;
    return result;
  }

  /**
   * The variant folders given to Polymod, last one wins there.
   */
  public static function polymodVariants():Array<String>
  {
    final result:Array<String> = funkin.modding.PolymodHandler.platformVariants();
    if (lowQuality()) result.push('low');
    final language:String = currentLanguage();
    if (language.length > 0)
    {
      final dash:Int = language.indexOf('-');
      if (dash > 0) result.push(language.substr(0, dash));
      result.push(language);
    }
    for (tag in extraTags)
      result.push(tag);
    return result;
  }

  /**
   * Picks the file name to load. Returns `fileName` unchanged when no variant exists.
   * @param fileName The path without extension, without `assets/`.
   * @param ext The extension, without the dot.
   * @param library The asset library.
   */
  public static function pick(fileName:String, ext:String, library:String = 'default'):String
  {
    if (!enabled || fileName.length == 0 || ext.length == 0) return fileName;
    final key:String = '$library|$fileName.$ext';
    final known:Null<String> = picks.get(key);
    if (known != null) return known;

    var result:String = fileName;
    final lowerExt:String = ext.toLowerCase();
    for (tag in tags())
    {
      final candidate:String = '$fileName.$tag';
      if (!fileExists(candidate, ext, library)) continue;
      if (!companionsMatch(fileName, candidate, lowerExt, library)) continue;
      result = candidate;
      break;
    }
    picks.set(key, result);
    return result;
  }

  /**
   * Recomputes the tags after the language, quality or `extraTags` changed, and forgets earlier picks.
   * Polymod's variant folders follow too. Graphics already loaded stay until they are loaded again.
   */
  public static function refresh():Void
  {
    cachedTags = null;
    picks.clear();
    polymod.PolymodConfig.variants = polymodVariants();
    funkin.assets.Paths.clearCache();
  }

  /**
   * How many picks are remembered.
   */
  public static function cacheSize():Int
  {
    var count:Int = 0;
    for (_ in picks.keys())
      count++;
    return count;
  }

  static function companionsMatch(fileName:String, candidate:String, ext:String, library:String):Bool
  {
    final companions:Array<String> = IMAGE_EXTENSIONS.contains(ext) ? DATA_EXTENSIONS : (DATA_EXTENSIONS.contains(ext) ? IMAGE_EXTENSIONS : []);
    for (other in companions)
    {
      if (fileExists(fileName, other, library) && !fileExists(candidate, other, library)) return false;
    }
    return true;
  }

  static function fileExists(fileName:String, ext:String, library:String):Bool
  {
    final path:String = library == 'default' ? 'assets/$fileName.$ext' : 'assets/$library/$fileName.$ext';
    return funkin.assets.Assets.exists(path) || funkin.assets.Assets.exists(path.replace('assets/', 'assets/exclude/'));
  }

  static function currentLanguage():String
  {
    try
    {
      return funkin.Translations.currentCode();
    }
    catch (_)
    {
      return '';
    }
  }

  static function lowQuality():Bool
  {
    try
    {
      return funkin.Preferences.lowQuality;
    }
    catch (_)
    {
      return false;
    }
  }

  static inline function push(list:Array<String>, tag:Null<String>):Void
  {
    if (tag != null && tag.length > 0 && !list.contains(tag)) list.push(tag);
  }

  static function set_extraTags(value:Array<String>):Array<String>
  {
    extraTags = value ?? [];
    refresh();
    return extraTags;
  }
}
