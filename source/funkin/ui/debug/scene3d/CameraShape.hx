package funkin.ui.debug.scene3d;

import flixel.util.FlxColor;
import funkin.ui.debug.EditorCanvas;

/**
 * Draws a camera in the world as the pyramid of what it sees.
 */
class CameraShape
{
  static final CORNERS:Array<Array<Float>> = [[-1, 1], [1, 1], [1, -1], [-1, -1]];

  /**
   * @param axes  The right, up and back directions of the camera, nine numbers.
   * @param fov  Vertical degrees that the camera sees.
   * @param length  How far from the camera the pyramid goes.
   */
  public static function draw(canvas:EditorCanvas, view:EditorView, position:Array<Float>, axes:Array<Float>, fov:Float, aspect:Float, length:Float,
      thickness:Float, color:FlxColor):Void
  {
    final halfHeight:Float = Math.min(Math.tan(Math.max(5, Math.min(150, fov)) * Math.PI / 360), 2) * length;
    final halfWidth:Float = halfHeight * aspect;
    final ends:Array<Array<Float>> = [for (corner in CORNERS) at(position, axes, corner[0] * halfWidth, corner[1] * halfHeight, -length)];
    for (index in 0...4)
    {
      final end:Array<Float> = ends[index];
      final next:Array<Float> = ends[(index + 1) % 4];
      view.line(canvas, position[0], position[1], position[2], end[0], end[1], end[2], thickness, color);
      view.line(canvas, end[0], end[1], end[2], next[0], next[1], next[2], thickness, color);
    }
    final left:Array<Float> = at(position, axes, -halfWidth * 0.35, halfHeight * 1.12, -length);
    final right:Array<Float> = at(position, axes, halfWidth * 0.35, halfHeight * 1.12, -length);
    final top:Array<Float> = at(position, axes, 0, halfHeight * 1.6, -length);
    view.line(canvas, left[0], left[1], left[2], right[0], right[1], right[2], thickness, color);
    view.line(canvas, left[0], left[1], left[2], top[0], top[1], top[2], thickness, color);
    view.line(canvas, right[0], right[1], right[2], top[0], top[1], top[2], thickness, color);
  }

  static inline function at(position:Array<Float>, axes:Array<Float>, x:Float, y:Float, z:Float):Array<Float>
  {
    return [
      position[0] + axes[0] * x + axes[3] * y + axes[6] * z,
      position[1] + axes[1] * x + axes[4] * y + axes[7] * z,
      position[2] + axes[2] * x + axes[5] * y + axes[8] * z
    ];
  }
}
