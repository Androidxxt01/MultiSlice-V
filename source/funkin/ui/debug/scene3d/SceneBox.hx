package funkin.ui.debug.scene3d;

#if FEATURE_FOXLITE
import flixel.util.FlxColor;
import foxlite.FoxModel;
import foxlite.FoxObject;
import foxlite.culling.BoundingBox;

/**
 * The box around everything an object shows, along the axes of the object.
 */
class SceneBox
{
  static final EDGES:Array<Int> = [0, 1, 2, 3, 4, 5, 6, 7, 0, 2, 1, 3, 4, 6, 5, 7, 0, 4, 1, 5, 2, 6, 3, 7];

  public final min:Array<Float> = [0, 0, 0];
  public final max:Array<Float> = [0, 0, 0];

  public final center:Array<Float> = [0, 0, 0];
  public var radius(default, null):Float = 0;
  public var empty(default, null):Bool = true;

  final corners:Array<Float> = [for (_ in 0...24) 0];
  final origin:Array<Float> = [0, 0, 0];
  var axes:Array<Float> = [];
  var inverse:Array<Float> = [];

  public function new() {}

  /**
   * Measures an object and what is in it. Returns whether it shows something.
   */
  public function measure(object:Null<FoxObject>):Bool
  {
    empty = true;
    if (object == null) return false;
    axes = SceneMath.basis(object);
    inverse = SceneMath.invert(axes);
    final position:Array<Float> = SceneMath.position(object);
    for (i in 0...3)
    {
      origin[i] = position[i];
      min[i] = Math.POSITIVE_INFINITY;
      max[i] = Math.NEGATIVE_INFINITY;
    }
    walk(object);
    if (empty) return false;
    finish();
    return true;
  }

  function walk(object:Dynamic):Void
  {
    if (object == null) return;
    if (Std.isOfType(object, FoxModel))
    {
      final model:FoxModel = cast object;
      for (mesh in model.meshes) if (mesh != null && mesh.bounds != null) include(model, mesh.bounds);
    }
    final children:Dynamic = Reflect.field(object, 'members');
    if (children != null && Std.isOfType(children, Array)) for (child in (children : Array<Dynamic>)) walk(child);
  }

  function include(model:FoxModel, bounds:BoundingBox):Void
  {
    if (!Math.isFinite(bounds.extents.x + bounds.extents.y + bounds.extents.z)) return;
    final raw = model.transform.rawData;
    for (corner in 0...8)
    {
      final x:Float = bounds.center.x + ((corner & 1) == 0 ? -bounds.extents.x : bounds.extents.x);
      final y:Float = bounds.center.y + ((corner & 2) == 0 ? -bounds.extents.y : bounds.extents.y);
      final z:Float = bounds.center.z + ((corner & 4) == 0 ? -bounds.extents.z : bounds.extents.z);
      final wx:Float = raw[0] * x + raw[4] * y + raw[8] * z + raw[12] - origin[0];
      final wy:Float = raw[1] * x + raw[5] * y + raw[9] * z + raw[13] - origin[1];
      final wz:Float = raw[2] * x + raw[6] * y + raw[10] * z + raw[14] - origin[2];
      for (i in 0...3)
      {
        final value:Float = inverse[i] * wx + inverse[3 + i] * wy + inverse[6 + i] * wz;
        if (value < min[i]) min[i] = value;
        if (value > max[i]) max[i] = value;
      }
    }
    empty = false;
  }

  function finish():Void
  {
    for (i in 0...3) center[i] = 0;
    for (corner in 0...8)
    {
      final x:Float = (corner & 1) == 0 ? min[0] : max[0];
      final y:Float = (corner & 2) == 0 ? min[1] : max[1];
      final z:Float = (corner & 4) == 0 ? min[2] : max[2];
      for (i in 0...3)
      {
        corners[corner * 3 + i] = origin[i] + axes[i] * x + axes[3 + i] * y + axes[6 + i] * z;
        center[i] += corners[corner * 3 + i] / 8;
      }
    }
    radius = 0;
    for (corner in 0...8)
    {
      var distance:Float = 0;
      for (i in 0...3) distance += Math.pow(corners[corner * 3 + i] - center[i], 2);
      radius = Math.max(radius, Math.sqrt(distance));
    }
  }

  /**
   * The lowest height that the box reaches in the world.
   */
  public function bottom():Float
  {
    var result:Float = Math.POSITIVE_INFINITY;
    for (corner in 0...8) result = Math.min(result, corners[corner * 3 + 1]);
    return result;
  }

  public function draw(canvas:EditorCanvas, view:EditorView, thickness:Float, color:FlxColor):Void
  {
    if (empty) return;
    var index:Int = 0;
    while (index < EDGES.length)
    {
      final a:Int = EDGES[index] * 3;
      final b:Int = EDGES[index + 1] * 3;
      view.line(canvas, corners[a], corners[a + 1], corners[a + 2], corners[b], corners[b + 1], corners[b + 2], thickness, color);
      index += 2;
    }
  }
}
#end
