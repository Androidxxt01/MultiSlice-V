package funkin.ui.debug.scene3d;

#if (FEATURE_HAXEUI && FEATURE_FOXLITE)
import foxlite.FoxObject;
import funkin.data.scene3d.Scene3DData;
import funkin.graphics.scene3d.Scene3DInstance;

private typedef GrabbedObject =
{
  entry:Dynamic,
  isCamera:Bool,
  canResize:Bool,
  toLocal:Array<Float>,
  toLocalAxes:Array<Float>,
  position:Array<Float>,
  world:Array<Float>,
  axes:Array<Float>,
  scale:Array<Float>
}

/**
 * Moves, turns and resizes objects in the world, even the ones inside of others that are turned or resized.
 */
class Scene3DTransformer
{
  /**
   * The point that everything turns and grows around.
   */
  public final pivot:Array<Float> = [0, 0, 0];

  final grabbed:Array<GrabbedObject> = [];

  public function new() {}

  public var active(get, never):Bool;

  inline function get_active():Bool return grabbed.length > 0;

  /**
   * Remembers how the objects are now. What comes later is always counted from here.
   */
  public function begin(instance:Scene3DInstance, names:Array<String>, pivotPoint:Array<Float>):Void
  {
    grabbed.resize(0);
    for (i in 0...3) pivot[i] = pivotPoint[i];
    for (name in names)
    {
      if (name == Scene3DEditorState.CAMERA_ID)
      {
        final settings:Dynamic = Scene3DData.child(instance.data, 'camera');
        final position:Array<Float> = Scene3DData.vector(settings, 'position', 0);
        final angles:Array<Float> = Scene3DData.vector(settings, 'rotation', 0);
        grabbed.push({
          entry: settings,
          isCamera: true,
          canResize: false,
          toLocal: SceneMath.basis(null),
          toLocalAxes: SceneMath.basis(null),
          position: position,
          world: position.copy(),
          axes: SceneMath.fromCameraAngles(angles[0], angles[1], angles[2]),
          scale: [1, 1, 1]
        });
        continue;
      }
      final entry:Null<Dynamic> = Scene3DData.findObject(instance.data, name);
      final node:Null<FoxObject> = instance.get(name);
      if (entry == null || node == null || hasAncestorIn(instance, entry, names)) continue;
      final outer:Array<Float> = SceneMath.basis(node.parent);
      grabbed.push({
        entry: entry,
        isCamera: false,
        canResize: !Scene3DData.isLight(Scene3DData.string(entry, 'type', 'empty')),
        toLocal: SceneMath.invert(outer),
        toLocalAxes: SceneMath.invert(SceneMath.unitAxes(outer)),
        position: Scene3DData.vector(entry, 'position', 0),
        world: SceneMath.position(node),
        axes: SceneMath.unitAxes(SceneMath.basis(node)),
        scale: Scene3DData.vector(entry, 'scale', 1)
      });
    }
  }

  public function end():Void
  {
    grabbed.resize(0);
  }

  public static function hasAncestorIn(instance:Scene3DInstance, entry:Dynamic, names:Array<String>):Bool
  {
    var parent:String = Scene3DData.string(entry, 'parent', '');
    var guard:Int = 0;
    while (parent.length > 0 && guard++ < 64)
    {
      if (names.contains(parent)) return true;
      final next:Null<Dynamic> = Scene3DData.findObject(instance.data, parent);
      parent = next == null ? '' : Scene3DData.string(next, 'parent', '');
    }
    return false;
  }

  public function move(offset:Array<Float>):Void
  {
    for (object in grabbed) shift(object, offset);
  }

  public function turn(axis:Array<Float>, degrees:Float):Void
  {
    final rotation:Array<Float> = SceneMath.turn(axis, degrees);
    for (object in grabbed)
    {
      final around:Array<Float> = SceneMath.apply(rotation, [for (i in 0...3) object.world[i] - pivot[i]]);
      shift(object, [for (i in 0...3) pivot[i] + around[i] - object.world[i]]);
      final axes:Array<Float> = SceneMath.multiply(object.toLocalAxes, SceneMath.multiply(rotation, object.axes));
      final angles:Array<Float> = object.isCamera ? SceneMath.cameraAngles(axes) : SceneMath.angles(axes);
      object.entry.rotation = [for (value in angles) round(value)];
    }
  }

  public function resize(factors:Array<Float>):Void
  {
    final even:Bool = factors[0] == factors[1] && factors[1] == factors[2];
    for (object in grabbed)
    {
      if (even && grabbed.length > 1) shift(object, [for (i in 0...3) (object.world[i] - pivot[i]) * (factors[0] - 1)]);
      if (object.canResize) object.entry.scale = [for (i in 0...3) nonZero(object.scale[i] * factors[i])];
    }
  }

  static function shift(object:GrabbedObject, offset:Array<Float>):Void
  {
    final local:Array<Float> = SceneMath.apply(object.toLocal, offset);
    object.entry.position = [for (i in 0...3) round(object.position[i] + local[i])];
  }

  /**
   * Puts an object inside another, or outside of everything, without moving it in the world.
   */
  public static function setParent(instance:Scene3DInstance, name:String, parent:String):Void
  {
    final entry:Null<Dynamic> = Scene3DData.findObject(instance.data, name);
    final node:Null<FoxObject> = instance.get(name);
    if (entry == null) return;
    entry.parent = parent;
    if (node == null) return;
    final outer:Null<FoxObject> = parent.length > 0 ? instance.get(parent) : instance.root;
    final outerBasis:Array<Float> = SceneMath.basis(outer);
    final outerPosition:Array<Float> = SceneMath.position(outer);
    final world:Array<Float> = SceneMath.position(node);
    final basis:Array<Float> = SceneMath.basis(node);
    final local:Array<Float> = SceneMath.apply(SceneMath.invert(outerBasis), [for (i in 0...3) world[i] - outerPosition[i]]);
    final axes:Array<Float> = SceneMath.multiply(SceneMath.invert(SceneMath.unitAxes(outerBasis)), SceneMath.unitAxes(basis));
    final size:Array<Float> = SceneMath.lengths(basis);
    final outerSize:Array<Float> = SceneMath.lengths(outerBasis);
    entry.position = [for (value in local) round(value)];
    entry.rotation = [for (value in SceneMath.angles(axes)) round(value)];
    entry.scale = [for (i in 0...3) nonZero(size[i] / Math.max(0.0001, outerSize[i]))];
  }

  static function nonZero(value:Float):Float
  {
    final rounded:Float = Math.round(value * 1000) / 1000;
    return Math.abs(rounded) < 0.001 ? (value < 0 ? -0.001 : 0.001) : rounded;
  }

  public static function round(value:Float):Float
  {
    return Math.round(value * 100) / 100;
  }
}
#end
