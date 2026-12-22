package funkin.modding.easy;

import polymod.format.JsonMerge;

using StringTools;

typedef EasyAnimation =
{
  var name:String;
  var prefix:String;
  @:optional var looped:Bool;
}

typedef EasyLayer =
{
  var name:String;
  var path:String;
  var width:Int;
  var height:Int;
  @:optional var prefix:Null<String>;
}

@:nullSafety
class EasyContent
{
  static final DIRECTIONS:Array<String> = ['left', 'down', 'up', 'right'];

  static final EXTRAS:Map<String, String> = [
    'hey' => 'hey',
    'peace' => 'hey',
    'cheer' => 'cheer',
    'scared' => 'scared',
    'shaking' => 'scared',
    'fear' => 'scared',
    'sad' => 'sad',
    'cry' => 'sad',
    'dodge' => 'dodge',
    'attack' => 'attack',
    'shoot' => 'attack',
    'hit' => 'hit',
    'hurt' => 'hit'
  ];

  public static function formatId(name:String):String
  {
    var result:String = ~/[^A-Za-z0-9_.-]+/g.replace(name.trim(), '-');
    result = ~/-{2,}/g.replace(result, '-');
    while (result.startsWith('-') || result.startsWith('.')) result = result.substr(1);
    while (result.endsWith('-') || result.endsWith('.')) result = result.substr(0, result.length - 1);
    return result.toLowerCase();
  }

  public static function formatTitle(name:String):String
  {
    final words:Array<String> = [for (word in ~/[-_\s]+/g.split(name)) if (word.length > 0) word];
    return [for (word in words) word.charAt(0).toUpperCase() + word.substr(1)].join(' ');
  }

  public static function wordsOf(name:String):Array<String>
  {
    final spaced:String = ~/([a-z])([A-Z])/g.replace(name, '$1 $2');
    return [for (word in ~/[^A-Za-z]+/g.split(spaced)) if (word.length > 0) word.toLowerCase()];
  }

  public static function prefixesOf(frames:Array<String>):Array<String>
  {
    final result:Array<String> = [];
    for (frame in frames)
    {
      final prefix:String = ~/[0-9]+(\.png)?$/i.replace(frame, '');
      if (prefix.length > 0 && !result.contains(prefix)) result.push(prefix);
    }
    return result;
  }

  public static function framesOfSparrow(text:String):Array<String>
  {
    final result:Array<String> = [];
    final finder:EReg = ~/<SubTexture[^>]*?\sname\s*=\s*"([^"]*)"/;
    var rest:String = text;
    while (finder.match(rest))
    {
      result.push(finder.matched(1).htmlUnescape());
      rest = finder.matchedRight();
    }
    return result;
  }

  public static function sizeOfSparrow(text:String):{width:Int, height:Int}
  {
    final finder:EReg = ~/<SubTexture[^>]*>/;
    if (!finder.match(text)) return {width: 0, height: 0};
    final tag:String = finder.matched(0);
    final read = (names:Array<String>) ->
    {
      for (name in names)
      {
        final attribute:EReg = new EReg('\\s$name\\s*=\\s*"([0-9]+)', '');
        if (attribute.match(tag)) return Std.parseInt(attribute.matched(1)) ?? 0;
      }
      return 0;
    };
    return {width: read(['frameWidth', 'width']), height: read(['frameHeight', 'height'])};
  }

  public static function labelsOfAnimate(text:String):Array<String>
  {
    final result:Array<String> = [];
    final data:Dynamic = polymod.format.JsonTolerant.tryParse(text);
    final main:Dynamic = Reflect.field(data, 'AN') ?? Reflect.field(data, 'ANIMATION');
    if (main == null) return result;
    final timeline:Dynamic = Reflect.field(main, 'TL') ?? Reflect.field(main, 'TIMELINE');
    if (timeline == null) return result;
    final layers:Null<Array<Dynamic>> = Reflect.field(timeline, 'L') ?? Reflect.field(timeline, 'LAYERS');
    if (layers == null) return result;
    for (layer in layers)
    {
      final frames:Null<Array<Dynamic>> = Reflect.field(layer, 'FR') ?? Reflect.field(layer, 'Frames');
      if (frames == null) continue;
      for (frame in frames)
      {
        final label:Null<String> = Reflect.field(frame, 'N') ?? Reflect.field(frame, 'name');
        if (label != null && label.length > 0 && !result.contains(label)) result.push(label);
      }
    }
    return result;
  }

  public static function detectAnimation(prefix:String):Null<String>
  {
    final words:Array<String> = wordsOf(prefix);
    final has = (options:Array<String>) -> Lambda.exists(words, word -> options.contains(word));

    if (has(['dead', 'death', 'dies', 'die', 'died', 'gameover']))
    {
      if (has(['loop', 'idle'])) return 'deathLoop';
      if (has(['confirm', 'retry', 'end'])) return 'deathConfirm';
      return 'firstDeath';
    }

    var suffix:String = '';
    if (has(['miss', 'misses', 'missed'])) suffix = 'miss';
    else if (has(['hold', 'loop'])) suffix = '-hold';
    if (has(['alt'])) suffix += '-alt';

    var direction:Null<String> = null;
    for (word in words)
    {
      for (option in DIRECTIONS)
        if (word == option || word == 'sing$option' || word == 'note$option') direction = option;
    }

    if (has(['idle'])) return 'idle' + suffix.replace('miss', '');
    if (has(['dance', 'dancing', 'beat', 'bop']))
    {
      if (direction == 'left') return 'danceLeft';
      if (direction == 'right') return 'danceRight';
      return 'idle' + suffix.replace('miss', '');
    }
    if (direction != null) return 'sing' + direction.toUpperCase() + suffix;
    for (word in words)
    {
      final extra:Null<String> = EXTRAS.get(word);
      if (extra != null) return extra;
    }
    return null;
  }

  public static function detectAnimations(prefixes:Array<String>, exact:Bool = false):Array<EasyAnimation>
  {
    final found:Map<String, String> = [];
    final order:Array<String> = [];
    final loose:Array<String> = [];
    for (prefix in prefixes)
    {
      final name:Null<String> = detectAnimation(prefix);
      if (name == null)
      {
        loose.push(prefix);
        continue;
      }
      final other:Null<String> = found.get(name);
      if (other == null) order.push(name);
      if (other == null || prefix.length < other.length) found.set(name, prefix);
    }

    if (!found.exists('idle') && !found.exists('danceLeft') && prefixes.length > 0)
    {
      order.unshift('idle');
      found.set('idle', loose.length > 0 ? loose.shift() ?? prefixes[0] : prefixes[0]);
    }
    for (prefix in loose)
    {
      final name:String = formatId(prefix);
      if (name.length == 0 || found.exists(name)) continue;
      found.set(name, prefix);
      order.push(name);
    }

    final result:Array<EasyAnimation> = [];
    for (name in order)
    {
      final prefix:String = found.get(name) ?? '';
      final shared:Bool = !exact && Lambda.exists(prefixes, other -> other != prefix && other.startsWith(prefix));
      final animation:EasyAnimation = {name: name, prefix: shared ? prefix + '0' : prefix};
      if (name == 'deathLoop' || name.endsWith('-hold')) animation.looped = true;
      result.push(animation);
    }
    return result;
  }

  public static function character(id:String, title:String, animations:Array<EasyAnimation>, animate:Bool, ?options:Dynamic):String
  {
    final data:Dynamic = {
      version: '1.0.0',
      name: title,
      renderType: animate ? 'animateatlas' : 'sparrow',
      assetPath: 'gameplay/characters/$id/$id',
      animations: animations,
      startingAnimation: Lambda.exists(animations, animation -> animation.name == 'danceLeft') ? 'danceLeft' : 'idle'
    };
    return haxe.Json.stringify(options == null ? data : JsonMerge.merge(data, options));
  }

  public static function staticAtlas(image:String, width:Int, height:Int):String
  {
    return '<?xml version="1.0" encoding="utf-8"?>\n<TextureAtlas imagePath="$image">\n'
      + '  <SubTexture name="idle0000" x="0" y="0" width="$width" height="$height"/>\n</TextureAtlas>\n';
  }

  public static final STAGE_CENTER:Float = 660;

  public static final STAGE_FLOOR:Float = 1000;

  public static final STAGE_WIDTH:Float = 2400;

  public static function stage(title:String, layers:Array<EasyLayer>, ?options:Dynamic):String
  {
    final props:Array<Dynamic> = [];
    final back:Array<EasyLayer> = layers.filter(layer -> !isFront(layer.name));
    final front:Array<EasyLayer> = layers.filter(layer -> isFront(layer.name));
    for (i in 0...back.length)
    {
      final depth:Float = back.length <= 1 ? 1 : 0.6 + 0.4 * i / (back.length - 1);
      props.push(stageProp(back[i], 10 + i, back.length <= 1 ? 1 : Math.round(depth * 100) / 100));
    }
    for (i in 0...front.length) props.push(stageProp(front[i], 1000 + i, 1.1));

    final data:Dynamic = {
      version: '1.0.0',
      name: title,
      cameraZoom: 0.9,
      props: props,
      characters: {
        bf: {zIndex: 300, position: [989.5, 885], cameraOffsets: [-100, -100]},
        dad: {zIndex: 200, position: [335, 885], cameraOffsets: [150, -100]},
        gf: {zIndex: 100, position: [751.5, 787], cameraOffsets: [0, 0]}
      }
    };
    return haxe.Json.stringify(options == null ? data : JsonMerge.merge(data, options));
  }

  public static function isFront(name:String):Bool
  {
    return wordsOf(name).contains('front');
  }

  static function stageProp(layer:EasyLayer, zIndex:Int, scroll:Float):Dynamic
  {
    final width:Int = layer.width > 0 ? layer.width : 1280;
    final height:Int = layer.height > 0 ? layer.height : 720;
    final scale:Float = Math.max(1, Math.round(STAGE_WIDTH / width * 100) / 100);
    final prefix:Null<String> = layer.prefix;
    final prop:Dynamic = {
      name: layer.name,
      assetPath: layer.path,
      zIndex: zIndex,
      position: [Math.round(STAGE_CENTER - width * scale / 2), Math.round(STAGE_FLOOR - height * scale)],
      scale: [scale, scale],
      scroll: [scroll, scroll],
      animType: 'sparrow',
      danceEvery: 0,
      animations: []
    };
    if (prefix != null)
    {
      prop.animations = [{name: 'idle', prefix: prefix, looped: true}];
      prop.startingAnimation = 'idle';
    }
    return prop;
  }

  public static function level(id:String, title:String, songs:Array<String>):String
  {
    return haxe.Json.stringify({
      version: '1.0.3',
      name: title,
      titleAsset: 'storymenu/$id',
      props: [],
      visible: false,
      songs: songs,
      background: '#F9CF51'
    });
  }

  public static function songMetadata(text:String, options:Dynamic):String
  {
    if (options == null) return text;
    final data:Dynamic = haxe.Json.parse(text);
    final play:Dynamic = Reflect.field(data, 'playData') ?? {};
    final characters:Dynamic = Reflect.field(play, 'characters') ?? {};
    final copy = (from:String, target:Dynamic, to:String) ->
    {
      final value:Dynamic = Reflect.field(options, from);
      if (value != null) Reflect.setField(target, to, value);
    };
    copy('name', data, 'songName');
    copy('artist', data, 'artist');
    copy('charter', data, 'charter');
    copy('stage', play, 'stage');
    copy('noteStyle', play, 'noteStyle');
    copy('album', play, 'album');
    copy('player', characters, 'player');
    copy('opponent', characters, 'opponent');
    copy('girlfriend', characters, 'girlfriend');
    copy('gf', characters, 'girlfriend');
    Reflect.setField(play, 'characters', characters);
    Reflect.setField(data, 'playData', play);
    return haxe.Json.stringify(data);
  }
}
