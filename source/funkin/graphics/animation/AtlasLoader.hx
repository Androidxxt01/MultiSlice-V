package funkin.graphics.animation;

import animate.FlxAnimateFrames.FilterQuality;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.frames.FlxAtlasParser;
import flixel.graphics.frames.FlxFramesCollection;
import flixel.math.FlxPoint;
import flixel.system.FlxAssets.FlxGraphicAsset;
import openfl.display.BitmapData;

using StringTools;

enum abstract AtlasFormat(String) from String to String
{
  var SPARROW = 'sparrow';
  var TEXTURE_PACKER_XML = 'texturepacker-xml';
  var TEXTURE_PACKER_JSON = 'texturepacker-json';
  var ASEPRITE = 'aseprite';
  var PACKER = 'packer';
  var LIBGDX = 'libgdx';
  var COCOS2D = 'cocos2d';
  var ANIMATE = 'animateatlas';
  var IMAGE = 'image';
  var NONE = 'none';
}

class AtlasQuality
{
  public static var animateFilterQuality:FilterQuality = #if mobile MEDIUM #else HIGH #end;

  public static var smoothing:Bool = true;

  public static var frameInset:Float = 0;

  public static var keepPixelData:Bool = false;
}

@:nullSafety
class AtlasLoader
{
  static final DESCRIPTIONS:Array<String> = ['xml', 'json', 'atlas', 'plist', 'txt'];

  public static function detect(key:String):AtlasFormat
  {
    if (funkin.Paths.exists('$key/Animation.json')) return ANIMATE;

    for (extension in DESCRIPTIONS)
    {
      final text:Null<String> = funkin.Paths.getText('$key.$extension');
      if (text == null) continue;
      switch (FlxAtlasParser.detect(text))
      {
        case FlxAtlasTextFormat.SPARROW:
          return SPARROW;
        case FlxAtlasTextFormat.TEXTURE_PACKER_XML:
          return TEXTURE_PACKER_XML;
        case FlxAtlasTextFormat.TEXTURE_PACKER_JSON:
          return TEXTURE_PACKER_JSON;
        case FlxAtlasTextFormat.ASEPRITE:
          return ASEPRITE;
        case FlxAtlasTextFormat.LIBGDX:
          return LIBGDX;
        case FlxAtlasTextFormat.COCOS2D:
          return COCOS2D;
        case FlxAtlasTextFormat.SPRITE_SHEET_PACKER:
          return PACKER;
        case FlxAtlasTextFormat.UNKNOWN:
      }
    }
    if (funkin.Paths.imageExists(key)) return IMAGE;
    return NONE;
  }

  public static function load(key:String, ?format:AtlasFormat):Null<FlxFramesCollection>
  {
    final kind:AtlasFormat = format ?? detect(key);
    if (kind == NONE || kind == ANIMATE) return null;

    final pages:Null<FlxFramesCollection> = loadPages(key, kind);
    if (pages != null) return applyInset(pages);

    final graphic:Null<FlxGraphic> = loadGraphic(key);
    if (graphic == null) return null;

    var frames:Null<FlxFramesCollection> = null;
    try
    {
      frames = switch (kind)
      {
        case SPARROW:
          FlxAtlasFrames.fromSparrow(graphic, clean(funkin.Paths.getText('$key.xml')));
        case TEXTURE_PACKER_XML:
          FlxAtlasFrames.fromTexturePackerXml(graphic, clean(funkin.Paths.getText('$key.xml')));
        case TEXTURE_PACKER_JSON:
          FlxAtlasFrames.fromTexturePackerJson(graphic, clean(funkin.Paths.getText('$key.json')), true);
        case ASEPRITE:
          FlxAtlasFrames.fromAseprite(graphic, clean(funkin.Paths.getText('$key.json')));
        case LIBGDX:
          FlxAtlasFrames.fromLibGdx(graphic, clean(funkin.Paths.getText('$key.atlas')));
        case COCOS2D:
          FlxAtlasFrames.fromCocos2d(graphic, clean(funkin.Paths.getText('$key.plist')));
        case PACKER:
          FlxAtlasFrames.fromSpriteSheetPacker(graphic, clean(funkin.Paths.getText('$key.txt')));
        case IMAGE:
          graphic.imageFrame;
        default:
          null;
      }
    }
    catch (e:Dynamic)
    {
      frames = null;
    }

    if (frames == null) return null;
    return applyInset(frames);
  }

  static function loadPages(key:String, kind:AtlasFormat):Null<FlxFramesCollection>
  {
    if (kind != LIBGDX && kind != TEXTURE_PACKER_JSON) return null;

    final text:String = clean(funkin.Paths.getText(kind == LIBGDX ? '$key.atlas' : '$key.json'));
    if (kind == LIBGDX ? FlxAtlasParser.libGdxPages(text).length < 2 : text.indexOf('"textures"') == -1) return null;

    final folder:String = key.substr(0, key.lastIndexOf('/') + 1);
    final getPage:String->FlxGraphicAsset = image ->
    {
      final page:Null<FlxGraphic> = loadGraphic(folder + haxe.io.Path.withoutExtension(image));
      if (page == null) throw 'The atlas page $image is missing';
      return page;
    };
    try
    {
      return kind == LIBGDX ? FlxAtlasFrames.fromLibGdxPages(text, getPage) : FlxAtlasFrames.fromTexturePackerPages(text, getPage, true);
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  public static function loadGraphic(key:String):Null<FlxGraphic>
  {
    final path:Null<String> = funkin.Paths.findFirst(key, funkin.Paths.IMAGE_EXTENSIONS);
    if (path == null) return null;

    final existing:Null<FlxGraphic> = FlxG.bitmap.get(path);
    if (existing != null) return existing;

    try
    {
      final bitmap:Null<BitmapData> = funkin.Assets.getBitmapData(path);
      if (bitmap == null) return null;
      final graphic:Null<FlxGraphic> = FlxG.bitmap.add(bitmap, false, path);
      if (graphic == null) return null;
      graphic.persist = false;
      return graphic;
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  public static function clean(text:Null<String>):String
  {
    if (text == null) return '';
    return text.replace(String.fromCharCode(0xFEFF), '').trim();
  }

  static function applyInset(frames:FlxFramesCollection):FlxFramesCollection
  {
    if (AtlasQuality.frameInset <= 0) return frames;
    final border:FlxPoint = FlxPoint.get(AtlasQuality.frameInset, AtlasQuality.frameInset);
    final result:FlxFramesCollection = frames.addBorder(border);
    border.put();
    return result;
  }
}
