package funkin.modding.psych;

import funkin.modding.psych.PsychChartConverter.toFloat;
import haxe.Json;

using StringTools;

class PsychDataConverter
{
  public static function character(id:String, raw:Dynamic, hasAtlas:String->Bool, ?readText:String->Null<String>, ?scope:String->String):Null<String>
  {
    if (raw == null) return null;
    final scale:Float = Math.max(0.0001, toFloat(Reflect.field(raw, 'scale'), 1));
    final imageField:String = PsychChartConverter.stringField(raw, 'image', 'characters/$id');
    final images:Array<String> = [for (part in imageField.split(',')) if (part.trim().length > 0) part.trim()];
    final image:String = images.length > 0 ? images[0] : 'characters/$id';
    final position:Array<Float> = floats(Reflect.field(raw, 'position'), [0, 0]);
    final camera:Array<Float> = floats(Reflect.field(raw, 'camera_position'), [0, 0]);

    var renderType:String = 'sparrow';
    if (hasAtlas('images/$image/Animation.json')) renderType = 'animateatlas';
    else if (hasAtlas('images/$image.txt') && !hasAtlas('images/$image.xml')) renderType = 'packer';
    else if (images.length > 1) renderType = 'multisparrow';

    final symbols:Array<String> = renderType == 'animateatlas' && readText != null ? atlasSymbols(readText('images/$image/Animation.json')) : [];
    final animations:Array<Dynamic> = [];
    final rawAnimations:Dynamic = Reflect.field(raw, 'animations');
    if (Std.isOfType(rawAnimations, Array))
    {
      for (anim in (rawAnimations : Array<Dynamic>))
      {
        if (anim == null) continue;
        final name:String = PsychChartConverter.stringField(anim, 'anim', '');
        if (name.length == 0) continue;
        final offsets:Array<Float> = floats(Reflect.field(anim, 'offsets'), [0, 0]);
        final entry:Dynamic = {
          name: name,
          prefix: PsychChartConverter.stringField(anim, 'name', name),
          frameRate: Std.int(toFloat(Reflect.field(anim, 'fps'), 24)),
          looped: Reflect.field(anim, 'loop') == true,
          offsets: [offsets[0] / scale, offsets[1] / scale]
        };
        final indices:Dynamic = Reflect.field(anim, 'indices');
        if (Std.isOfType(indices, Array) && (indices : Array<Dynamic>).length > 0)
        {
          Reflect.setField(entry, 'frameIndices', [for (index in (indices : Array<Dynamic>)) Std.int(toFloat(index, 0))]);
        }
        if (renderType == 'multisparrow' && images.length > 1)
        {
          final atlas:Null<String> = findAtlasFor(images, PsychChartConverter.stringField(anim, 'name', name), readText);
          if (atlas != null && atlas != image) Reflect.setField(entry, 'assetPath', scope != null ? scope(atlas) : atlas);
        }
        if (renderType == 'animateatlas')
        {
          final symbol:Null<String> = findSymbol(symbols, entry.prefix, Reflect.hasField(entry, 'frameIndices'));
          Reflect.setField(entry, 'animType', symbol == null ? 'framelabel' : 'symbol');
          if (symbol != null) Reflect.setField(entry, 'prefix', symbol);
        }
        animations.push(entry);
      }
    }

    var healthIcon:String = PsychChartConverter.stringField(raw, 'healthicon', id);
    if (healthIcon.startsWith('icons/')) healthIcon = healthIcon.substr('icons/'.length);
    if (healthIcon.startsWith('icon-') && healthIcon.length > 'icon-'.length) healthIcon = healthIcon.substr('icon-'.length);
    final pixel:Bool = Reflect.field(raw, 'no_antialiasing') == true;
    final result:Dynamic = {
      version: '1.0.2',
      name: id,
      renderType: renderType,
      assetPath: scope != null ? scope(image) : image,
      scale: scale,
      isPixel: pixel,
      flipX: Reflect.field(raw, 'flip_x') == true,
      singTime: toFloat(Reflect.field(raw, 'sing_duration'), 4) * 1.1,
      danceEvery: hasAnimation(animations, 'danceLeft') && hasAnimation(animations, 'danceRight') ? 1 : 2,
      offsets: [position[0] / scale, position[1] / scale],
      cameraOffsets: camera,
      healthIcon: {
        id: healthIcon,
        isPixel: healthIcon.endsWith('-pixel'),
        flipX: false,
        scale: 1,
        offsets: [0, 25],
        shouldBop: true
      },
      animations: animations,
      startingAnimation: hasAnimation(animations, 'danceLeft') ? 'danceLeft' : 'idle'
    };
    final healthColor:Null<String> = healthBarColor(Reflect.field(raw, 'healthbar_colors'));
    if (healthColor != null) Reflect.setField(result, 'healthBarColor', healthColor);
    if (renderType == 'animateatlas')
    {
      Reflect.setField(result, 'atlasSettings', {
        swfMode: true,
        cacheOnLoad: false,
        filterQuality: 1,
        applyStageMatrix: false,
        useRenderTexture: false,
        postStageMatrixApply: false,
        symbolOrigin: true
      });
    }
    return Json.stringify(result, null, '  ');
  }

  public static function atlasSymbols(content:Null<String>):Array<String>
  {
    if (content == null) return [];
    final data:Dynamic = try Json.parse(content.startsWith(String.fromCharCode(0xFEFF)) ? content.substr(1) : content) catch (e:Dynamic) null;
    if (data == null) return [];
    final dictionary:Dynamic = Reflect.field(data, 'SD') ?? Reflect.field(data, 'SYMBOL_DICTIONARY');
    final list:Dynamic = dictionary == null ? null : (Reflect.field(dictionary, 'S') ?? Reflect.field(dictionary, 'Symbols'));
    if (!Std.isOfType(list, Array)) return [];
    final result:Array<String> = [];
    for (symbol in (list : Array<Dynamic>))
    {
      final name:Dynamic = symbol == null ? null : (Reflect.field(symbol, 'SN') ?? Reflect.field(symbol, 'SYMBOL_name'));
      if (name != null) result.push(Std.string(name));
    }
    return result;
  }

  static function findSymbol(symbols:Array<String>, name:String, exactOnly:Bool):Null<String>
  {
    if (name.endsWith('\\')) return symbols.contains(name.substr(0, name.length - 1)) ? name.substr(0, name.length - 1) : null;
    if (symbols.contains(name)) return name;
    if (exactOnly) return null;
    for (symbol in symbols) if (symbol.startsWith(name)) return symbol;
    return null;
  }

  static function healthBarColor(value:Dynamic):Null<String>
  {
    if (!Std.isOfType(value, Array)) return null;
    final list:Array<Dynamic> = value;
    if (list.length < 3) return null;
    final hex = (index:Int) -> StringTools.hex(Std.int(Math.max(0, Math.min(255, toFloat(list[index], 161)))), 2);
    return '#' + hex(0) + hex(1) + hex(2);
  }

  static final atlasCache:Map<String, Array<String>> = [];

  static function findAtlasFor(images:Array<String>, prefix:String, ?readText:String->Null<String>):Null<String>
  {
    if (images.length == 0) return null;
    if (readText == null) return images[0];
    for (image in images)
    {
      final path:String = 'images/$image.xml';
      var names:Null<Array<String>> = atlasCache.get(path);
      if (names == null)
      {
        names = [];
        final content:Null<String> = readText(path);
        if (content != null)
        {
          final pattern:EReg = ~/name="([^"]*)"/g;
          var position:Int = 0;
          while (pattern.matchSub(content, position))
          {
            names.push(pattern.matched(1));
            final matched = pattern.matchedPos();
            position = matched.pos + matched.len;
          }
        }
        atlasCache.set(path, names);
      }
      for (name in names)
      {
        if (name.startsWith(prefix)) return image;
      }
    }
    return images[0];
  }

  public static function clearCache():Void
  {
    atlasCache.clear();
  }

  static function hasAnimation(animations:Array<Dynamic>, name:String):Bool
  {
    for (anim in animations)
    {
      if (Reflect.field(anim, 'name') == name) return true;
    }
    return false;
  }

  public static function stage(id:String, raw:Dynamic):Null<String>
  {
    if (raw == null) return null;
    final bf:Array<Float> = floats(Reflect.field(raw, 'boyfriend'), [770, 100]);
    final gf:Array<Float> = floats(Reflect.field(raw, 'girlfriend'), [400, 130]);
    final dad:Array<Float> = floats(Reflect.field(raw, 'opponent'), [100, 100]);
    final camBf:Array<Float> = floats(Reflect.field(raw, 'camera_boyfriend'), [0, 0]);
    final camGf:Array<Float> = floats(Reflect.field(raw, 'camera_girlfriend'), [0, 0]);
    final camDad:Array<Float> = floats(Reflect.field(raw, 'camera_opponent'), [0, 0]);
    final hideGf:Bool = Reflect.field(raw, 'hide_girlfriend') == true;

    final props:Array<Dynamic> = [];
    final objects:Dynamic = Reflect.field(raw, 'objects');
    final objectCount:Int = Std.isOfType(objects, Array) ? (objects : Array<Dynamic>).length : 0;
    var gfIndex:Int = (objectCount + 1) * 10;
    var dadIndex:Int = (objectCount + 2) * 10;
    var bfIndex:Int = (objectCount + 3) * 10;
    if (Std.isOfType(objects, Array))
    {
      var order:Int = 0;
      for (object in (objects : Array<Dynamic>))
      {
        order += 10;
        if (object == null) continue;
        final type:String = PsychChartConverter.stringField(object, 'type', 'sprite');
        switch (type)
        {
          case 'gf' | 'girlfriend' | 'gfGroup':
            gfIndex = order;
            continue;
          case 'dad' | 'opponent' | 'dadGroup':
            dadIndex = order;
            continue;
          case 'boyfriend' | 'bf' | 'boyfriendGroup':
            bfIndex = order;
            continue;
          case 'sprite' | 'square' | 'animatedSprite':
          default:
            continue;
        }
        final prop:Null<Dynamic> = stageProp(object, type, order, props.length);
        if (prop != null) props.push(prop);
      }
    }

    final result:Dynamic = {
      version: '1.0.2',
      name: id,
      cameraZoom: toFloat(Reflect.field(raw, 'defaultZoom'), 0.9),
      psychPositions: true,
      props: props,
      characters: {
        bf: stageCharacter(bf, camBf, bfIndex, 1, 1),
        gf: stageCharacter(gf, camGf, gfIndex, hideGf ? 0 : 1, 0.95),
        dad: stageCharacter(dad, camDad, dadIndex, 1, 1)
      }
    };
    final cameraSpeed:Null<Float> = Reflect.field(raw, 'camera_speed') != null ? toFloat(Reflect.field(raw, 'camera_speed'), 1) : null;
    if (cameraSpeed != null && cameraSpeed > 0 && cameraSpeed != 1) Reflect.setField(result, 'cameraSpeed', cameraSpeed);
    final directory:String = PsychChartConverter.stringField(raw, 'directory', '');
    if (directory.length > 0) Reflect.setField(result, 'directory', directory);
    return Json.stringify(result, null, '  ');
  }

  public static function isPixelStage(raw:Dynamic):Bool
  {
    if (raw == null) return false;
    final ui:String = PsychChartConverter.stringField(raw, 'stageUI', '').trim();
    if (ui.length > 0) return ui == 'pixel' || ui.endsWith('-pixel');
    return Reflect.field(raw, 'isPixelStage') == true;
  }

  static function stageCharacter(position:Array<Float>, camera:Array<Float>, zIndex:Int, alpha:Float, scroll:Float):Dynamic
  {
    return {
      zIndex: zIndex,
      position: position,
      cameraOffsets: camera,
      scale: 1,
      scroll: [scroll, scroll],
      alpha: alpha,
      angle: 0
    };
  }

  static function stageProp(object:Dynamic, type:String, zIndex:Int, index:Int):Null<Dynamic>
  {
    final name:String = PsychChartConverter.stringField(object, 'name', 'prop$index');
    final scale:Array<Float> = floats(Reflect.field(object, 'scale'), [1, 1]);
    final scroll:Array<Float> = floats(Reflect.field(object, 'scroll'), [1, 1]);
    final color:String = normalizeColor(PsychChartConverter.stringField(object, 'color', '#FFFFFF'));
    final prop:Dynamic = {
      name: name,
      position: [toFloat(Reflect.field(object, 'x'), 0), toFloat(Reflect.field(object, 'y'), 0)],
      zIndex: zIndex,
      scale: scale,
      scroll: scroll,
      alpha: toFloat(Reflect.field(object, 'alpha'), 1),
      angle: toFloat(Reflect.field(object, 'angle'), 0),
      flipX: Reflect.field(object, 'flipX') == true,
      flipY: Reflect.field(object, 'flipY') == true,
      isPixel: Reflect.field(object, 'antialiasing') == false,
      danceEvery: 0,
      animations: [],
      color: color
    };
    final blend:String = PsychChartConverter.stringField(object, 'blend', '');
    if (blend.length > 0) Reflect.setField(prop, 'blend', blend.toLowerCase());
    final filters:Dynamic = Reflect.field(object, 'filters');
    if (filters != null)
    {
      final value:Int = Std.int(toFloat(filters, 0));
      if (value != 0) Reflect.setField(prop, 'filters', value);
    }

    switch (type)
    {
      case 'square':
        Reflect.setField(prop, 'assetPath', color);
        Reflect.setField(prop, 'scale', [Math.max(1, scale[0]), Math.max(1, scale[1])]);
        Reflect.setField(prop, 'color', '#FFFFFF');
      case 'animatedSprite':
        Reflect.setField(prop, 'assetPath', PsychChartConverter.stringField(object, 'image', name));
        Reflect.setField(prop, 'animType', 'sparrow');
        final animations:Array<Dynamic> = [];
        final scaleX:Float = scale[0] == 0 ? 1 : scale[0];
        final scaleY:Float = scale[1] == 0 ? 1 : scale[1];
        final rawAnimations:Dynamic = Reflect.field(object, 'animations');
        if (Std.isOfType(rawAnimations, Array))
        {
          for (anim in (rawAnimations : Array<Dynamic>))
          {
            if (anim == null) continue;
            final animOffsets:Array<Float> = floats(Reflect.field(anim, 'offsets'), [0, 0]);
            final entry:Dynamic = {
              name: PsychChartConverter.stringField(anim, 'anim', 'idle'),
              prefix: PsychChartConverter.stringField(anim, 'name', 'idle'),
              frameRate: Std.int(toFloat(Reflect.field(anim, 'fps'), 24)),
              looped: Reflect.field(anim, 'loop') == true,
              offsets: [animOffsets[0] / scaleX, animOffsets[1] / scaleY]
            };
            final indices:Dynamic = Reflect.field(anim, 'indices');
            if (Std.isOfType(indices, Array) && (indices : Array<Dynamic>).length > 0)
            {
              Reflect.setField(entry, 'frameIndices', [for (i in (indices : Array<Dynamic>)) Std.int(toFloat(i, 0))]);
            }
            animations.push(entry);
          }
        }
        Reflect.setField(prop, 'animations', animations);
        final first:String = PsychChartConverter.stringField(object, 'firstAnimation', '');
        if (first.length > 0) Reflect.setField(prop, 'startingAnimation', first);
        else if (animations.length > 0) Reflect.setField(prop, 'startingAnimation', Reflect.field(animations[0], 'name'));
      default:
        Reflect.setField(prop, 'assetPath', PsychChartConverter.stringField(object, 'image', name));
    }
    return prop;
  }

  static final MENU_CHARACTERS:Map<String, {asset:String, offsets:Array<Float>}> = [
    'dad' => {asset: 'dad', offsets: [100, 60]},
    'bf' => {asset: 'bf', offsets: [150, 80]},
    'gf' => {asset: 'gf', offsets: [200, 80]},
    'spooky' => {asset: 'spooky', offsets: [170, 110]},
    'pico' => {asset: 'pico', offsets: [150, 100]},
    'mom' => {asset: 'mom', offsets: [170, 60]},
    'parents-christmas' => {asset: 'parents-xmas', offsets: [100, 60]},
    'senpai' => {asset: 'senpai', offsets: [150, 100]},
    'tankman' => {asset: 'tankman', offsets: [170, 80]},
    'darnell' => {asset: 'darnell', offsets: [150, 80]},
    'nene' => {asset: 'nene', offsets: [170, 80]}
  ];

  static function menuCharacter(id:String, index:Int, ?read:String->Dynamic):Dynamic
  {
    final raw:Dynamic = id.length == 0 || read == null ? null : read(id);
    if (raw != null)
    {
      final position:Array<Float> = floats(Reflect.field(raw, 'position'), [0, 0]);
      final idle:String = PsychChartConverter.stringField(raw, 'idle_anim', 'idle');
      final confirm:String = PsychChartConverter.stringField(raw, 'confirm_anim', '');
      final animations:Array<Dynamic> = [{name: 'idle', prefix: idle, frameRate: 24, looped: true}];
      if (confirm.length > 0 && confirm != idle) animations.push({name: 'confirm', prefix: confirm, frameRate: 24});
      return {
        assetPath: 'menucharacters/' + PsychChartConverter.stringField(raw, 'image', id),
        scale: toFloat(Reflect.field(raw, 'scale'), 1),
        offsets: [170 - position[0], 70 - position[1]],
        flipX: Reflect.field(raw, 'flipX') == true,
        isPixel: Reflect.field(raw, 'antialiasing') == false,
        animations: animations
      };
    }
    final known = MENU_CHARACTERS.get(id);
    if (known == null) return {assetPath: 'ui/story-mode/props/bf', alpha: 0, animations: []};
    final base:String = 'ui/story-mode/props/${known.asset}';
    if (id == 'gf')
    {
      return {
        assetPath: base,
        offsets: known.offsets,
        animations: [
          {name: 'danceLeft', prefix: 'idle0', frameIndices: [30].concat([for (i in 0...15) i])},
          {name: 'danceRight', prefix: 'idle0', frameIndices: [for (i in 15...30) i]}
        ]
      };
    }
    return {
      assetPath: base,
      offsets: known.offsets,
      animations: [{name: 'idle', prefix: 'idle0', frameRate: 24}, {name: 'confirm', prefix: 'confirm0', frameRate: 24}]
    };
  }

  static function normalizeColor(value:String):String
  {
    var text:String = value.trim();
    if (text.startsWith('0x') || text.startsWith('0X')) text = '#' + text.substr(2);
    if (!text.startsWith('#')) text = '#' + text;
    if (text.length == 9) text = '#' + text.substr(3);
    return text.toUpperCase();
  }

  public static function level(id:String, raw:Dynamic, ?readCharacter:String->Dynamic):Null<String>
  {
    if (raw == null) return null;
    final songs:Array<String> = [];
    final rawSongs:Dynamic = Reflect.field(raw, 'songs');
    if (Std.isOfType(rawSongs, Array))
    {
      for (entry in (rawSongs : Array<Dynamic>))
      {
        final name:String = Std.isOfType(entry, Array) ? Std.string((entry : Array<Dynamic>)[0]) : Std.string(entry);
        if (name.length > 0 && name != 'null') songs.push(formatSongPath(name));
      }
    }
    if (songs.length == 0) return null;

    final background:String = PsychChartConverter.stringField(raw, 'weekBackground', '');
    final result:Dynamic = {
      version: '1.0.3',
      name: PsychChartConverter.stringField(raw, 'storyName', PsychChartConverter.stringField(raw, 'weekName', id)),
      titleAsset: 'storymenu/$id',
      props: [],
      visible: Reflect.field(raw, 'hideStoryMode') != true,
      freeplay: Reflect.field(raw, 'hideFreeplay') != true,
      songs: songs,
      background: background.length > 0 ? 'menubackgrounds/menu_$background' : '#F9CF51'
    };
    final before:String = PsychChartConverter.stringField(raw, 'weekBefore', '').trim();
    if (before.length > 0 && Reflect.field(raw, 'startUnlocked') == false)
    {
      Reflect.setField(result, 'unlockAfter', before);
      if (Reflect.field(raw, 'hiddenUntilUnlocked') == true) Reflect.setField(result, 'hiddenUntilUnlocked', true);
    }
    final characters:Dynamic = Reflect.field(raw, 'weekCharacters');
    if (Std.isOfType(characters, Array))
      Reflect.setField(result, 'props', [for (i in 0...3) menuCharacter(Std.string((characters : Array<Dynamic>)[i] ?? ''), i, readCharacter)]);
    return Json.stringify(result, null, '  ');
  }

  public static function isPsychOwner(modId:Null<String>):Bool
  {
    #if sys
    return modId != null && PsychModConverter.mods.exists(modId);
    #else
    return false;
    #end
  }

  public static function runsGlobally(pack:Dynamic):Bool
  {
    return pack != null && (Reflect.field(pack, 'runsGlobally') == true || Reflect.field(pack, 'isGlobal') == true);
  }

  static final PATH_DASHES:EReg = ~/[~&\\;:<>#\s]/g;

  static final PATH_HIDDEN:EReg = ~/[.,'"%?!]/g;

  public static function formatSongPath(name:String):String
  {
    return PATH_HIDDEN.replace(PATH_DASHES.replace(name.trim(), '-'), '').toLowerCase();
  }

  public static function floats(value:Dynamic, fallback:Array<Float>):Array<Float>
  {
    if (!Std.isOfType(value, Array)) return fallback.copy();
    final list:Array<Dynamic> = value;
    final result:Array<Float> = [];
    for (i in 0...fallback.length) result.push(i < list.length ? toFloat(list[i], fallback[i]) : fallback[i]);
    return result;
  }
}
