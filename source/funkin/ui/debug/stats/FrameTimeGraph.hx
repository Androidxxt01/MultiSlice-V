package funkin.ui.debug.stats;

import funkin.util.performance.FrameProbe;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.geom.Rectangle;

/**
 * A bar for each frame: the bright part is the time the game worked and the faint part is the wait for the screen.
 */
class FrameTimeGraph extends Sprite
{
  static inline final BAR:Int = 2;

  public final graphWidth:Int;
  public final graphHeight:Int;

  final pixels:BitmapData;
  final rect:Rectangle = new Rectangle();
  var lastFrame:Int = -1;

  public function new(width:Int, height:Int)
  {
    super();
    graphWidth = width - width % BAR;
    graphHeight = height;
    pixels = new BitmapData(graphWidth, graphHeight, true, 0);
    addChild(new Bitmap(pixels));
  }

  public function refresh():Void
  {
    if (lastFrame == FrameProbe.frames) return;
    lastFrame = FrameProbe.frames;

    final target:Float = FrameProbe.targetMs;
    final scale:Float = graphHeight / (target * 2.5);
    final bars:Int = Std.int(graphWidth / BAR);
    pixels.lock();
    fill(0, 0, graphWidth, graphHeight, 0x14FFFFFF);
    final shown:Int = Std.int(Math.min(bars, FrameProbe.CAPACITY));
    FrameProbe.eachFrame(shown, (index, frame, work) ->
    {
      final x:Int = graphWidth - shown * BAR + index * BAR;
      final color:Int = StatStyle.byRatio(frame / target, 1.25, 2.05);
      final full:Int = clampHeight(frame * scale);
      final busy:Int = clampHeight(Math.min(work, frame) * scale);
      fill(x, graphHeight - full, BAR - 1, full, 0x47000000 | color);
      fill(x, graphHeight - busy, BAR - 1, busy, 0xFF000000 | color);
    });
    final line:Int = graphHeight - Std.int(target * scale);
    var dash:Int = 0;
    while (dash < graphWidth)
    {
      fill(dash, line, 4, 1, 0x99FFFFFF);
      dash += 8;
    }
    pixels.unlock();
  }

  inline function clampHeight(value:Float):Int
  {
    return Std.int(Math.max(1, Math.min(graphHeight, value)));
  }

  inline function fill(x:Int, y:Int, width:Int, height:Int, color:Int):Void
  {
    rect.setTo(x, y, width, height);
    pixels.fillRect(rect, color);
  }

  public function dispose():Void
  {
    pixels.dispose();
  }
}
