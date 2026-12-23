package funkin.graphics.texture;

import flixel.graphics.FlxGraphic;
import funkin.assets.cache.FunkinBitmapFrontend;
import haxe.io.Path;
import lime.app.Future;
import lime.graphics.Image;
import lime.system.MemoryMonitor;
import lime.system.MemoryPressure;
import lime.utils.Assets as LimeAssets;
import openfl.display.BitmapData;
import openfl.utils.TextureFit;

class AdaptiveSprites
{
  public static var minPixels:Int = 512 * 512;

  public static final STEPS:Array<Float> = [0.25, 0.375, 0.5, 0.625, 0.75];

  public static var mode(default, null):AdaptiveMode = HIGH;

  public static var memoryLevel(default, null):Int = 0;

  public static var adjusted(default, null):Int = 0;

  static inline final CHECK_INTERVAL:Float = 0.5;
  static inline final SETTLE_TIME:Float = 4;
  static inline final COOLDOWN:Float = 20;
  static inline final BLUR_LIMIT:Float = 1.05;
  static inline final BLUR_LIMIT_PLAYING:Float = 1.3;
  static inline final EXPECTED_ZOOM:Float = 1.2;
  static inline final MAX_REMEMBERED:Int = 1500;
  static inline final MIN_SAMPLES:Int = 8;
  static inline final UNKNOWN_PIXELS:Int = 1024 * 1024;
  static inline final MAX_SAMPLES:Int = 1200;
  static inline final SIZES:Int = 32;
  static inline final SIZES_PER_OCTAVE:Int = 4;
  static inline final SMALLEST_SIZE:Int = 20;
  static inline final FILE:String = 'adaptive-sprites.json';

  static final remembered:Map<String, SpriteUse> = [];
  static final session:Map<String, SpriteUse> = [];
  static final kept:Array<String> = [];
  static final expected:Map<String, Float> = [];
  static final ceilings:Map<String, Float> = [];
  static final floors:Map<String, Float> = [];
  static final changedAt:Map<String, Float> = [];

  #if target.threaded
  static final lock:sys.thread.Mutex = new sys.thread.Mutex();
  #end

  static var started:Bool = false;
  static var dirty:Bool = false;
  static var timer:Float = 0;
  static var screenScale:Float = 1;
  static var busy:Bool = false;
  static var songLevel:Int = 0;
  static var songPeak:Int = -1;

  public static function init():Void
  {
    if (started) return;
    started = true;
    load();
    refreshScreen();
    TextureFit.detailOf = detailOf;
    FlxG.signals.gameResized.add((_, _) -> refreshScreen());
    FlxG.signals.postUpdate.add(update);
    FlxG.signals.preStateSwitch.add(measure);
    FlxG.signals.postStateSwitch.add(onStateSwitched);
    FlxG.signals.focusLost.add(save);
    lime.app.Application.current?.onExit.add(_ -> save());
    setMode(Preferences.spriteQuality);
  }

  public static function setMode(value:AdaptiveMode):Void
  {
    mode = value;
    FlxGraphic.trackDrawnScale = value != HIGH;
    changedAt.clear();
    refreshMemory();
  }

  public static function keep(path:String):Void
  {
    if (path == null || path.length == 0) return;
    acquire();
    if (!kept.contains(path)) kept.push(path);
    release();
  }

  public static function unkeep(path:String):Void
  {
    acquire();
    kept.remove(path);
    release();
  }

  public static function expect(id:String, scale:Float, zoom:Float = 1):Void
  {
    final view:Float = Math.abs(scale) * zoom;
    if (id == null || !Math.isFinite(view) || view <= 0) return;
    acquire();
    final previous:Null<Float> = expected.get(id);
    if (previous == null || previous < view) expected.set(id, view);
    release();
  }

  public static function detailOf(id:String, image:Image, width:Int, height:Int):Float
  {
    if (mode == HIGH || width * height < minPixels) return 1;
    acquire();
    final view:Float = isKept(id) ? 0 : viewOf(id, width, height);
    release();
    return view > 0 ? safeStep(id, image, width, stepFor(view)) : 1;
  }

  public static function report():String
  {
    var shrunk:Int = 0;
    var saved:Float = 0;
    for (graphic in FlxG.bitmap.graphics())
    {
      if (graphic == null || graphic.bitmap == null || !graphic.downscaled) continue;
      shrunk++;
      saved += (graphic.width * graphic.height - graphic.bitmap.width * graphic.bitmap.height) * 4.0;
    }
    var known:Int = 0;
    for (_ in remembered.keys()) known++;
    return 'adaptive sprites: $mode, memory level $memoryLevel, ${openfl.display.RenderStats.formatBytes(TextureBudget.used())} of ${openfl.display.RenderStats.formatBytes(budget())}'
      + ' | smaller images: $shrunk (saving ${openfl.display.RenderStats.formatBytes(saved)}) | changed after loading: $adjusted | images known: $known';
  }

  public static function forget():Void
  {
    acquire();
    remembered.clear();
    session.clear();
    expected.clear();
    ceilings.clear();
    floors.clear();
    release();
    dirty = true;
    save();
  }

  static function viewOf(id:String, width:Int, height:Int):Float
  {
    final now:Null<SpriteUse> = session.get(id);
    final before:Null<SpriteUse> = remembered.get(id);
    var view:Float = 0;
    if (before != null && before.width == width && before.height == height)
    {
      if (before.fixed) return 0;
      view = usualSize(before);
    }
    if (now != null && now.width == width && now.height == height)
    {
      if (now.fixed) return 0;
      if (now.samples >= MIN_SAMPLES) view = Math.max(view, usualSize(now));
    }
    if (view > 0) return view;
    final guess:Float = expected.get(id) ?? 0;
    if (mode != LOW && memoryLevel < 2) return guess * EXPECTED_ZOOM;
    if (guess > 0) return guess;
    return width * height >= UNKNOWN_PIXELS || memoryLevel >= 2 ? 1 : 0;
  }

  static function usualSize(use:SpriteUse):Float
  {
    final ignored:Float = use.samples * (mode == LOW ? 0.15 : 0.06);
    var above:Int = 0;
    var index:Int = SIZES - 1;
    while (index > 0)
    {
      above += use.sizes[index];
      if (above > ignored) break;
      index--;
    }
    return Math.pow(2, (index + 1 - SMALLEST_SIZE) / SIZES_PER_OCTAVE);
  }

  static function sizeIndex(view:Float):Int
  {
    final index:Int = Math.ceil(Math.log(view) / Math.log(2) * SIZES_PER_OCTAVE - 0.05) - 1 + SMALLEST_SIZE;
    return index < 0 ? 0 : (index >= SIZES ? SIZES - 1 : index);
  }

  static function isKept(id:String):Bool
  {
    for (path in kept)
      if (id.indexOf(path) >= 0) return true;
    return false;
  }

  static function sharpness():Float
  {
    return switch (mode)
    {
      case LOW: memoryLevel >= 2 ? 0.5 : (memoryLevel == 1 ? 0.65 : 0.75);
      case BALANCED: memoryLevel >= 2 ? 0.7 : (memoryLevel == 1 ? 0.85 : 1);
      default: 1;
    }
  }

  static function neededDetail(view:Float):Float
  {
    final memoryFirst:Bool = mode == LOW || memoryLevel >= 2;
    return view * (memoryFirst && screenScale > 1 ? 1 : screenScale) * sharpness();
  }

  static function stepFor(view:Float):Float
  {
    if (mode == HIGH) return 1;
    final needed:Float = neededDetail(view);
    for (step in STEPS)
    {
      if (needed > step * 1.01) continue;
      if (mode == BALANCED && memoryLevel == 0 && step > 0.5) return 1;
      return step;
    }
    return 1;
  }

  static function safeStep(id:String, image:Image, width:Int, step:Float):Float
  {
    if (step >= 1 || image.width != width || image.data == null) return step;
    final frames:Array<Int> = framesOf(id);
    if (frames.length <= 4) return step;
    if (hasRoomAroundFrames(image, frames, Math.ceil(1 / step))) return step;
    final safe:Float = step < 0.5 && hasRoomAroundFrames(image, frames, 2) ? 0.5 : 1;
    acquire();
    floors.set(id, safe);
    release();
    return safe;
  }

  static function framesOf(id:String):Array<Int>
  {
    final frames:Array<Int> = [];
    final xml:String = Path.withExtension(id, 'xml');
    if (LimeAssets.exists(xml, TEXT))
    {
      final text:String = LimeAssets.getText(xml) ?? '';
      var at:Int = text.indexOf('<SubTexture');
      while (at >= 0)
      {
        final end:Int = text.indexOf('>', at);
        if (end < 0) break;
        final tag:String = text.substring(at, end);
        for (name in [' x="', ' y="', ' width="', ' height="'])
        {
          final start:Int = tag.indexOf(name);
          frames.push(start < 0 ? 0 : (Std.parseInt(tag.substring(start + name.length, tag.indexOf('"', start + name.length))) ?? 0));
        }
        at = text.indexOf('<SubTexture', end);
      }
      return frames;
    }
    final json:String = Path.withExtension(id, 'json');
    if (LimeAssets.exists(json, TEXT))
    {
      final text:String = LimeAssets.getText(json) ?? '';
      final rect:EReg = ~/"x"\s*:\s*(\d+)\s*,\s*"y"\s*:\s*(\d+)\s*,\s*"w"\s*:\s*(\d+)\s*,\s*"h"\s*:\s*(\d+)/;
      var at:Int = 0;
      while (rect.matchSub(text, at))
      {
        for (group in 1...5) frames.push(Std.parseInt(rect.matched(group)) ?? 0);
        at = rect.matchedPos().pos + rect.matchedPos().len;
      }
    }
    return frames;
  }

  static function hasRoomAroundFrames(image:Image, frames:Array<Int>, room:Int):Bool
  {
    final count:Int = Std.int(frames.length / 4);
    var checked:Int = 0;
    var crowded:Int = 0;
    var last:Int = -1;
    for (index in 0...count)
    {
      final x:Int = frames[index * 4];
      final y:Int = frames[index * 4 + 1];
      final width:Int = frames[index * 4 + 2];
      final height:Int = frames[index * 4 + 3];
      if (width <= 0 || height <= 0 || y * image.width + x == last) continue;
      last = y * image.width + x;
      checked++;
      var filled:Int = 0;
      for (distance in 1...room + 1)
      {
        filled += filledPixels(image, x, y - distance, width, 1);
        filled += filledPixels(image, x, y + height + distance - 1, width, 1);
        filled += filledPixels(image, x - distance, y, 1, height);
        filled += filledPixels(image, x + width + distance - 1, y, 1, height);
      }
      if (filled > (width + height) * 2 * room * 0.01) crowded++;
    }
    return crowded <= checked * 0.04;
  }

  static function filledPixels(image:Image, x:Int, y:Int, width:Int, height:Int):Int
  {
    final right:Int = Std.int(Math.min(image.width, x + width));
    final bottom:Int = Std.int(Math.min(image.height, y + height));
    final data = image.data;
    final stride:Int = image.buffer.width;
    var filled:Int = 0;
    var row:Int = y < 0 ? 0 : y;
    if (x < 0 && width == 1 || y < 0 && height == 1) return 0;
    while (row < bottom)
    {
      var column:Int = x < 0 ? 0 : x;
      while (column < right)
      {
        if (data[((image.offsetY + row) * stride + image.offsetX + column) * 4 + 3] > 40) filled++;
        column++;
      }
      row++;
    }
    return filled;
  }

  static function refreshScreen():Void
  {
    if (FlxG.scaleMode == null) return;
    final scale:Float = Math.max(FlxG.scaleMode.scale.x, FlxG.scaleMode.scale.y);
    if (!Math.isFinite(scale) || scale <= 0 || scale == screenScale) return;
    measure();
    for (graphic in FlxG.bitmap.graphics()) graphic?.resetDrawnScale();
    screenScale = scale;
  }

  static function budget():Float
  {
    if (TextureFit.memoryBudget > 0) return TextureFit.memoryBudget;
    return MemoryMonitor.total * 0.2;
  }

  static function refreshMemory():Void
  {
    final limit:Float = budget();
    final used:Float = TextureBudget.used();
    var original:Float = used;
    for (graphic in FlxG.bitmap.graphics())
    {
      if (graphic?.bitmap == null || !graphic.downscaled) continue;
      original += (graphic.width * graphic.height - graphic.bitmap.width * graphic.bitmap.height) * 4.0;
    }
    var level:Int = 0;
    if (limit > 0) level = original > limit || used > limit * 0.8 ? 2 : (original > limit * 0.5 ? 1 : 0);
    if (funkin.graphics.quality.GraphicsQuality.emergency || (MemoryMonitor.running && MemoryMonitor.pressure >= MemoryPressure.HIGH)) level = 2;

    final inSong:Bool = Std.isOfType(FlxG.state, funkin.play.PlayState);
    if (inSong && level > songPeak) songPeak = level;
    memoryLevel = songLevel > level && (inSong || isLoading()) ? songLevel : level;
  }

  static function isLoading():Bool
  {
    var state:Null<flixel.FlxState> = FlxG.state;
    while (state != null)
    {
      if (Std.isOfType(state, funkin.ui.transition.loading.LoadingState)) return true;
      state = state.subState;
    }
    return false;
  }

  static function onStateSwitched():Void
  {
    if (songPeak >= 0 && !Std.isOfType(FlxG.state, funkin.play.PlayState))
    {
      if (songLevel != songPeak) dirty = true;
      songLevel = songPeak;
      songPeak = -1;
    }
    save();
  }

  static function update():Void
  {
    timer += FlxG.elapsed;
    if (timer < CHECK_INTERVAL) return;
    timer = 0;
    refreshMemory();
    if (mode != HIGH) measure();
    if (!busy) adjust();
  }

  static function measure():Void
  {
    if (mode == HIGH) return;
    final now:Float = haxe.Timer.stamp();
    acquire();
    for (graphic in FlxG.bitmap.graphics())
    {
      if (!canAdapt(graphic) || graphic.drawnCount == 0) continue;
      final view:Float = graphic.drawnScale / screenScale;
      var use:Null<SpriteUse> = session.get(graphic.key);
      if (use == null || use.width != graphic.width || use.height != graphic.height)
      {
        use = createUse(graphic.width, graphic.height);
        use.since = now;
        session.set(graphic.key, use);
      }
      graphic.resetDrawnScale();
      if (view <= 0) continue;
      use.sizes[sizeIndex(view)]++;
      use.samples++;
      use.fixed = graphic.drawnAsMesh || (graphic.drawnPixelated && Preferences.antialiasing);
      dirty = true;
    }
    release();
  }

  static function canAdapt(graphic:Null<FlxGraphic>):Bool
  {
    if (graphic == null || graphic.isDestroyed || graphic.key == null || graphic.width * graphic.height < minPixels) return false;
    final bitmap:Null<BitmapData> = graphic.bitmap;
    if (bitmap == null || bitmap.readable) return false;
    return switch (Path.extension(graphic.key).toLowerCase())
    {
      case 'png' | 'jpg' | 'jpeg' | 'bmp' | 'tga' | 'qoi': !isCompressed(bitmap);
      default: false;
    }
  }

  static function isCompressed(bitmap:BitmapData):Bool
  {
    @:privateAccess final texture = bitmap.__texture;
    return texture != null && !Std.isOfType(texture, openfl.display3D.textures.RectangleTexture);
  }

  static function isPlaying():Bool
  {
    final game:Null<funkin.play.PlayState> = funkin.play.PlayState.instance;
    return game != null && FlxG.state == game && !@:privateAccess game.isGamePaused;
  }

  static function adjust():Void
  {
    final playing:Bool = isPlaying();
    final now:Float = haxe.Timer.stamp();
    var best:Null<FlxGraphic> = null;
    var bestStep:Float = 1;
    var bestScore:Float = 0;

    for (graphic in FlxG.bitmap.graphics())
    {
      if (!canAdapt(graphic)) continue;
      final key:String = graphic.key;
      final current:Float = graphic.textureScaleX;
      if (mode == HIGH && current >= 1) continue;
      if (now - (changedAt.get(key) ?? -COOLDOWN) < COOLDOWN) continue;

      acquire();
      final use:Null<SpriteUse> = session.get(key);
      final before:Null<SpriteUse> = remembered.get(key);
      final seen:Bool = use != null ? use.samples >= MIN_SAMPLES
        && now - use.since >= SETTLE_TIME : before != null && before.samples >= MIN_SAMPLES;
      final view:Float = isKept(key) || graphic.drawnAsMesh ? 0 : viewOf(key, graphic.width, graphic.height);
      final floor:Float = floors.get(key) ?? 0;
      release();

      var step:Float = view > 0 ? Math.max(floor, stepFor(view)) : 1;
      final limit:Int = TextureFit.limitFor(graphic.width, graphic.height);
      if (limit > 0) step = Math.min(step, limit / Math.max(graphic.width, graphic.height));
      final ceiling:Null<Float> = ceilings.get(key);
      if (ceiling != null) step = Math.min(step, ceiling);

      if (step > current + 0.01)
      {
        final blur:Float = view > 0 && floor <= current ? neededDetail(view) / current : 1 / current;
        if (mode != HIGH && blur < (playing ? BLUR_LIMIT_PLAYING : BLUR_LIMIT)) continue;
        if (playing && mode == HIGH) continue;
        final score:Float = 1e12 * blur;
        if (score > bestScore)
        {
          best = graphic;
          bestStep = step;
          bestScore = score;
        }
      }
      else if (step < current - 0.01)
      {
        if (!seen || (playing && memoryLevel < 2)) continue;
        final score:Float = graphic.width * graphic.height * (current * current - step * step);
        if (score > bestScore)
        {
          best = graphic;
          bestStep = step;
          bestScore = score;
        }
      }
    }

    if (best != null) reload(best, bestStep);
  }

  static function reload(graphic:FlxGraphic, step:Float):Void
  {
    final key:String = graphic.key;
    final width:Int = graphic.width;
    final height:Int = graphic.height;
    changedAt.set(key, haxe.Timer.stamp());
    if (!LimeAssets.exists(key, IMAGE) || !MemoryMonitor.canAllocate(width * height * 8.0, 0.05)) return;

    busy = true;
    final work:Void->Null<BitmapData> = () ->
    {
      final image:Null<Image> = LimeAssets.getImage(key, false);
      if (image == null) return null;
      final fitted:Image = TextureFit.fitImage(image, key, safeStep(key, image, width, step) * width / image.width);
      final result:Null<BitmapData> = BitmapData.fromImage(fitted, true, true);
      if (result != null && (result.width != width || result.height != height))
      {
        result.sourceWidth = width;
        result.sourceHeight = height;
      }
      return result;
    };
    final done:Null<BitmapData>->Void = (result) ->
    {
      busy = false;
      if (result == null) return;
      if (graphic.isDestroyed || FunkinBitmapFrontend.instance.stagedFlxGraphic.get(key, false) != graphic)
      {
        result.dispose();
        return;
      }
      final before:Float = graphic.textureScaleX;
      final after:Float = result.width / width;
      if (step > before && after <= before + 0.01) ceilings.set(key, before);
      if (Math.abs(after - before) < 0.01 || !graphic.replaceResolution(result))
      {
        result.dispose();
        return;
      }
      adjusted++;
    };

    #if target.threaded
    final future:Future<Null<BitmapData>> = Future.ofWork(work);
    future.onComplete(done);
    future.onError((_) -> busy = false);
    #else
    done(work());
    #end
  }

  static function createUse(width:Int, height:Int):SpriteUse
  {
    return {
      width: width,
      height: height,
      sizes: [for (_ in 0...SIZES) 0],
      samples: 0,
      fixed: false,
      day: today(),
      since: 0
    };
  }

  static inline function today():Int
  {
    return Std.int(Date.now().getTime() / 86400000);
  }

  static function load():Void
  {
    #if sys
    try
    {
      final path:Null<String> = file();
      if (path == null || !sys.FileSystem.exists(path)) return;
      final data:Dynamic = haxe.Json.parse(sys.io.File.getContent(path));
      if (data == null || data.version != 2 || data.images == null) return;
      if (Std.isOfType(data.songLevel, Int)) songLevel = data.songLevel;
      for (key in Reflect.fields(data.images))
      {
        final entry:Null<Array<Int>> = Reflect.field(data.images, key);
        if (entry == null || entry.length < 4) continue;
        final use:SpriteUse = createUse(entry[0], entry[1]);
        use.fixed = entry[2] > 0;
        use.day = entry[3];
        var at:Int = 4;
        while (at + 1 < entry.length)
        {
          if (entry[at] >= 0 && entry[at] < SIZES)
          {
            use.sizes[entry[at]] = entry[at + 1];
            use.samples += entry[at + 1];
          }
          at += 2;
        }
        if (use.samples > 0) remembered.set(key, use);
      }
    }
    catch (e:Dynamic)
    {
      FlxG.log.warn('Could not read $FILE: $e');
    }
    #end
  }

  static function save():Void
  {
    if (!dirty) return;
    dirty = false;
    acquire();
    for (key => use in session)
    {
      if (use.samples == 0) continue;
      final before:Null<SpriteUse> = remembered.get(key);
      if (before != null && before.width == use.width && before.height == use.height) blend(use, before);
      remembered.set(key, use);
    }
    session.clear();
    final keys:Array<String> = [for (key in remembered.keys()) key];
    if (keys.length > MAX_REMEMBERED)
    {
      keys.sort((a, b) -> remembered.get(b).day - remembered.get(a).day);
      for (key in keys.splice(MAX_REMEMBERED, keys.length - MAX_REMEMBERED)) remembered.remove(key);
    }
    final images:Dynamic = {};
    for (key in keys)
    {
      final use:SpriteUse = remembered.get(key);
      final entry:Array<Int> = [use.width, use.height, use.fixed ? 1 : 0, use.day];
      for (index in 0...SIZES)
      {
        if (use.sizes[index] == 0) continue;
        entry.push(index);
        entry.push(use.sizes[index]);
      }
      Reflect.setField(images, key, entry);
    }
    release();
    #if sys
    try
    {
      final path:Null<String> = file();
      if (path != null) sys.io.File.saveContent(path, haxe.Json.stringify({version: 2, songLevel: songLevel, images: images}));
    }
    catch (e:Dynamic)
    {
      FlxG.log.warn('Could not write $FILE: $e');
    }
    #end
  }

  static function blend(use:SpriteUse, before:SpriteUse):Void
  {
    final weight:Float = Math.min(1, Math.max(0, MAX_SAMPLES - use.samples) / before.samples);
    use.samples = 0;
    for (index in 0...SIZES)
    {
      use.sizes[index] += Math.round(before.sizes[index] * weight);
      use.samples += use.sizes[index];
    }
  }

  static function file():Null<String>
  {
    final dir:Null<String> = lime.system.System.applicationStorageDirectory;
    return dir == null || dir.length == 0 ? null : Path.join([dir, FILE]);
  }

  static inline function acquire():Void
  {
    #if target.threaded lock.acquire(); #end
  }

  static inline function release():Void
  {
    #if target.threaded lock.release(); #end
  }
}

enum abstract AdaptiveMode(String) from String to String
{
  var HIGH = 'high';
  var BALANCED = 'balanced';
  var LOW = 'low';
}

typedef SpriteUse =
{
  var width:Int;
  var height:Int;
  var sizes:Array<Int>;
  var samples:Int;
  var fixed:Bool;
  var day:Int;
  var since:Float;
}
