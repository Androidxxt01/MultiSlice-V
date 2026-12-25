package funkin.modding.psych;

import flixel.FlxBasic;
import flixel.FlxSprite;
import flixel.util.FlxSignal.FlxTypedSignal;

/**
 * The note groups of `PlayState` in Psych Engine (`notes`, `playerStrums`, `opponentStrums`, `strumLineNotes` and
 * `grpNoteSplashes`), made of the objects of this engine.
 */
@:keep
class PsychNoteGroup
{
  public var members(get, never):Array<Dynamic>;

  public var length(get, never):Int;

  public var visible(get, set):Bool;

  public var alpha(default, set):Float = 1;

  public var cameras(get, set):Array<flixel.FlxCamera>;

  public final memberAdded:FlxTypedSignal<Dynamic->Void> = new FlxTypedSignal<Dynamic->Void>();

  public final memberRemoved:FlxTypedSignal<Dynamic->Void> = new FlxTypedSignal<Dynamic->Void>();

  final list:Void->Array<Dynamic>;

  final layers:Void->Array<FlxBasic>;

  final insertion:FlxBasic->FlxBasic;

  final added:Array<Dynamic> = [];

  /**
   * @param list The objects of the group now.
   * @param layers The real groups that are drawn.
   * @param insertion Puts an object that a script made on the screen.
   */
  public function new(list:Void->Array<Dynamic>, layers:Void->Array<FlxBasic>, insertion:FlxBasic->FlxBasic)
  {
    this.list = list;
    this.layers = layers;
    this.insertion = insertion;
  }

  function get_members():Array<Dynamic>
    return added.length == 0 ? list() : list().concat(added);

  function get_length():Int
    return members.length;

  function get_visible():Bool
  {
    for (layer in layers()) if (layer != null && !layer.visible) return false;
    return true;
  }

  function set_visible(value:Bool):Bool
  {
    for (layer in layers()) if (layer != null) layer.visible = value;
    return value;
  }

  function set_alpha(value:Float):Float
  {
    for (item in members) if (Std.isOfType(item, FlxSprite)) (cast item : FlxSprite).alpha = value;
    return alpha = value;
  }

  function get_cameras():Array<flixel.FlxCamera>
    return layers()[0]?.cameras;

  function set_cameras(value:Array<flixel.FlxCamera>):Array<flixel.FlxCamera>
  {
    for (layer in layers()) if (layer != null) layer.cameras = value;
    return value;
  }

  static function isAlive(item:Dynamic):Bool
    return item != null && Reflect.getProperty(item, 'alive') != false;

  static function isShown(item:Dynamic):Bool
    return item != null && Reflect.getProperty(item, 'exists') != false;

  public function add(object:Dynamic):Dynamic
  {
    if (object == null || !Std.isOfType(object, FlxBasic) || members.contains(object)) return object;
    added.push(object);
    insertion(cast object);
    memberAdded.dispatch(object);
    return object;
  }

  public function insert(position:Int, object:Dynamic):Dynamic
    return add(object);

  public function remove(object:Dynamic, ?splice:Bool):Dynamic
  {
    if (added.remove(object))
    {
      flixel.FlxG.state.remove(cast object, true);
      memberRemoved.dispatch(object);
    }
    else if (Std.isOfType(object, FlxBasic)) (cast object : FlxBasic).kill();
    return object;
  }

  public function iterator():Iterator<Dynamic>
    return [for (item in members) if (item != null) item].iterator();

  public function keyValueIterator():KeyValueIterator<Int, Dynamic>
    return members.keyValueIterator();

  public function indexOf(item:Dynamic):Int
    return members.indexOf(item);

  public function contains(item:Dynamic):Bool
    return members.contains(item);

  public function countLiving():Int
    return [for (item in members) if (isAlive(item)) item].length;

  public function countDead():Int
    return [for (item in members) if (item != null && !isAlive(item)) item].length;

  public function getFirstAlive():Dynamic
    return Lambda.find(members, isAlive);

  public function getFirstExisting():Dynamic
    return Lambda.find(members, isShown);

  function each(callback:Dynamic->Void, wanted:Dynamic->Bool):Void
    for (item in members.copy()) if (item != null && wanted(item)) callback(item);

  public function forEach(callback:Dynamic->Void, ?recurse:Bool):Void
    each(callback, _ -> true);

  public function forEachExists(callback:Dynamic->Void, ?recurse:Bool):Void
    each(callback, isShown);

  public function forEachAlive(callback:Dynamic->Void, ?recurse:Bool):Void
    each(callback, isAlive);

  public function forEachDead(callback:Dynamic->Void, ?recurse:Bool):Void
    each(callback, item -> !isAlive(item));

  public function forEachOfType(type:Class<Dynamic>, callback:Dynamic->Void, ?recurse:Bool):Void
    each(callback, item -> Std.isOfType(item, type));

  public function sort(callback:Dynamic, ?order:Int):Void {}

  public function toString():String
    return 'PsychNoteGroup($length)';
}
