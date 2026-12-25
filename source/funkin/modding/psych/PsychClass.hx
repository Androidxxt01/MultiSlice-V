package funkin.modding.psych;

class PsychClass
{
  public static final NOT_FOUND:Dynamic = {};

  public final name:String;

  final native:Null<Class<Dynamic>>;

  final values:Map<String, Dynamic> = [];

  final getters:Map<String, Void->Dynamic> = [];

  final setters:Map<String, Dynamic->Void> = [];

  var fallback:Null<String->Dynamic> = null;

  var assign:Null<(String, Dynamic) -> Bool> = null;

  var constructor:Null<Array<Dynamic>->Dynamic> = null;

  public function new(name:String, ?native:Class<Dynamic>)
  {
    this.name = name;
    this.native = native;
  }

  public function value(field:String, content:Dynamic):PsychClass
  {
    values.set(field, content);
    return this;
  }

  public function getter(field:String, read:Void->Dynamic, ?write:Dynamic->Void):PsychClass
  {
    getters.set(field, read);
    if (write != null) setters.set(field, write);
    return this;
  }

  public function otherwise(read:String->Dynamic, ?write:(String, Dynamic) -> Bool):PsychClass
  {
    fallback = read;
    assign = write;
    return this;
  }

  /**
   * Lets scripts make objects of this class with `new`.
   */
  public function creates(build:Array<Dynamic>->Dynamic):PsychClass
  {
    constructor = build;
    return this;
  }

  public function canCreate():Bool
  {
    return constructor != null;
  }

  public function create(args:Array<Dynamic>):Dynamic
  {
    return constructor == null ? null : constructor(args);
  }

  public function get(field:String):Dynamic
  {
    final read:Null<Void->Dynamic> = getters.get(field);
    if (read != null) return read();
    if (values.exists(field)) return values.get(field);
    if (fallback != null)
    {
      final result:Dynamic = fallback(field);
      if (result != NOT_FOUND) return result;
    }
    return native == null ? null : Reflect.getProperty(native, field);
  }

  public function set(field:String, content:Dynamic):Void
  {
    final write:Null<Dynamic->Void> = setters.get(field);
    if (write != null)
    {
      write(content);
      return;
    }
    if (assign != null && assign(field, content)) return;
    if (!getters.exists(field) && !values.exists(field) && native != null && Type.getClassFields(native).contains(field))
    {
      Reflect.setProperty(native, field, content);
      return;
    }
    getters.remove(field);
    values.set(field, content);
  }

  public function toString():String
  {
    return name;
  }
}
