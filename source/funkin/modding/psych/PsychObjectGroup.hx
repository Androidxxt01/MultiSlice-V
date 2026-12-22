package funkin.modding.psych;

import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.FlxSprite;

@:keep
class PsychObjectGroup
{
  public var members(get, never):Array<FlxBasic>;

  public var length(get, never):Int;

  public var visible(default, set):Bool = true;

  public var alpha(default, set):Float = 1;

  public var x(default, set):Float = 0;

  public var y(default, set):Float = 0;

  public var cameras(get, set):Array<FlxCamera>;

  public var camera(get, set):FlxCamera;

  final list:Void->Array<FlxBasic>;

  final owner:flixel.group.FlxGroup;

  final added:Array<FlxBasic> = [];

  final hidden:Array<FlxBasic> = [];

  final alphas:haxe.ds.ObjectMap<FlxBasic, Float> = new haxe.ds.ObjectMap();

  public function new(owner:flixel.group.FlxGroup, list:Void->Array<FlxBasic>)
  {
    this.owner = owner;
    this.list = list;
  }

  function get_members():Array<FlxBasic>
  {
    final result:Array<FlxBasic> = [for (object in list()) if (object != null) object];
    for (object in added) if (!result.contains(object)) result.push(object);
    return result;
  }

  function get_length():Int
    return members.length;

  public function add(object:FlxBasic):FlxBasic
  {
    if (object == null) return null;
    if (!list().contains(object) && !added.contains(object))
    {
      final cams = cameras;
      if (cams != null) object.cameras = cams;
      added.push(object);
    }
    var last:Int = -1;
    for (member in members)
      if (member != object) last = Std.int(Math.max(last, owner.members.indexOf(member)));
    final current:Int = owner.members.indexOf(object);
    if (last < 0) owner.add(object);
    else if (current < last)
    {
      if (current >= 0) owner.remove(object, true);
      owner.insert(current >= 0 ? last : last + 1, object);
    }
    return object;
  }

  public function insert(position:Int, object:FlxBasic):FlxBasic
  {
    if (object == null) return null;
    final before:Null<FlxBasic> = members[position];
    add(object);
    if (before != null && before != object)
    {
      owner.remove(object, true);
      owner.insert(Std.int(Math.max(0, owner.members.indexOf(before))), object);
    }
    return object;
  }

  public function remove(object:FlxBasic, ?splice:Bool):FlxBasic
  {
    added.remove(object);
    owner.remove(object, true);
    return object;
  }

  public function contains(object:FlxBasic):Bool
    return members.contains(object);

  public function indexOf(object:FlxBasic):Int
    return members.indexOf(object);

  public function iterator():Iterator<FlxBasic>
    return members.iterator();

  public function forEach(callback:FlxBasic->Void, ?recurse:Bool):Void
    for (object in members) callback(object);

  public function forEachAlive(callback:FlxBasic->Void, ?recurse:Bool):Void
    for (object in members) if (object.exists && object.alive) callback(object);

  public function forEachExists(callback:FlxBasic->Void, ?recurse:Bool):Void
    for (object in members) if (object.exists) callback(object);

  function set_visible(value:Bool):Bool
  {
    if (value == visible) return value;
    if (value)
    {
      for (object in hidden) object.visible = true;
      hidden.resize(0);
    }
    else
      for (object in members)
      {
        if (!object.visible) continue;
        hidden.push(object);
        object.visible = false;
      }
    return visible = value;
  }

  function set_alpha(value:Float):Float
  {
    final next:Float = Math.max(0, Math.min(1, value));
    for (object in members)
    {
      final sprite:Null<FlxSprite> = Std.downcast(object, FlxSprite);
      if (sprite == null) continue;
      if (alpha > 0) alphas.set(object, sprite.alpha / alpha);
      sprite.alpha = (alphas.get(object) ?? 1) * next;
    }
    return alpha = next;
  }

  function set_x(value:Float):Float
  {
    for (object in members) if (Std.isOfType(object, FlxObject)) (cast object : FlxObject).x += value - x;
    return x = value;
  }

  function set_y(value:Float):Float
  {
    for (object in members) if (Std.isOfType(object, FlxObject)) (cast object : FlxObject).y += value - y;
    return y = value;
  }

  function get_cameras():Array<FlxCamera>
    return members[0]?.cameras;

  function set_cameras(value:Array<FlxCamera>):Array<FlxCamera>
  {
    for (object in members) object.cameras = value;
    return value;
  }

  function get_camera():FlxCamera
    return members[0]?.camera;

  function set_camera(value:FlxCamera):FlxCamera
  {
    for (object in members) object.camera = value;
    return value;
  }
}
