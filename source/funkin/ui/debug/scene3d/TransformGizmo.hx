package funkin.ui.debug.scene3d;

import flixel.util.FlxColor;
import funkin.ui.debug.EditorCanvas;

enum abstract GizmoTool(String) to String
{
  var SELECT = 'select';
  var MOVE = 'move';
  var ROTATE = 'rotate';
  var SCALE = 'scale';
}

/**
 * The arrows, rings and boxes that move, turn and resize something by dragging them.
 * It only works with positions and axes, so it serves objects and cameras alike.
 */
class TransformGizmo
{
  public static final AXIS_COLORS:Array<FlxColor> = [0xFFF2555A, 0xFF62C462, 0xFF4E9BFF];
  static final HOVER_COLOR:FlxColor = 0xFFFFD84A;

  static inline final NONE:Int = -1;
  static inline final PLANE:Int = 3;
  static inline final CENTER:Int = 6;
  static inline final RING_POINTS:Int = 48;
  static inline final HEAD_LENGTH:Float = 14;

  public var tool:GizmoTool = MOVE;

  /**
   * Length of the arrows in pixels.
   */
  public var size:Float = 96;

  /**
   * How far from a handle the pointer still grabs it, in pixels.
   */
  public var reach:Float = #if mobile 26 #else 12 #end;

  public final origin:Array<Float> = [0, 0, 0];

  public final axes:Array<Array<Float>> = [[1, 0, 0], [0, 1, 0], [0, 0, 1]];

  public var hovered(default, null):Int = NONE;
  public var active(default, null):Int = NONE;
  public var visible:Bool = false;

  /**
   * How much it was moved in the world since it was grabbed.
   */
  public final moved:Array<Float> = [0, 0, 0];

  /**
   * How much it was moved along each axis since it was grabbed.
   */
  public final movedAlong:Array<Float> = [0, 0, 0];

  /**
   * Degrees it was turned around `turnAxis` since it was grabbed.
   */
  public var turned(get, never):Float;

  function get_turned():Float return turnedShown;

  var turnedTotal:Float = 0;
  var turnedShown:Float = 0;

  public final turnAxis:Array<Float> = [0, 1, 0];

  /**
   * How much each axis was resized since it was grabbed.
   */
  public final resized:Array<Float> = [1, 1, 1];

  final start:Array<Float> = [0, 0, 0];
  final startAxes:Array<Array<Float>> = [[1, 0, 0], [0, 1, 0], [0, 0, 1]];
  final from:Array<Float> = [0, 0, 0];
  var startAmount:Float = 0;
  var startX:Float = 0;
  var startY:Float = 0;
  var lastAngle:Float = 0;
  var unit:Float = 1;

  public function new() {}

  public var dragging(get, never):Bool;

  inline function get_dragging():Bool return active != NONE;

  /**
   * Which axis a handle belongs to, or `-1`.
   */
  public function axisOf(handle:Int):Int
  {
    return handle >= 0 && handle < 3 ? handle : -1;
  }

  /**
   * Finds the handle under the pointer. Returns whether there is one.
   */
  public function hover(view:EditorView, x:Float, y:Float):Bool
  {
    if (dragging) return true;
    hovered = visible && tool != SELECT ? find(view, x, y) : NONE;
    return hovered != NONE;
  }

  public function clearHover():Void
  {
    hovered = NONE;
  }

  public function grab(view:EditorView, x:Float, y:Float):Bool
  {
    if (!hover(view, x, y)) return false;
    active = hovered;
    for (i in 0...3)
    {
      start[i] = origin[i];
      moved[i] = 0;
      movedAlong[i] = 0;
      resized[i] = 1;
      for (k in 0...3) startAxes[i][k] = axes[i][k];
    }
    unit = 1 / view.pixelsPerUnit(origin[0], origin[1], origin[2]);
    startX = x;
    startY = y;
    turnedTotal = turnedShown = 0;
    view.aim(x, y);
    switch (tool)
    {
      case ROTATE:
        final axis:Array<Float> = active == CENTER ? view.forward : axes[active];
        for (i in 0...3) turnAxis[i] = active == CENTER ? -axis[i] : axis[i];
        lastAngle = angleAt(view, x, y);
      default:
        if (active < 3) startAmount = view.closestOnLine(start, startAxes[active]);
        else
          planePoint(view, from);
    }
    if (Math.isNaN(startAmount)) startAmount = 0;
    return true;
  }

  public function drag(view:EditorView, x:Float, y:Float):Void
  {
    if (!dragging) return;
    view.aim(x, y);
    switch (tool)
    {
      case MOVE:
        dragMove(view);
      case ROTATE:
        final angle:Float = angleAt(view, x, y);
        var delta:Float = angle - lastAngle;
        while (delta > 180) delta -= 360;
        while (delta < -180) delta += 360;
        turnedTotal += delta;
        turnedShown = turnedTotal;
        lastAngle = angle;
      case SCALE:
        dragScale(view, x, y);
      default:
    }
  }

  public function release():Void
  {
    active = NONE;
  }

  function dragMove(view:EditorView):Void
  {
    for (i in 0...3) moved[i] = movedAlong[i] = 0;
    if (active < 3)
    {
      final amount:Float = view.closestOnLine(start, startAxes[active]);
      if (Math.isNaN(amount)) return;
      movedAlong[active] = amount - startAmount;
    }
    else
    {
      final point:Array<Float> = [0, 0, 0];
      if (!planePoint(view, point)) return;
      for (axis in 0...3)
      {
        if (active != CENTER && axis == active - PLANE) continue;
        for (i in 0...3) movedAlong[axis] += (point[i] - from[i]) * startAxes[axis][i];
      }
    }
    applyAlong();
  }

  /**
   * Rounds the movement of each axis to steps of this size.
   *
   * @param toGrid  Makes it land on multiples of the step instead, which only makes sense along the axes of the world.
   */
  public function snapMove(step:Float, toGrid:Bool = false):Void
  {
    for (i in 0...3)
    {
      if (movedAlong[i] == 0) continue;
      final base:Float = toGrid ? start[i] : 0;
      movedAlong[i] = Math.round((base + movedAlong[i]) / step) * step - base;
    }
    applyAlong();
  }

  public function snapTurn(step:Float):Void
  {
    turnedShown = Math.round(turnedTotal / step) * step;
  }

  public function snapSize(step:Float):Void
  {
    for (i in 0...3) if (resized[i] != 1) resized[i] = Math.max(step, Math.round(resized[i] / step) * step);
  }

  /**
   * What is being changed and how much, to show it next to the pointer.
   */
  public function describe():String
  {
    if (!dragging) return '';
    final names:Array<String> = ['X', 'Y', 'Z'];
    return switch (tool)
    {
      case MOVE:
        [for (i in 0...3) if (active == CENTER || active == i || (active >= PLANE && active - PLANE != i)) '${names[i]} ${signed(movedAlong[i])}'].join('   ');
      case ROTATE:
        '${active < 3 ? names[active] + ' ' : ''}${signed(turnedShown)}\u00B0';
      case SCALE:
        '${active < 3 ? names[active] + ' ' : ''}x${Math.round(resized[active < 3 ? active : 0] * 100) / 100}';
      default: '';
    };
  }

  static function signed(value:Float):String
  {
    final rounded:Float = Math.round(value * 100) / 100;
    return rounded > 0 ? '+$rounded' : '$rounded';
  }

  function applyAlong():Void
  {
    for (i in 0...3)
    {
      moved[i] = 0;
      for (axis in 0...3) moved[i] += startAxes[axis][i] * movedAlong[axis];
    }
  }

  function dragScale(view:EditorView, x:Float, y:Float):Void
  {
    for (i in 0...3) resized[i] = 1;
    if (active >= 3)
    {
      final factor:Float = Math.max(0.01, 1 + ((x - startX) - (y - startY)) / size);
      for (i in 0...3) resized[i] = factor;
      return;
    }
    final amount:Float = view.closestOnLine(start, startAxes[active]);
    if (Math.isNaN(amount) || Math.abs(startAmount) < 0.0001) return;
    resized[active] = Math.max(0.01, amount / startAmount);
  }

  function planePoint(view:EditorView, output:Array<Float>):Bool
  {
    final normal:Array<Float> = active == CENTER ? view.forward : startAxes[active - PLANE];
    final distance:Float = view.hitPlane(start, normal);
    if (distance < 0) return false;
    for (i in 0...3) output[i] = view.eye[i] + view.ray[i] * distance;
    return true;
  }

  function angleAt(view:EditorView, x:Float, y:Float):Float
  {
    if (!view.project(origin[0], origin[1], origin[2])) return 0;
    final cx:Float = view.px;
    final cy:Float = view.py;
    final facing:Float = -(turnAxis[0] * view.forward[0] + turnAxis[1] * view.forward[1] + turnAxis[2] * view.forward[2]);
    if (Math.abs(facing) > 0.25)
    {
      final distance:Float = view.hitPlane(origin, turnAxis);
      if (distance > 0)
      {
        final a:Array<Float> = perpendicular(turnAxis);
        final b:Array<Float> = cross(turnAxis, a);
        var u:Float = 0;
        var v:Float = 0;
        for (i in 0...3)
        {
          final offset:Float = view.eye[i] + view.ray[i] * distance - origin[i];
          u += offset * a[i];
          v += offset * b[i];
        }
        return Math.atan2(v, u) * 180 / Math.PI;
      }
    }
    final tangent:Array<Float> = cross(turnAxis, [-view.forward[0], -view.forward[1], -view.forward[2]]);
    if (!view.project(origin[0] + tangent[0] * unit, origin[1] + tangent[1] * unit, origin[2] + tangent[2] * unit)) return lastAngle;
    final tx:Float = view.px - cx;
    final ty:Float = view.py - cy;
    final length:Float = Math.max(0.001, Math.sqrt(tx * tx + ty * ty));
    return ((x - cx) * tx + (y - cy) * ty) / length / size * 180 / Math.PI;
  }

  function find(view:EditorView, x:Float, y:Float):Int
  {
    if (!view.project(origin[0], origin[1], origin[2])) return NONE;
    final cx:Float = view.px;
    final cy:Float = view.py;
    unit = 1 / view.pixelsPerUnit(origin[0], origin[1], origin[2]);
    var best:Int = NONE;
    var bestDistance:Float = reach;

    if (tool == ROTATE)
    {
      for (axis in 0...3)
      {
        final distance:Float = ringDistance(view, axis, x, y);
        if (distance < bestDistance)
        {
          bestDistance = distance;
          best = axis;
        }
      }
      final outer:Float = Math.abs(Math.sqrt((x - cx) * (x - cx) + (y - cy) * (y - cy)) - size * 1.18);
      return outer < bestDistance ? CENTER : best;
    }

    if (Math.sqrt((x - cx) * (x - cx) + (y - cy) * (y - cy)) < Math.max(9, reach * 0.8)) return CENTER;
    if (tool == MOVE)
    {
      for (axis in 0...3)
      {
        if (Math.abs(facing(view, axis)) < 0.2) continue;
        if (insidePlane(view, axis, x, y)) return PLANE + axis;
      }
    }
    for (axis in 0...3)
    {
      if (!tip(view, axis, 1)) continue;
      final length:Float = Math.max(1, Math.sqrt((view.px - cx) * (view.px - cx) + (view.py - cy) * (view.py - cy)));
      final past:Float = 1 + HEAD_LENGTH / length;
      final distance:Float = segmentDistance(cx, cy, cx + (view.px - cx) * past, cy + (view.py - cy) * past, x, y);
      if (Math.abs(facing(view, axis)) > 0.985) continue;
      if (distance < bestDistance)
      {
        bestDistance = distance;
        best = axis;
      }
    }
    return best;
  }

  function facing(view:EditorView, axis:Int):Float
  {
    var dot:Float = 0;
    var length:Float = 0;
    for (i in 0...3)
    {
      final toEye:Float = view.eye[i] - origin[i];
      dot += toEye * axes[axis][i];
      length += toEye * toEye;
    }
    return dot / Math.max(0.0001, Math.sqrt(length));
  }

  function tip(view:EditorView, axis:Int, amount:Float):Bool
  {
    final length:Float = size * unit * amount;
    return view.project(origin[0] + axes[axis][0] * length, origin[1] + axes[axis][1] * length, origin[2] + axes[axis][2] * length);
  }

  static inline final PLANE_NEAR:Float = 0.24;
  static inline final PLANE_FAR:Float = 0.46;

  function planeCorner(view:EditorView, axis:Int, a:Float, b:Float):Bool
  {
    final first:Array<Float> = axes[(axis + 1) % 3];
    final second:Array<Float> = axes[(axis + 2) % 3];
    final length:Float = size * unit;
    return view.project(
      origin[0] + (first[0] * a + second[0] * b) * length,
      origin[1] + (first[1] * a + second[1] * b) * length,
      origin[2] + (first[2] * a + second[2] * b) * length
    );
  }

  function insidePlane(view:EditorView, axis:Int, x:Float, y:Float):Bool
  {
    if (!planeCorner(view, axis, PLANE_NEAR, PLANE_NEAR)) return false;
    final ox:Float = view.px;
    final oy:Float = view.py;
    if (!planeCorner(view, axis, PLANE_FAR, PLANE_NEAR)) return false;
    final ax:Float = view.px - ox;
    final ay:Float = view.py - oy;
    if (!planeCorner(view, axis, PLANE_NEAR, PLANE_FAR)) return false;
    final bx:Float = view.px - ox;
    final by:Float = view.py - oy;
    final area:Float = ax * by - ay * bx;
    if (Math.abs(area) < 20) return false;
    final u:Float = ((x - ox) * by - (y - oy) * bx) / area;
    final v:Float = ((y - oy) * ax - (x - ox) * ay) / area;
    return u >= -0.1 && u <= 1.1 && v >= -0.1 && v <= 1.1;
  }

  function ringPoint(view:EditorView, a:Array<Float>, b:Array<Float>, angle:Float):Bool
  {
    final cos:Float = Math.cos(angle) * size * unit;
    final sin:Float = Math.sin(angle) * size * unit;
    return view.project(origin[0] + a[0] * cos + b[0] * sin, origin[1] + a[1] * cos + b[1] * sin, origin[2] + a[2] * cos + b[2] * sin);
  }

  function frontPart(view:EditorView, a:Array<Float>, b:Array<Float>, angle:Float):Bool
  {
    var dot:Float = 0;
    for (i in 0...3) dot += (a[i] * Math.cos(angle) + b[i] * Math.sin(angle)) * (view.eye[i] - origin[i]);
    return dot > -0.02 * size * unit;
  }

  function ringDistance(view:EditorView, axis:Int, x:Float, y:Float):Float
  {
    final a:Array<Float> = axes[(axis + 1) % 3];
    final b:Array<Float> = axes[(axis + 2) % 3];
    var best:Float = Math.POSITIVE_INFINITY;
    var lastX:Float = 0;
    var lastY:Float = 0;
    var ready:Bool = false;
    for (index in 0...RING_POINTS + 1)
    {
      final angle:Float = index / RING_POINTS * Math.PI * 2;
      if (!frontPart(view, a, b, angle) || !ringPoint(view, a, b, angle))
      {
        ready = false;
        continue;
      }
      if (ready) best = Math.min(best, segmentDistance(lastX, lastY, view.px, view.py, x, y));
      lastX = view.px;
      lastY = view.py;
      ready = true;
    }
    return best;
  }

  public function draw(canvas:EditorCanvas, view:EditorView):Void
  {
    if (!visible || tool == SELECT || !view.project(origin[0], origin[1], origin[2])) return;
    final cx:Float = view.px;
    final cy:Float = view.py;
    unit = 1 / view.pixelsPerUnit(origin[0], origin[1], origin[2]);
    if (tool == ROTATE)
    {
      drawRings(canvas, view, cx, cy);
      return;
    }

    if (dragging && active < 3) drawGuide(canvas, view, active);
    final order:Array<Int> = [0, 1, 2];
    order.sort((a, b) -> facing(view, a) < facing(view, b) ? -1 : 1);
    for (axis in order)
    {
      final color:FlxColor = colorOf(axis);
      final edgeOn:Bool = Math.abs(facing(view, axis)) > 0.985;
      if (tool == MOVE && Math.abs(facing(view, axis)) >= 0.2) drawPlane(canvas, view, axis);
      if (edgeOn || !tip(view, axis, 1)) continue;
      final tx:Float = view.px;
      final ty:Float = view.py;
      final angle:Float = Math.atan2(ty - cy, tx - cx);
      final length:Float = Math.sqrt((tx - cx) * (tx - cx) + (ty - cy) * (ty - cy));
      final gap:Float = Math.min(12, length * 0.4);
      canvas.line(cx + Math.cos(angle) * gap, cy + Math.sin(angle) * gap, tx, ty, isLit(axis) ? 4.5 : 3, color);
      if (tool == MOVE) canvas.arrow(tx + Math.cos(angle) * HEAD_LENGTH, ty + Math.sin(angle) * HEAD_LENGTH, angle, 18, color);
      else
        canvas.rect(tx - 6, ty - 6, 12, 12, color);
    }
    final centerLit:Bool = isLit(CENTER);
    canvas.disc(cx, cy, centerLit ? 8 : 6, centerLit ? HOVER_COLOR : 0xE6FFFFFF);
  }

  function drawPlane(canvas:EditorCanvas, view:EditorView, axis:Int):Void
  {
    if (!planeCorner(view, axis, PLANE_NEAR, PLANE_NEAR)) return;
    final ox:Float = view.px;
    final oy:Float = view.py;
    if (!planeCorner(view, axis, PLANE_FAR, PLANE_NEAR)) return;
    final ax:Float = view.px;
    final ay:Float = view.py;
    if (!planeCorner(view, axis, PLANE_NEAR, PLANE_FAR)) return;
    final bx:Float = view.px;
    final by:Float = view.py;
    final lit:Bool = isLit(PLANE + axis);
    final color:FlxColor = lit ? HOVER_COLOR : AXIS_COLORS[axis];
    canvas.quad(ox, oy, ax, ay, bx, by, color.withAlpha(lit ? 170 : 90));
    canvas.line(ax, ay, ax + bx - ox, ay + by - oy, 1.5, color);
    canvas.line(bx, by, ax + bx - ox, ay + by - oy, 1.5, color);
  }

  function drawRings(canvas:EditorCanvas, view:EditorView, cx:Float, cy:Float):Void
  {
    canvas.circle(cx, cy, size * 1.18, isLit(CENTER) ? 3 : 1.5, isLit(CENTER) ? HOVER_COLOR : 0x99FFFFFF, 56);
    for (axis in 0...3)
    {
      if (dragging && active != axis) continue;
      final a:Array<Float> = axes[(axis + 1) % 3];
      final b:Array<Float> = axes[(axis + 2) % 3];
      final color:FlxColor = colorOf(axis);
      var lastX:Float = 0;
      var lastY:Float = 0;
      var ready:Bool = false;
      for (index in 0...RING_POINTS + 1)
      {
        final angle:Float = index / RING_POINTS * Math.PI * 2;
        if (!ringPoint(view, a, b, angle))
        {
          ready = false;
          continue;
        }
        final px:Float = view.px;
        final py:Float = view.py;
        final front:Bool = dragging || frontPart(view, a, b, angle);
        if (ready) canvas.line(lastX, lastY, px, py, front ? (isLit(axis) ? 4.5 : 3) : 1, front ? color : color.withAlpha(70));
        lastX = px;
        lastY = py;
        ready = true;
      }
    }
    canvas.disc(cx, cy, 3.5, 0xCCFFFFFF);
  }

  function drawGuide(canvas:EditorCanvas, view:EditorView, axis:Int):Void
  {
    final reachOut:Float = 60;
    if (!view.project(start[0], start[1], start[2])) return;
    final sx:Float = view.px;
    final sy:Float = view.py;
    for (side in [-1, 1])
    {
      var amount:Float = reachOut;
      while (amount > 0.5)
      {
        if (view.project(start[0] + startAxes[axis][0] * amount * side, start[1] + startAxes[axis][1] * amount * side, start[2] + startAxes[axis][2] * amount * side))
        {
          canvas.line(sx, sy, view.px, view.py, 1, AXIS_COLORS[axis].withAlpha(130));
          break;
        }
        amount *= 0.7;
      }
    }
  }

  inline function isLit(handle:Int):Bool
  {
    return active == handle || (active == NONE && hovered == handle);
  }

  inline function colorOf(axis:Int):FlxColor
  {
    return isLit(axis) ? HOVER_COLOR : AXIS_COLORS[axis];
  }

  static function perpendicular(axis:Array<Float>):Array<Float>
  {
    final helper:Array<Float> = Math.abs(axis[1]) < 0.9 ? [0, 1, 0] : [1, 0, 0];
    final result:Array<Float> = cross(helper, axis);
    final length:Float = Math.max(0.0001, Math.sqrt(result[0] * result[0] + result[1] * result[1] + result[2] * result[2]));
    for (i in 0...3) result[i] /= length;
    return result;
  }

  static inline function cross(a:Array<Float>, b:Array<Float>):Array<Float>
  {
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
  }

  static function segmentDistance(x1:Float, y1:Float, x2:Float, y2:Float, x:Float, y:Float):Float
  {
    final dx:Float = x2 - x1;
    final dy:Float = y2 - y1;
    final length:Float = dx * dx + dy * dy;
    final t:Float = length <= 0 ? 0 : Math.max(0, Math.min(1, ((x - x1) * dx + (y - y1) * dy) / length));
    final ox:Float = x1 + dx * t - x;
    final oy:Float = y1 + dy * t - y;
    return Math.sqrt(ox * ox + oy * oy);
  }
}
