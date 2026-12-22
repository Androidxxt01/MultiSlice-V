package funkin.modding.psych;

import funkin.assets.Paths.AssetPath;
import funkin.graphics.FunkinSprite;
import funkin.modding.core.ModScope;
import funkin.play.Countdown.CountdownStep;
import funkin.play.PlayState;

using StringTools;

class PsychUI
{
  static final PIXEL_ZOOM:Float = 6;

  static var songId:Null<String> = null;

  static var owner:Null<String> = null;

  static final found:Map<String, Null<AssetPath>> = [];

  static function songOwner():Null<String>
  {
    final id:Null<String> = PlayState.instance?.currentSong?.id;
    if (id == songId) return owner;
    songId = id;
    found.clear();
    final mod:Null<String> = ModScope.songOwner(id);
    owner = PsychDataConverter.isPsychOwner(mod) ? mod : null;
    return owner;
  }

  public static function isPsychSong():Bool
  {
    return songOwner() != null;
  }

  public static function reset():Void
  {
    songId = null;
    owner = null;
    found.clear();
  }

  static function own(path:String):Null<AssetPath>
  {
    final mod:Null<String> = songOwner();
    if (mod == null) return null;
    if (found.exists(path)) return found.get(path);
    final scoped:String = polymod.backends.PolymodAssetLibrary.scoped(path, mod);
    final result:Null<AssetPath> = ModScope.ownerOf(scoped) == mod ? @:privateAccess funkin.assets.Paths.raw(scoped) : null;
    found.set(path, result);
    return result;
  }

  static function interfaceName():String
  {
    #if FEATURE_LUA
    final manager = funkin.modding.lua.LuaScriptManager.current;
    if (manager != null)
    {
      final file:Dynamic = funkin.modding.lua.PsychLuaFunctions.stageFile(manager);
      final custom:String = file == null || file.stageUI == null ? '' : Std.string(file.stageUI).trim();
      if (custom.length > 0) return custom;
    }
    #end
    return PlayState.instance?.currentChart?.noteStyle == 'pixel' ? 'pixel' : 'normal';
  }

  static function isPixel():Bool
  {
    final name:String = interfaceName();
    return name == 'pixel' || name.endsWith('-pixel');
  }

  static function image(name:String):Null<AssetPath>
  {
    if (songOwner() == null) return null;
    final stage:String = interfaceName();
    if (stage == 'normal') return own('assets/images/$name.png');
    final pixel:Bool = isPixel();
    final folder:String = pixel ? stage.split('-pixel')[0].trim() : stage;
    return own('assets/images/${folder}UI/$name${pixel ? '-pixel' : ''}.png');
  }

  public static function countdownImage(step:CountdownStep):Null<AssetPath>
  {
    return switch (step)
    {
      case TWO: image('ready');
      case ONE: image('set');
      case GO: songOwner() != null && interfaceName() == 'pixel' ? own('assets/images/pixelUI/date-pixel.png') : image('go');
      default: null;
    };
  }

  static function ratingImage(rating:String):String
  {
    #if FEATURE_LUA
    final ratings:Dynamic = funkin.modding.lua.LuaScriptManager.current?.psychState.get('ratingsData');
    if (Std.isOfType(ratings, Array))
    {
      for (entry in (ratings : Array<Dynamic>))
        if (entry != null && entry.name == rating && entry.image != null) return Std.string(entry.image);
    }
    #end
    return rating;
  }

  public static function judgementImage(rating:String):Null<AssetPath>
  {
    return songOwner() == null ? null : image(ratingImage(rating));
  }

  public static function numberImage(digit:Int):Null<AssetPath>
  {
    return image('num$digit');
  }

  static function soundSuffix():String
  {
    #if FEATURE_LUA
    final custom:Dynamic = funkin.modding.lua.LuaScriptManager.current?.psychState.get('introSoundsSuffix');
    if (Std.isOfType(custom, String) && (custom : String).length > 0) return custom;
    #end
    return isPixel() ? '-pixel' : '';
  }

  static function sound(name:String):Null<AssetPath>
  {
    return own('assets/sounds/$name.${Constants.EXT_SOUND}');
  }

  public static function countdownSound(step:CountdownStep):Null<AssetPath>
  {
    if (songOwner() == null) return null;
    final name:Null<String> = switch (step)
    {
      case THREE: 'intro3';
      case TWO: 'intro2';
      case ONE: 'intro1';
      case GO: 'introGo';
      default: null;
    };
    return name == null ? null : sound(name + soundSuffix());
  }

  public static function missSound():Null<AssetPath>
  {
    if (songOwner() == null) return null;
    final sounds:Array<AssetPath> = [];
    for (i in 1...4)
    {
      final path:Null<AssetPath> = sound('missnote$i');
      if (path != null) sounds.push(path);
    }
    return sounds.length == 0 ? null : flixel.FlxG.random.getObject(sounds);
  }

  static function sprite(path:Null<AssetPath>, scale:Float, pixelScale:Float):Null<FunkinSprite>
  {
    if (path == null) return null;
    final pixel:Bool = isPixel();
    final result:FunkinSprite = new FunkinSprite();
    result.loadGraphic(funkin.assets.Assets.getFlxGraphic(path));
    result.scale.set(pixel ? pixelScale : scale, pixel ? pixelScale : scale);
    result.antialiasing = !pixel;
    result.scrollFactor.set(0, 0);
    result.updateHitbox();
    return result;
  }

  public static function countdownSprite(step:CountdownStep):Null<FunkinSprite>
  {
    return sprite(countdownImage(step), 1, PIXEL_ZOOM);
  }

  public static function judgementSprite(rating:String):Null<FunkinSprite>
  {
    return sprite(judgementImage(rating), 0.7, PIXEL_ZOOM * 0.85);
  }

  public static function numberSprite(digit:Int):Null<FunkinSprite>
  {
    return sprite(numberImage(digit), 0.5, PIXEL_ZOOM);
  }
}
