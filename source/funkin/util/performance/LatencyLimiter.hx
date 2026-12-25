package funkin.util.performance;

import lime.app.Application;

/**
 * Keeps the GPU from having more than one finished frame waiting in line, so what the player does shows up sooner.
 * The driver normally keeps two or three when the GPU is busy.
 */
class LatencyLimiter
{
  public static var active(default, null):Bool = false;

  static inline final QUEUED_FRAMES:Int = 1;

  public static function init():Void
  {
    apply();
    Application.current?.window?.onRenderContextRestored.add(_ -> apply());
  }

  public static function apply():Void
  {
    final window = Application.current?.window;
    if (window == null) return;
    active = window.setFrameQueueLimit(QUEUED_FRAMES);
  }

  /**
   * How long the last frame waited for the GPU, in milliseconds.
   */
  public static function waitMs():Float
  {
    return active ? Application.current?.window?.getFrameQueueWait() ?? 0.0 : 0.0;
  }

  public static function report():String
  {
    return active ? '$QUEUED_FRAMES (waited ${Math.round(waitMs() * 10) / 10} ms)' : 'chosen by the driver';
  }
}
