package funkin.util.performance;

import flixel.FlxG;
import haxe.Timer;

typedef DeferredWork =
{
  var label:String;
  var run:Void->Void;
  var deadline:Float;
}

/**
 * Keeps the framerate steady without lowering the quality.
 *
 * It moves work that can wait, like cleaning memory, to frames with time to spare or to a part of the song
 * without notes nearby, keeps the GPU from falling several frames behind, which delays what the player sees, and tells
 * Android how heavy each frame is so the processor speeds up in time.
 */
class AntiLag
{
  /**
   * How busy the frames are: `1` means that a frame uses all the time it has.
   */
  public static var load(default, null):Float = 0;

  /**
   * Whether the frames do not fit in the time they have.
   */
  public static var overloaded(get, never):Bool;

  /**
   * Set by the gameplay. Returns how many milliseconds are left until something the player has to react to.
   */
  public static var timeToAction:Null<Void->Float> = null;

  /**
   * Memory cleanups that were moved to a quiet moment.
   */
  public static var movedCleanups(default, null):Int = 0;

  public static var deferredCount(get, never):Int;

  static inline final QUIET_MS:Float = 700;
  static inline final LOOKAHEAD_SECONDS:Float = 4;

  static final deferred:Array<DeferredWork> = [];

  static var initialized:Bool = false;
  static var cleanupMs:Float = 4;
  static var holding:Bool = false;
  static var nextCheck:Int = 0;

  public static function init():Void
  {
    if (initialized) return;
    initialized = true;
    FrameProbe.start();
    FrameProbe.onFrame.add(afterFrame);
    FlxG.signals.preStateSwitch.add(leaveGameplay);
    FlxG.signals.focusLost.add(leaveGameplay);
    lime.system.PerformanceHint.start(1000 / FrameProbe.targetMs);
    LatencyLimiter.init();
  }

  /**
   * Runs `work` in the next quiet moment, or when `maxDelay` seconds have passed.
   * Another work with the same label that is still waiting is replaced.
   */
  public static function defer(label:String, work:Void->Void, maxDelay:Float = 5):Void
  {
    if (!initialized)
    {
      work();
      return;
    }
    for (entry in deferred)
    {
      if (entry.label != label) continue;
      entry.run = work;
      return;
    }
    deferred.push({label: label, run: work, deadline: Timer.stamp() + maxDelay});
  }

  /**
   * Runs everything that is waiting.
   */
  public static function flush():Void
  {
    while (deferred.length > 0) runDeferred(deferred.shift());
  }

  /**
   * Whether nothing that the player has to react to happens soon.
   */
  public static function isQuiet():Bool
  {
    return timeToAction == null || timeToAction() > QUIET_MS;
  }

  public static function report():String
  {
    final lines:Array<String> = [];
    lines.push('load ${Math.round(load * 100)}%, work ${round(FrameProbe.smoothWorkMs)} of ${round(FrameProbe.targetMs)} ms '
      + '(update ${round(FrameProbe.smoothUpdateMs)}, draw ${round(FrameProbe.smoothDrawMs)}, gpu commands ${round(FrameProbe.smoothRenderMs)})');
    lines.push('hitches ${FrameProbe.hitchCount}, cleanups moved $movedCleanups (${round(cleanupMs)} ms each), waiting ${deferred.length}');
    lines.push('frames ahead of the screen: ${LatencyLimiter.report()}');
    #if cpp
    lines.push(hxcpp.GcControl.report());
    #end
    for (hitch in FrameProbe.hitches)
      lines.push('  ${round(Timer.stamp() - hitch.stamp)}s ago: ${Math.round(hitch.ms)} ms, ${hitch.cause}, in ${hitch.state}');
    return lines.join('\n');
  }

  static function afterFrame():Void
  {
    final target:Float = FrameProbe.targetMs;
    load += (FrameProbe.workMs / target - load) * 0.08;
    if (FrameProbe.settling) return;

    final spare:Float = target - FrameProbe.workMs;
    cleanMemory(spare);
    if (deferred.length > 0) runNextDeferred(spare);
  }

  static function cleanMemory(spare:Float):Void
  {
    #if cpp
    hxcpp.GcControl.update();
    if (--nextCheck > 0) return;
    nextCheck = 6;

    final quiet:Bool = isQuiet();
    if (timeToAction != null && !quiet)
    {
      hold();
      return;
    }
    release();

    final left:Float = hxcpp.GcStats.secondsUntilCollect();
    if (left < 0 || left > LOOKAHEAD_SECONDS) return;
    if (spare < cleanupMs + 0.5 && !(timeToAction != null && quiet) && left > 0.5) return;

    final start:Float = Timer.stamp();
    cpp.vm.Gc.run(false);
    final took:Float = (Timer.stamp() - start) * 1000;
    cleanupMs += (took - cleanupMs) * 0.3;
    movedCleanups++;
    nextCheck = 30;
    #end
  }

  static function hold():Void
  {
    #if cpp
    if (holding) return;
    holding = true;
    hxcpp.GcControl.maxHoldGrowth = (#if mobile 40 #else 96 #end) * 1024.0 * 1024.0;
    hxcpp.GcControl.hold();
    #end
  }

  static function release():Void
  {
    #if cpp
    if (!holding) return;
    holding = false;
    hxcpp.GcControl.release();
    #end
  }

  static function leaveGameplay():Void
  {
    release();
    flush();
  }

  static function runNextDeferred(spare:Float):Void
  {
    final entry:DeferredWork = deferred[0];
    if (Timer.stamp() < entry.deadline && !(spare > 4 && isQuiet())) return;
    deferred.shift();
    runDeferred(entry);
  }

  static function runDeferred(entry:Null<DeferredWork>):Void
  {
    if (entry == null) return;
    try
    {
      entry.run();
    }
    catch (e:Dynamic)
    {
      trace(' ANTI LAG '.warning() + ' ${entry.label} failed: $e');
    }
  }

  static inline function round(value:Float):Float return Math.round(value * 10) / 10;

  static inline function get_overloaded():Bool return load > 1;

  static inline function get_deferredCount():Int return deferred.length;
}
