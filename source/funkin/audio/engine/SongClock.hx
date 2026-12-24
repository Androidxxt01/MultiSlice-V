package funkin.audio.engine;

import flixel.sound.FlxSound;

@:nullSafety
class SongClock
{
  public static final EASE_RATIO:Float = 42;

  public static final DRIFT_THRESHOLD:Float = 65;

  var frameTime:Float = 1 / 60;

  public function new()
  {
  }

  public function follow(position:Float, music:FlxSound, elapsed:Float):Float
  {
    if (elapsed <= 0) return position;

    final rate:Float = music.pitch;
    final speed:Float = EASE_RATIO * rate;
    if (speed <= 0) return music.time;

    frameTime += (elapsed - frameTime) * Math.min(elapsed * 4, 0.5);
    final delay:Float = 1000 * rate * frameTime / (Math.exp(speed * frameTime) - 1);
    final target:Float = music.smoothTime - delay;
    if (Math.abs(target - position) > DRIFT_THRESHOLD) return target;

    final predicted:Float = position + elapsed * 1000 * rate;
    return predicted + (target - predicted) * (1 - Math.exp(-speed * elapsed));
  }
}
