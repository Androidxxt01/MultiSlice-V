# Compiled scripts (cppia)

A `.cppia` file is a Haxe script that was compiled before the game runs. It uses the same classes as `.hxc` scripts, but it is typed, the compiler finds mistakes before you open the game, and it runs much faster, so it suits heavy mods: custom states, big stages, effects that update every frame.

Compiled scripts work on Windows, Linux, macOS, Android and iOS. On iOS they run in the interpreter, because the system does not allow generated code. HTML5 does not load them.

## What you need

- Haxe 4.3 and the source code of MultiSlice, with its libraries installed (see [COMPILING.md](COMPILING.md)). You don't have to build the game.
- The cppia SDK, a small folder that lists the classes of the game. Each build of the game publishes it as `MultiSlice-cppia-SDK-Linux` and `MultiSlice-cppia-SDK-Android` in the files of the workflow run. Unzip it in `sdk/linux/release` or `sdk/android/release` inside the source code. If you build the game yourself on a computer, the SDK is made for you.

## Your first mod

From the folder of the source code:

```
haxe -cp scripts/cppia --run CppiaMod new mods/my-mod --name "My Mod"
haxe -cp scripts/cppia --run CppiaMod build mods/my-mod
```

`new` creates the mod with a module in `cppia-src`, and `build` compiles everything in `cppia-src` to `scripts/my-mod.cppia`. The game ignores `cppia-src`, so you can keep your code in the mod.

`watch` builds again each time you save a file. Press F5 in the game to reload the mods, without restarting it:

```
haxe -cp scripts/cppia --run CppiaMod watch mods/my-mod
```

`info scripts/my-mod.cppia` shows the script version a file was built for.

## Writing the classes

Extend the same classes as in a `.hxc` script: `Module`, `Song`, `Stage`, `MusicBeatState`, characters, note styles and so on. The game finds them by itself.

```haxe
import funkin.modding.events.ScriptEvent;
import funkin.modding.module.Module;
import funkin.play.PlayState;

class BounceModule extends Module
{
  public function new()
  {
    super("bounce");
  }

  override public function onBeatHit(event:SongTimeScriptEvent):Void
  {
    super.onBeatHit(event);
    if (PlayState.instance != null) PlayState.instance.camHUD.zoom += 0.02;
  }
}
```

A class can have two static functions the game calls by itself:

| Function | When |
| --- | --- |
| `onScriptLoad()` | after every compiled script is loaded, and again when this one is replaced |
| `onScriptUnload()` | before this script is unloaded or replaced, to remove listeners and timers it created |

Mods can't use `Type`, `Reflect`, `Sys` and a few other classes, the same as in `.hxc` scripts. The `import.hx` that `new` makes replaces `Type` and `Reflect` with the safe version of the game, `funkin.util.ReflectUtil`, in every class of the mod.

## Using the classes of another compiled script

A compiled script can use the classes of another one, from the same mod or from another mod. The game reads what each file needs and loads them in the right order, no matter how they are named. When a class is missing, the error says which one.

Tell the tool where the code of the other mod is, so it uses its classes without putting a copy of them in your file:

```
haxe -cp scripts/cppia --run CppiaMod build mods/my-mod --with mods/other-mod
```

## Calling compiled code from other scripts

From `.hxc` scripts, import the class by its name like any other. These helpers also work when the class may not be there:

```haxe
import funkin.modding.core.CppiaScripts;

var sum:Int = CppiaScripts.exists("MyMath") ? CppiaScripts.call("MyMath", "add", [1, 2]) : 0;
```

| Function | Result |
| --- | --- |
| `exists(name)` | whether a loaded script provides the class |
| `create(name, args)` | a new instance |
| `call(name, function, args)` | calls a static function |
| `hasFunction(name, function)` | whether that static function exists |
| `getField(name, field)` / `setField(name, field, value)` | reads or writes a static field |
| `list()` | every provided class |
| `listExtending(class)` / `listImplementing(interface)` | the provided classes with that parent or interface |
| `modules()` | the loaded files, with their classes, size, version and load time |

From Lua: `compiledClassExists(name)`, `callCompiled(name, function, {args})`, `getCompiledField(name, field)` and `setCompiledField(name, field, value)`.

## One file for each platform

Most scripts work everywhere. If yours uses something that only exists on phones, build it with the Android SDK and give it a tag:

```
haxe -cp scripts/cppia --run CppiaMod build mods/my-mod --target android
```

That makes `my-mod.android.cppia`, which is used on Android instead of `my-mod.cppia`. The tags are `windows`, `macos`, `linux`, `android`, `ios`, `desktop` and `mobile`.

## When something goes wrong

- Type `cppia` in the console to see which files are loaded, their classes and how long they took.
- "was built for script version ...": build it again with the source code and SDK of the version of the game you use.
- "in the binary cppia format": build it with the tool above. The game only loads the text format, because it has to check that a script does not use blocked classes.
- "mods are not allowed to use": the same classes blocked for `.hxc` scripts are blocked here.
