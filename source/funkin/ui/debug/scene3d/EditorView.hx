package funkin.ui.debug.scene3d;

/**
 * Turns 3D points into pixels and pixels into rays for the camera of an editor view, without creating objects.
 */
class EditorView
{
  public var x:Float = 0;
  public var y:Float = 0;
  public var width:Float = 1;
  public var height:Float = 1;
  public var near:Float = 0.05;
  public var fov:Float = 60;

  public final eye:Array<Float> = [0, 0, 0];
  public final right:Array<Float> = [1, 0, 0];
  public final up:Array<Float> = [0, 1, 0];
  public final forward:Array<Float> = [0, 0, -1];

  /**
   * Result of the last `project`.
   */
  public var px(default, null):Float = 0;

  public var py(default, null):Float = 0;
  public var depth(default, null):Float = 0;

  /**
   * Direction of the last `aim`.
   */
  public final ray:Array<Float> = [0, 0, -1];

  var focal:Float = 1;

  public function new() {}

  public function setArea(x:Float, y:Float, width:Float, height:Float):Void
  {
    this.x = x;
    this.y = y;
    this.width = Math.max(1, width);
    this.height = Math.max(1, height);
  }

  /**
   * @param pitch  Degrees up or down.
   * @param yaw  Degrees around the vertical axis.
   * @param roll  Degrees around the view direction.
   */
  public function setCamera(eyeX:Float, eyeY:Float, eyeZ:Float, pitch:Float, yaw:Float, roll:Float, fov:Float):Void
  {
    eye[0] = eyeX;
    eye[1] = eyeY;
    eye[2] = eyeZ;
    this.fov = fov;
    final a:Float = yaw * Math.PI / 180;
    final b:Float = pitch * Math.PI / 180;
    final c:Float = roll * Math.PI / 180;
    final sinA:Float = Math.sin(a);
    final cosA:Float = Math.cos(a);
    final sinB:Float = Math.sin(b);
    final cosB:Float = Math.cos(b);
    forward[0] = -sinA * cosB;
    forward[1] = sinB;
    forward[2] = -cosA * cosB;
    final upX:Float = sinA * sinB;
    final upY:Float = cosB;
    final upZ:Float = cosA * sinB;
    final sinC:Float = Math.sin(c);
    final cosC:Float = Math.cos(c);
    right[0] = cosA * cosC + upX * sinC;
    right[1] = upY * sinC;
    right[2] = -sinA * cosC + upZ * sinC;
    up[0] = upX * cosC - cosA * sinC;
    up[1] = upY * cosC;
    up[2] = upZ * cosC + sinA * sinC;
    focal = height / 2 / Math.tan(Math.max(1, Math.min(179, fov)) * Math.PI / 360);
  }

  /**
   * Finds the pixel of a point, in `px` and `py`. Returns false when it is behind the camera.
   */
  public function project(wx:Float, wy:Float, wz:Float):Bool
  {
    final dx:Float = wx - eye[0];
    final dy:Float = wy - eye[1];
    final dz:Float = wz - eye[2];
    depth = dx * forward[0] + dy * forward[1] + dz * forward[2];
    if (depth < near) return false;
    final scale:Float = focal / depth;
    px = x + width / 2 + (dx * right[0] + dy * right[1] + dz * right[2]) * scale;
    py = y + height / 2 - (dx * up[0] + dy * up[1] + dz * up[2]) * scale;
    return true;
  }

  /**
   * Draws a line between two points of the world, cut where it goes behind the camera.
   */
  public function line(canvas:EditorCanvas, ax:Float, ay:Float, az:Float, bx:Float, by:Float, bz:Float, thickness:Float, color:flixel.util.FlxColor,
      dashed:Bool = false):Void
  {
    final from:Float = depthOf(ax, ay, az);
    final to:Float = depthOf(bx, by, bz);
    final limit:Float = near * 1.01;
    if (from < limit && to < limit) return;
    if (from < limit)
    {
      final t:Float = (limit - from) / (to - from);
      ax += (bx - ax) * t;
      ay += (by - ay) * t;
      az += (bz - az) * t;
    }
    else if (to < limit)
    {
      final t:Float = (limit - to) / (from - to);
      bx += (ax - bx) * t;
      by += (ay - by) * t;
      bz += (az - bz) * t;
    }
    if (!project(ax, ay, az)) return;
    final startX:Float = px;
    final startY:Float = py;
    if (!project(bx, by, bz)) return;
    if (Math.max(startX, px) < x || Math.min(startX, px) > x + width || Math.max(startY, py) < y || Math.min(startY, py) > y + height) return;
    if (dashed) canvas.dashed(startX, startY, px, py, thickness, color);
    else
      canvas.line(startX, startY, px, py, thickness, color);
  }

  public function depthOf(wx:Float, wy:Float, wz:Float):Float
  {
    return (wx - eye[0]) * forward[0] + (wy - eye[1]) * forward[1] + (wz - eye[2]) * forward[2];
  }

  /**
   * Pixels that one unit takes at a point.
   */
  public function pixelsPerUnit(wx:Float, wy:Float, wz:Float):Float
  {
    final distance:Float = (wx - eye[0]) * forward[0] + (wy - eye[1]) * forward[1] + (wz - eye[2]) * forward[2];
    return focal / Math.max(near, distance);
  }

  /**
   * Sets `ray` to the direction through a pixel.
   */
  public function aim(screenX:Float, screenY:Float):Void
  {
    final sx:Float = (screenX - x - width / 2) / focal;
    final sy:Float = -(screenY - y - height / 2) / focal;
    var length:Float = 0;
    for (i in 0...3)
    {
      ray[i] = forward[i] + right[i] * sx + up[i] * sy;
      length += ray[i] * ray[i];
    }
    length = Math.sqrt(length);
    for (i in 0...3) ray[i] /= length;
  }

  /**
   * Where the last `aim` meets a plane, as the distance along the ray, or `-1`.
   */
  public function hitPlane(point:Array<Float>, normal:Array<Float>):Float
  {
    final facing:Float = ray[0] * normal[0] + ray[1] * normal[1] + ray[2] * normal[2];
    if (Math.abs(facing) < 0.0001) return -1;
    final distance:Float = ((point[0] - eye[0]) * normal[0] + (point[1] - eye[1]) * normal[1] + (point[2] - eye[2]) * normal[2]) / facing;
    return distance > 0 ? distance : -1;
  }

  /**
   * The position along a line that passes closest to the last `aim`.
   */
  public function closestOnLine(point:Array<Float>, direction:Array<Float>):Float
  {
    final wx:Float = point[0] - eye[0];
    final wy:Float = point[1] - eye[1];
    final wz:Float = point[2] - eye[2];
    final b:Float = direction[0] * ray[0] + direction[1] * ray[1] + direction[2] * ray[2];
    final d:Float = direction[0] * wx + direction[1] * wy + direction[2] * wz;
    final e:Float = ray[0] * wx + ray[1] * wy + ray[2] * wz;
    final denominator:Float = 1 - b * b;
    if (denominator < 0.0005) return Math.NaN;
    return (b * e - d) / denominator;
  }
}
