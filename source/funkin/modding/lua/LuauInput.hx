package funkin.modding.lua;

#if FEATURE_LUAU
import flixel.input.keyboard.FlxKey;
import hxluau.LuauState;
import openfl.events.KeyboardEvent;
import openfl.events.MouseEvent;

using StringTools;

/**
 * Tells the `UserInputService` of the Luau scripts about the keyboard and the mouse.
 */
class LuauInput
{
  static final NAMES:Map<String, String> = [
    'ENTER' => 'Return',
    'SHIFT' => 'LeftShift',
    'CONTROL' => 'LeftControl',
    'ALT' => 'LeftAlt',
    'CAPSLOCK' => 'CapsLock',
    'PAGEUP' => 'PageUp',
    'PAGEDOWN' => 'PageDown',
    'PLUS' => 'Equals',
    'LBRACKET' => 'LeftBracket',
    'RBRACKET' => 'RightBracket',
    'BACKSLASH' => 'BackSlash',
    'GRAVEACCENT' => 'Backquote',
    'NUMPADPLUS' => 'KeypadPlus',
    'NUMPADMINUS' => 'KeypadMinus',
    'NUMPADMULTIPLY' => 'KeypadMultiply',
    'NUMPADPERIOD' => 'KeypadPeriod',
    'NUMPADSLASH' => 'KeypadDivide',
    'NUMPADENTER' => 'KeypadEnter'
  ];

  static final states:Array<LuauState> = [];

  public static function add(state:LuauState):Void
  {
    if (states.contains(state)) return;
    states.push(state);
    if (states.length > 1) return;
    FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
    FlxG.stage.addEventListener(KeyboardEvent.KEY_UP, onKeyUp);
    FlxG.stage.addEventListener(MouseEvent.MOUSE_DOWN, onMouseDown);
    FlxG.stage.addEventListener(MouseEvent.MOUSE_UP, onMouseUp);
  }

  public static function remove(state:LuauState):Void
  {
    if (!states.remove(state) || states.length > 0) return;
    FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
    FlxG.stage.removeEventListener(KeyboardEvent.KEY_UP, onKeyUp);
    FlxG.stage.removeEventListener(MouseEvent.MOUSE_DOWN, onMouseDown);
    FlxG.stage.removeEventListener(MouseEvent.MOUSE_UP, onMouseUp);
  }

  /**
   * The name that Roblox gives to a key, or an empty text.
   */
  public static function nameOf(code:Int):String
  {
    final name:Null<String> = FlxKey.toStringMap.get(code);
    if (name == null) return '';
    final other:Null<String> = NAMES.get(name);
    if (other != null) return other;
    if (name.startsWith('NUMPAD')) return 'Keypad${capital(name.substr(6))}';
    return capital(name);
  }

  static function capital(name:String):String
  {
    return name.length == 0 ? '' : name.charAt(0) + name.substr(1).toLowerCase();
  }

  static function send(kind:String, key:String, type:String):Void
  {
    if (key.length == 0) return;
    for (state in states.copy()) if (!state.closed) state.fireInput(kind, key, type, FlxG.mouse.gameX, FlxG.mouse.gameY);
  }

  static function onKeyDown(event:KeyboardEvent):Void
  {
    send('Begin', nameOf(event.keyCode), 'Keyboard');
  }

  static function onKeyUp(event:KeyboardEvent):Void
  {
    send('End', nameOf(event.keyCode), 'Keyboard');
  }

  static function onMouseDown(_:MouseEvent):Void
  {
    send('Begin', 'MouseButton1', 'MouseButton1');
  }

  static function onMouseUp(_:MouseEvent):Void
  {
    send('End', 'MouseButton1', 'MouseButton1');
  }
}
#end
