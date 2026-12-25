package funkin.ui.debug.cameraeditor.camera3d;

import funkin.play.stage.Stage3D;

/**
 * What the game camera looks at before a 3D camera moves it, in pixels.
 */
typedef CameraBase =
{
  x:Float,
  y:Float,
  viewHeight:Float
}

/**
 * Where a camera is in the 3D stage and where it looks, in units of the stage and degrees.
 */
class CameraPose
{
  public static inline final MAX_PITCH:Float = 89;

  public var x:Float = 0;
  public var y:Float = 0;
  public var z:Float = 0;
  public var pitch:Float = 0;
  public var yaw:Float = 0;
  public var roll:Float = 0;
  public var fov:Float = Stage3D.DEFAULT_FOV;

  public function new() {}

  public function copyFrom(other:CameraPose):CameraPose
  {
    x = other.x;
    y = other.y;
    z = other.z;
    pitch = other.pitch;
    yaw = other.yaw;
    roll = other.roll;
    fov = other.fov;
    return this;
  }

  /**
   * Places it like an event does, with values in the order of `Camera3DSongEvent.FIELDS`.
   */
  public function setValues(values:Array<Float>, base:CameraBase):CameraPose
  {
    fov = values[6];
    x = (base.x + values[0]) / Stage3D.PIXELS_PER_UNIT;
    y = -(base.y + values[1]) / Stage3D.PIXELS_PER_UNIT;
    z = (Stage3D.cameraDistance(fov, base.viewHeight) + values[2]) / Stage3D.PIXELS_PER_UNIT;
    pitch = values[3];
    yaw = values[4];
    roll = values[5];
    return this;
  }

  /**
   * The values that an event needs to place a camera here.
   */
  public function toValues(base:CameraBase):Array<Float>
  {
    return [
      x * Stage3D.PIXELS_PER_UNIT - base.x,
      -y * Stage3D.PIXELS_PER_UNIT - base.y,
      z * Stage3D.PIXELS_PER_UNIT - Stage3D.cameraDistance(fov, base.viewHeight),
      pitch,
      yaw,
      roll,
      fov
    ];
  }

  #if FEATURE_FOXLITE
  /**
   * Its right, up and back directions, nine numbers.
   */
  public function axesOf():Array<Float>
  {
    return funkin.ui.debug.scene3d.SceneMath.fromCameraAngles(pitch, yaw, roll);
  }
  #end

  public function forward():Array<Float>
  {
    final a:Float = yaw * Math.PI / 180;
    final b:Float = pitch * Math.PI / 180;
    return [-Math.sin(a) * Math.cos(b), Math.sin(b), -Math.cos(a) * Math.cos(b)];
  }

  /**
   * How far the stage is in the direction it looks.
   */
  public function lookDistance():Float
  {
    final ahead:Float = forward()[2];
    final straight:Float = Math.max(1, Math.abs(z));
    if (ahead > -0.15 || z <= 0) return Math.min(straight, 12);
    return Math.max(0.5, Math.min(straight * 4, -z / ahead));
  }

  /**
   * Turns around what it looks at.
   */
  public function orbit(deltaYaw:Float, deltaPitch:Float):Void
  {
    final distance:Float = lookDistance();
    var ahead:Array<Float> = forward();
    final target:Array<Float> = [x + ahead[0] * distance, y + ahead[1] * distance, z + ahead[2] * distance];
    look(deltaYaw, deltaPitch);
    lookFrom(target, distance);
  }

  /**
   * Turns in place.
   */
  public function look(deltaYaw:Float, deltaPitch:Float):Void
  {
    yaw = wrap(yaw + deltaYaw);
    pitch = clampPitch(pitch + deltaPitch);
  }

  /**
   * Goes back from a point in the direction it looks.
   */
  public function lookFrom(target:Array<Float>, distance:Float):Void
  {
    final ahead:Array<Float> = forward();
    x = target[0] - ahead[0] * distance;
    y = target[1] - ahead[1] * distance;
    z = target[2] - ahead[2] * distance;
  }

  /**
   * Moves along its own directions.
   */
  public function move(right:Float, up:Float, ahead:Float):Void
  {
    final a:Float = yaw * Math.PI / 180;
    final b:Float = pitch * Math.PI / 180;
    final front:Array<Float> = forward();
    x += Math.cos(a) * right + Math.sin(a) * Math.sin(b) * up + front[0] * ahead;
    y += Math.cos(b) * up + front[1] * ahead;
    z += -Math.sin(a) * right + Math.cos(a) * Math.sin(b) * up + front[2] * ahead;
  }

  public static function wrap(value:Float):Float
  {
    var result:Float = value % 360;
    if (result > 180) result -= 360;
    if (result < -180) result += 360;
    return result;
  }

  public static inline function clampPitch(value:Float):Float
  {
    return Math.max(-MAX_PITCH, Math.min(MAX_PITCH, value));
  }
}
