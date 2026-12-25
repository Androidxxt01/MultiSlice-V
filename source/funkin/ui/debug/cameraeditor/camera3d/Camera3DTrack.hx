package funkin.ui.debug.cameraeditor.camera3d;

import flixel.tweens.FlxEase;
import funkin.data.song.SongData.SongEventData;
import funkin.play.event.Camera3DSongEvent;
import funkin.play.event.SongEvent;
import funkin.play.stage.Stage3D;

/**
 * One 3D camera of the song: where it is, when it starts moving there and how.
 */
typedef Camera3DKey =
{
  event:SongEventData,
  time:Float,
  duration:Float,
  ease:Null<Float->Float>,
  values:Array<Float>,
  start:Array<Float>,
  isReset:Bool,
  diorama:Bool
}

/**
 * All the 3D cameras of a song, which knows where the camera is at any moment without having to play up to it.
 */
class Camera3DTrack
{
  static inline final REFRESH_SECONDS:Float = 0.25;

  public final keys:Array<Camera3DKey> = [];

  /**
   * Goes up every time the cameras change.
   */
  public var version(default, null):Int = 0;

  var signature:String = '';
  var timer:Float = 0;

  public function new() {}

  /**
   * Makes the next `update` look at the events again.
   */
  public function invalidate():Void
  {
    timer = 0;
  }

  public function update(events:Null<Array<SongEventData>>, conductor:Conductor, elapsed:Float):Void
  {
    timer -= elapsed;
    if (timer > 0) return;
    timer = REFRESH_SECONDS;

    final found:Array<SongEventData> = events == null ? [] : [for (event in events) if (event != null && event.eventKind == Camera3DSongEvent.KIND) event];
    final parts:StringBuf = new StringBuf();
    for (event in found) parts.add('${event.time}${haxe.Json.stringify(event.value)}|');
    parts.add(conductor.stepLengthMs);
    final next:String = parts.toString();
    if (next == signature && sameEvents(found)) return;
    signature = next;
    version++;
    build(found, conductor);
  }

  function sameEvents(found:Array<SongEventData>):Bool
  {
    if (found.length != keys.length) return false;
    for (key in keys) if (!found.contains(key.event)) return false;
    return true;
  }

  function build(found:Array<SongEventData>, conductor:Conductor):Void
  {
    keys.resize(0);
    for (event in found)
    {
      final isReset:Bool = event.getString('mode') == 'reset';
      final ease:String = event.getString('ease') ?? SongEvent.DEFAULT_EASE;
      var easeDir:String = event.getString('easeDir') ?? SongEvent.DEFAULT_EASE_DIR;
      if (SongEvent.EASE_TYPE_DIR_REGEX.match(ease) || ease == 'linear') easeDir = '';
      final steps:Float = event.getFloat('duration') ?? Camera3DSongEvent.DEFAULT_DURATION;
      final still:Bool = isReset || ease == 'INSTANT' || steps <= 0;
      keys.push({
        event: event,
        time: event.getActivationTime(conductor),
        duration: still ? 0 : steps * conductor.stepLengthMs,
        ease: still ? null : (FlxEase.find('$ease$easeDir') ?? FlxEase.linear),
        values: isReset ? restValues() : valuesOf(event),
        start: restValues(),
        isReset: isReset,
        diorama: !isReset && (event.getBool('diorama') ?? false)
      });
    }
    keys.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
    for (index in 1...keys.length) keys[index].start = evaluate(keys[index - 1], keys[index].time);
  }

  public static function restValues():Array<Float>
  {
    return [for (field in Camera3DSongEvent.FIELDS) field == 'fov' ? Stage3D.DEFAULT_FOV : 0.0];
  }

  /**
   * The values of an event in the order of `Camera3DSongEvent.FIELDS`.
   */
  public static function valuesOf(event:SongEventData):Array<Float>
  {
    return [for (field in Camera3DSongEvent.FIELDS) event.getFloat(field) ?? (field == 'fov' ? Stage3D.DEFAULT_FOV : 0.0)];
  }

  /**
   * Where a camera on its way is, between 0 and 1. An ease can go a little out of that.
   */
  public static function progress(key:Camera3DKey, time:Float):Float
  {
    if (key.ease == null || key.duration <= 0 || time >= key.time + key.duration) return 1;
    return time <= key.time ? 0 : key.ease((time - key.time) / key.duration);
  }

  static function evaluate(key:Camera3DKey, time:Float):Array<Float>
  {
    final amount:Float = progress(key, time);
    return [for (index in 0...key.values.length) key.start[index] + (key.values[index] - key.start[index]) * amount];
  }

  /**
   * The camera that is on at a moment, or `null` before the first one.
   */
  public function keyAt(time:Float):Null<Camera3DKey>
  {
    var result:Null<Camera3DKey> = null;
    for (key in keys)
    {
      if (key.time > time) break;
      result = key;
    }
    return result;
  }

  public function keyOf(event:Null<SongEventData>):Null<Camera3DKey>
  {
    if (event != null) for (key in keys) if (key.event == event) return key;
    return null;
  }

  public function sample(time:Float):Array<Float>
  {
    final key:Null<Camera3DKey> = keyAt(time);
    return key == null ? restValues() : evaluate(key, time);
  }
}
