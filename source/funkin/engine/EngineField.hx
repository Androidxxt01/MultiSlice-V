package funkin.engine;

enum abstract EngineFieldType(String) to String
{
  var BOOL = 'bool';
  var INT = 'int';
  var FLOAT = 'float';
  var TEXT = 'text';
  var COLOR = 'color';
  var CHOICE = 'choice';
}

/**
 * One value of the engine that the Engine Editor can change.
 */
typedef EngineField =
{
  var id:String;
  var section:String;
  var label:String;
  var description:String;
  var type:EngineFieldType;
  var factory:Dynamic;
  var read:Void->Dynamic;
  var write:Dynamic->Void;
  @:optional var min:Float;
  @:optional var max:Float;
  @:optional var step:Float;
  @:optional var choices:Array<String>;
}

/**
 * A player option that an engine can give a new default, lock or hide.
 */
typedef EngineOption =
{
  var key:String;
  var name:String;
  var type:EngineFieldType;
  @:optional var min:Float;
  @:optional var max:Float;
  @:optional var choices:Array<String>;
}
