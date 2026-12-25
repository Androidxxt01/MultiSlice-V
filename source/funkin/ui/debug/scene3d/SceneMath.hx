package funkin.ui.debug.scene3d;

#if FEATURE_FOXLITE
import foxlite.FoxObject;

/**
 * Small matrix helpers to turn what happens in the world into the values of an object that can be inside others.
 * Matrices are the nine numbers of the three axes, one axis after the other.
 */
class SceneMath
{
  /**
   * The axes of an object in the world, with its size.
   */
  public static function basis(object:Null<FoxObject>):Array<Float>
  {
    if (object == null) return [1, 0, 0, 0, 1, 0, 0, 0, 1];
    final raw = object.transform.rawData;
    return [raw[0], raw[1], raw[2], raw[4], raw[5], raw[6], raw[8], raw[9], raw[10]];
  }

  public static function position(object:Null<FoxObject>):Array<Float>
  {
    if (object == null) return [0, 0, 0];
    final raw = object.transform.rawData;
    return [raw[12], raw[13], raw[14]];
  }

  /**
   * The same axes with a length of one.
   */
  public static function unitAxes(m:Array<Float>):Array<Float>
  {
    final result:Array<Float> = [];
    for (axis in 0...3)
    {
      final x:Float = m[axis * 3];
      final y:Float = m[axis * 3 + 1];
      final z:Float = m[axis * 3 + 2];
      final length:Float = Math.sqrt(x * x + y * y + z * z);
      if (length < 0.000001)
      {
        for (i in 0...3) result.push(i == axis ? 1 : 0);
        continue;
      }
      result.push(x / length);
      result.push(y / length);
      result.push(z / length);
    }
    return result;
  }

  public static function multiply(a:Array<Float>, b:Array<Float>):Array<Float>
  {
    final result:Array<Float> = [];
    for (column in 0...3)
      for (row in 0...3)
        result.push(a[row] * b[column * 3] + a[3 + row] * b[column * 3 + 1] + a[6 + row] * b[column * 3 + 2]);
    return result;
  }

  public static function apply(m:Array<Float>, v:Array<Float>):Array<Float>
  {
    return [for (row in 0...3) m[row] * v[0] + m[3 + row] * v[1] + m[6 + row] * v[2]];
  }

  public static function invert(m:Array<Float>):Array<Float>
  {
    final a:Float = m[4] * m[8] - m[5] * m[7];
    final b:Float = m[5] * m[6] - m[3] * m[8];
    final c:Float = m[3] * m[7] - m[4] * m[6];
    final determinant:Float = m[0] * a + m[1] * b + m[2] * c;
    if (Math.abs(determinant) < 0.0000001) return [1, 0, 0, 0, 1, 0, 0, 0, 1];
    final k:Float = 1 / determinant;
    return [
      a * k, (m[2] * m[7] - m[1] * m[8]) * k, (m[1] * m[5] - m[2] * m[4]) * k,
      b * k, (m[0] * m[8] - m[2] * m[6]) * k, (m[2] * m[3] - m[0] * m[5]) * k,
      c * k, (m[1] * m[6] - m[0] * m[7]) * k, (m[0] * m[4] - m[1] * m[3]) * k
    ];
  }

  /**
   * A turn of some degrees around an axis of length one.
   */
  public static function turn(axis:Array<Float>, degrees:Float):Array<Float>
  {
    final angle:Float = degrees * Math.PI / 180;
    final c:Float = Math.cos(angle);
    final s:Float = Math.sin(angle);
    final t:Float = 1 - c;
    final x:Float = axis[0];
    final y:Float = axis[1];
    final z:Float = axis[2];
    return [
      t * x * x + c, t * x * y + s * z, t * x * z - s * y,
      t * x * y - s * z, t * y * y + c, t * y * z + s * x,
      t * x * z + s * y, t * y * z - s * x, t * z * z + c
    ];
  }

  /**
   * The angles in degrees that `FoxObject.setAngle` needs to get these axes.
   */
  public static function angles(m:Array<Float>):Array<Float>
  {
    final toDegrees:Float = 180 / Math.PI;
    final side:Float = Math.max(-1, Math.min(1, m[6]));
    final y:Float = Math.asin(side);
    if (Math.abs(side) < 0.9999999) return [Math.atan2(-m[7], m[8]) * toDegrees, y * toDegrees, Math.atan2(-m[3], m[0]) * toDegrees];
    return [Math.atan2(m[5], m[4]) * toDegrees, y * toDegrees, 0];
  }

  /**
   * The angles in degrees that `FoxCamera.setAngle` needs to get these axes.
   */
  public static function cameraAngles(m:Array<Float>):Array<Float>
  {
    final toDegrees:Float = 180 / Math.PI;
    final side:Float = Math.max(-1, Math.min(1, -m[7]));
    final x:Float = Math.asin(side) * toDegrees;
    if (Math.abs(side) < 0.9999999) return [x, Math.atan2(m[6], m[8]) * toDegrees, Math.atan2(m[1], m[4]) * toDegrees];
    return [x, Math.atan2(-m[2], m[0]) * toDegrees, 0];
  }

  /**
   * Axes from the angles of a camera, in degrees.
   */
  public static function fromCameraAngles(x:Float, y:Float, z:Float):Array<Float>
  {
    return multiply(turn([0, 1, 0], y), multiply(turn([1, 0, 0], x), turn([0, 0, 1], z)));
  }

  /**
   * How long each axis is.
   */
  public static function lengths(m:Array<Float>):Array<Float>
  {
    return [for (axis in 0...3) Math.sqrt(m[axis * 3] * m[axis * 3] + m[axis * 3 + 1] * m[axis * 3 + 1] + m[axis * 3 + 2] * m[axis * 3 + 2])];
  }

  /**
   * Axes from the angles of an object, in degrees.
   */
  public static function fromAngles(x:Float, y:Float, z:Float):Array<Float>
  {
    return multiply(turn([1, 0, 0], x), multiply(turn([0, 1, 0], y), turn([0, 0, 1], z)));
  }
}
#end
