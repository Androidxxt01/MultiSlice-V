package funkin.input;

import flixel.input.FlxInput.FlxInputState;
import flixel.input.actions.FlxActionInput.FlxInputDeviceID;
import flixel.input.actions.FlxActionInputDigital.FlxActionInputDigitalGamepad;
import flixel.input.gamepad.FlxGamepadInputID;

/**
 * `FlxActionInputDigitalGamepad` calls `press()`/`release()` on its internal `FlxInput`, but never
 * calls `update()` on it.
 *
 * With `FlxInput.keepQuickPresses` enabled, `release()` defers the release while the press has not
 * been seen by an update yet (`releasePending`). Because this input is never updated, a button
 * held for a single poll stays in `JUST_PRESSED` forever, and every `*_P` getter keeps returning
 * true.
 *
 * Advancing the internal input once before `super.update()` lets `release()` settle the state on
 * the same poll, so `JUST_PRESSED` lasts a single frame and never sticks.
 */
class FunkinActionInputGamepad extends FlxActionInputDigitalGamepad
{
  public function new(inputID:FlxGamepadInputID, trigger:FlxInputState, gamepadID:Int = FlxInputDeviceID.FIRST_ACTIVE)
  {
    super(inputID, trigger, gamepadID);
  }

  override public function update():Void
  {
    @:privateAccess
    input.update();
    super.update();
  }
}
