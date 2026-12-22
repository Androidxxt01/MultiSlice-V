package funkin.modding.rules;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import funkin.data.event.SongEventRegistry;
import funkin.data.song.SongData.SongEventData;
import funkin.modding.core.ModScope;
import funkin.modding.events.ScriptEvent;
import funkin.play.PlayState;
import funkin.play.notes.NoteSprite;
import polymod.Polymod;
import polymod.mods.ModRules;

using StringTools;

class GameRules
{
  public static final FOLDER:String = 'data/rules';

  static final EVENT_NAMES:Map<String, String> = [
    'SONG_BEAT_HIT' => 'beat',
    'SONG_STEP_HIT' => 'step',
    'NOTE_GHOST_MISS' => 'ghostMiss',
    'NOTE_HOLD_HIT' => 'holdHit',
    'NOTE_HOLD_DROP' => 'holdDrop',
    'COUNTDOWN_STEP' => 'countdown',
    'KEY_DOWN' => 'key',
    'KEY_UP' => 'keyUp',
    'STATE_CHANGE_END' => 'screen'
  ];

  static final objects:Map<String, FlxSprite> = [];

  static final showing:Map<String, Int> = [];

  static final hasSongs:Map<String, Bool> = [];

  static final lastTicks:Map<String, Float> = [];

  static final globals:Map<String, Dynamic> = [];

  static var currentEvent:Null<ScriptEvent> = null;

  static var ready:Bool = false;

  static var loaded:Int = 0;

  static var showCount:Int = 0;

  public static function init():Void
  {
    if (ready) return;
    ready = true;

    ModRules.allow = canRun;
    ModRules.setGlobals(readGlobals);
    globals.set('random', HScript.random);
    globals.set('randomInt', HScript.randomInt);
    globals.set('chance', HScript.chance);
    globals.set('saved', HScript.load);
    globals.set('exists', HScript.exists);
    addActions();
    FlxG.signals.preStateSwitch.add(restart);
  }

  public static function reload():Void
  {
    init();
    ModRules.clear();
    hasSongs.clear();
    loaded = 0;

    final fileSystem = Polymod.getFileSystem();
    if (fileSystem == null) return;
    for (mod in Polymod.getLoadedMods())
    {
      if (mod.modPath == null) continue;
      final folder:String = haxe.io.Path.join([mod.modPath, FOLDER]);
      if (fileSystem.exists(folder) && fileSystem.isDirectory(folder))
      {
        final files:Array<String> = fileSystem.readDirectoryRecursive(folder).filter(file -> file.toLowerCase().endsWith('.json'));
        files.sort(Reflect.compare);
        for (file in files)
        {
          final text:Null<String> = fileSystem.getFileContent(haxe.io.Path.join([folder, file]));
          if (text != null) loaded += ModRules.load(text, '${mod.id}/$FOLDER/$file', mod.id);
        }
      }
      hasSongs.set(mod.id, fileSystem.isDirectory(haxe.io.Path.join([mod.modPath, 'gameplay/songs'])));
    }
  }

  public static function restart():Void
  {
    for (id in [for (key in objects.keys()) key]) removeObject(id);
    showing.clear();
    lastTicks.clear();
    if (loaded > 0) ModRules.restart();
  }

  static function canRun(owner:Null<String>):Bool
  {
    if (owner == null || !HScript.inGame() || hasSongs.get(owner) != true || ModScope.isGlobal(owner)) return true;
    return owner == ModScope.songOwner(PlayState.instance.currentSong?.id);
  }

  public static function eventName(type:String):String
  {
    final known:Null<String> = EVENT_NAMES.get(type);
    if (known != null) return known;
    final words:Array<String> = type.toLowerCase().split('_');
    return words[0] + [for (word in words.slice(1)) word.charAt(0).toUpperCase() + word.substr(1)].join('');
  }

  static function alreadyRan(type:String):Bool
  {
    final now:Float = FlxG.game.ticks;
    if (lastTicks.get(type) == now) return true;
    lastTicks.set(type, now);
    return false;
  }

  public static function onEvent(event:ScriptEvent):Void
  {
    if (loaded == 0) return;
    final before:Null<ScriptEvent> = currentEvent;
    currentEvent = event;
    handle(event);
    currentEvent = before;
  }

  static function handle(event:ScriptEvent):Void
  {
    switch (event.type)
    {
      case UPDATE:
        if ((FlxG.state.subState != null && !FlxG.state.persistentUpdate) || alreadyRan('update')) return;
        final elapsed:Float = (cast event : UpdateScriptEvent).elapsed;
        ModRules.update(elapsed);
        ModRules.fire('update', elapsed);

      case SONG_BEAT_HIT:
        if (alreadyRan('beat')) return;
        final beat:Int = (cast event : SongTimeScriptEvent).beat;
        ModRules.fire('beat', beat);
        if (beat % Std.int(Math.max(1, Conductor.instance.timeSignatureNumerator)) == 0) ModRules.fire('section', Conductor.instance.currentMeasure);

      case SONG_STEP_HIT:
        if (!alreadyRan('step')) ModRules.fire('step', (cast event : SongTimeScriptEvent).step);

      case NOTE_HIT:
        final hit:HitNoteScriptEvent = cast event;
        final values:Dynamic = noteValues(hit.note);
        values.judgement = hit.judgement;
        final player:Bool = values.player;
        ModRules.fire(player ? 'noteHit' : 'opponentHit', values.direction, values);
        if (player && hit.comboCount > 0) ModRules.fire('combo', hit.comboCount, values);

      case NOTE_MISS:
        final values:Dynamic = noteValues((cast event : NoteScriptEvent).note);
        ModRules.fire('noteMiss', values.direction, values);

      case NOTE_GHOST_MISS:
        final direction:String = (cast event : GhostMissNoteScriptEvent).dir.name;
        ModRules.fire('ghostMiss', direction, {direction: direction});

      case SONG_EVENT:
        final data:SongEventData = (cast event : SongEventScriptEvent).eventData;
        ModRules.fire('event', data.eventKind, eventValues(data));

      case CUSTOM_EVENT:
        final custom:CustomEventScriptEvent = cast event;
        final values:Dynamic = eventValues(custom.eventData);
        values.progress = custom.progress;
        values.eased = custom.eased;
        ModRules.fire('customEvent', custom.name, values);

      case COUNTDOWN_STEP:
        final value:Dynamic = switch ((cast event : CountdownScriptEvent).step)
        {
          case THREE: 3;
          case TWO: 2;
          case ONE: 1;
          case GO: 'go';
          default: null;
        };
        if (value != null) ModRules.fire('countdown', value);

      case KEY_DOWN | KEY_UP:
        final key:Null<String> = flixel.input.keyboard.FlxKey.toStringMap.get((cast event : KeyboardInputScriptEvent).keyEvent.keyCode);
        ModRules.fire(eventName(event.type), key == null ? '' : key.toLowerCase());

      case SONG_RETRY:
        restart();
        ModRules.fire('songRetry');

      case SONG_LOADED:
        ModRules.fire('songLoaded', (cast event : SongLoadScriptEvent).id);

      case STATE_CHANGE_END:
        ModRules.fire('screen', screenName());

      default:
        ModRules.fire(eventName(event.type));
    }
  }

  static function noteValues(note:NoteSprite):Dynamic
  {
    return {
      direction: note.direction.name,
      kind: note.kind ?? '',
      player: note.noteData.getMustHitNote(),
      time: note.strumTime / Constants.MS_PER_SEC,
      length: note.length / Constants.MS_PER_SEC
    };
  }

  static function eventValues(data:SongEventData):Dynamic
  {
    final result:Dynamic = {};
    if (Reflect.isObject(data.value) && !Std.isOfType(data.value, String) && !Std.isOfType(data.value, Array))
    {
      for (field in Reflect.fields(data.value)) Reflect.setField(result, field, Reflect.field(data.value, field));
    }
    else
      result.data = data.value;
    result.name = data.eventKind;
    return result;
  }

  static function screenName():String
  {
    final name:String = Type.getClassName(Type.getClass(FlxG.state)) ?? '';
    return name.substr(name.lastIndexOf('.') + 1);
  }

  static function readGlobals():Map<String, Dynamic>
  {
    final play:Null<PlayState> = PlayState.instance;
    final stage = HScript.stage();
    globals.set('beat', Conductor.instance.currentBeat);
    globals.set('step', Conductor.instance.currentStep);
    globals.set('section', Conductor.instance.currentMeasure);
    globals.set('bpm', Conductor.instance.bpm);
    globals.set('seconds', Conductor.instance.songPosition / Constants.MS_PER_SEC);
    globals.set('health', HScript.health() / Constants.HEALTH_MAX * 100);
    globals.set('combo', HScript.combo());
    globals.set('misses', HScript.misses());
    globals.set('score', HScript.score());
    globals.set('accuracy', Math.round(HScript.accuracy() * 10000) / 100);
    globals.set('botplay', HScript.botplay());
    globals.set('playing', HScript.inGame());
    globals.set('song', play?.currentSong?.id ?? '');
    globals.set('difficulty', play?.currentDifficulty ?? '');
    globals.set('variation', play?.currentVariation ?? '');
    globals.set('stage', stage?.id ?? '');
    globals.set('bf', HScript.bf()?.characterId ?? '');
    globals.set('dad', HScript.dad()?.characterId ?? '');
    globals.set('gf', HScript.gf()?.characterId ?? '');
    globals.set('screen', screenName());
    globals.set('mobile', #if mobile true #else false #end);
    return globals;
  }

  static function cameraOf(name:Null<String>):FlxCamera
  {
    return switch ((name ?? 'game').toLowerCase())
    {
      case 'hud', 'camhud': HScript.camHUD();
      case 'game', 'camgame', 'camera': HScript.camGame();
      default: throw 'There is no camera called "$name", use "game" or "hud"';
    }
  }

  static function targetOf(name:String):Dynamic
  {
    final own:Null<FlxSprite> = objects.get(name);
    if (own != null) return own;
    switch (name.toLowerCase())
    {
      case 'hud', 'game', 'camera':
        return cameraOf(name);
      default:
    }
    final target:Dynamic = HScript.character(name) ?? HScript.stage()?.getNamedProp(name);
    if (target == null) throw 'There is nothing called "$name" on the screen';
    return target;
  }

  static function spriteOf(name:String):FlxSprite
  {
    final target:Dynamic = targetOf(name);
    if (!Std.isOfType(target, FlxSprite)) throw '"$name" is not an image, a text or a character';
    return target;
  }

  static function removeObject(id:String):Bool
  {
    final object:Null<FlxSprite> = objects.get(id);
    if (object == null) return false;
    objects.remove(id);
    showing.remove(id);
    FlxTween.cancelTweensOf(object);
    HScript.remove(object, true);
    return true;
  }

  static function place(object:FlxSprite, args:ModRuleArgs, centerY:Bool):Void
  {
    final scale:Float = args.float('scale', 1);
    if (args.has('scale'))
    {
      object.scale.set(scale, scale);
      object.updateHitbox();
    }
    object.x = args.has('x') ? args.float('x', 0) : (FlxG.width - object.width) / 2;
    object.y = args.has('y') ? args.float('y', 0) : (centerY ? (FlxG.height - object.height) / 2 : FlxG.height * 0.7);
    object.alpha = args.float('alpha', 1);
    object.angle = args.float('angle', 0);
  }

  static function show(object:FlxSprite, args:ModRuleArgs, camera:String):Void
  {
    final id:String = args.string('id') ?? '#${showCount++}';
    removeObject(id);
    objects.set(id, object);
    final onStage:Bool = args.string('camera', camera).toLowerCase() == 'game';
    if (onStage)
    {
      object.scrollFactor.set(args.float('scroll', 1), args.float('scroll', 1));
      HScript.add(object, Std.int(args.float('layer', 1500)));
    }
    else
    {
      object.scrollFactor.set();
      object.cameras = [cameraOf('hud')];
      object.zIndex = Std.int(args.float('layer', 1500));
      FlxG.state.add(object);
    }
    keepFor(id, object, args);
  }

  static function keepFor(id:String, object:FlxSprite, args:ModRuleArgs):Void
  {
    final turn:Int = ++showCount;
    showing.set(id, turn);
    final seconds:Float = args.float('for', 0);
    if (seconds <= 0) return;
    final hide:Float = Math.min(0.25, seconds / 2);
    HScript.wait(seconds - hide, () ->
    {
      if (showing.get(id) != turn) return;
      HScript.tween(object, {alpha: 0}, hide, 'linear', () -> if (showing.get(id) == turn) removeObject(id));
    });
  }

  static function words(value:Dynamic):Array<String>
  {
    return [for (word in Std.string(value ?? '').split(' ')) if (word.length > 0) word];
  }

  static function needsGame():PlayState
  {
    final play:Null<PlayState> = PlayState.instance;
    if (play == null) throw 'This only works in a song';
    return play;
  }

  static function addActions():Void
  {
    addObjectActions();
    addScreenActions();
    addGameActions();
  }

  static function addObjectActions():Void
  {
    ModRules.action('text', (value, args) ->
    {
      final id:Null<String> = args.string('id');
      final content:String = Std.string(value ?? '');
      final old:Null<FlxSprite> = id == null ? null : objects.get(id);
      if (id != null && Std.isOfType(old, FlxText))
      {
        final label:FlxText = cast old;
        FlxTween.cancelTweensOf(label);
        if (label.text != content) label.text = content;
        if (args.has('color')) label.color = HScript.color(args.string('color'));
        place(label, args, false);
        keepFor(id, label, args);
        return;
      }
      final label:FlxText = HScript.text(0, 0, content, Std.int(args.float('size', 32)), args.float('width', 0), args.string('font', 'ui/fonts/VCR OSD Mono'));
      label.color = HScript.color(args.string('color', '#FFFFFF'));
      label.setBorderStyle(OUTLINE, 0xFF000000, 2);
      place(label, args, false);
      show(label, args, 'hud');
    });
    ModRules.action('image', (value, args) ->
    {
      final key:String = Std.string(value);
      final play:Null<String> = args.string('play');
      final object = play == null ? HScript.sprite(0, 0, key) : HScript.animated(0, 0, key,
        [{name: play, prefix: play, fps: args.float('fps', 24), loop: args.bool('loop', true)}], play);
      place(object, args, true);
      show(object, args, 'hud');
    });
    ModRules.action('box', (value, args) ->
    {
      final object = HScript.rect(0, 0, Std.int(args.float('width', FlxG.width)), Std.int(args.float('height', FlxG.height)),
        HScript.color(Std.string(value ?? '#000000')));
      place(object, args, true);
      show(object, args, 'hud');
    });
    ModRules.action('remove', (value, _) -> removeObject(Std.string(value)));
    ModRules.action('hide', (value, _) -> spriteOf(Std.string(value)).visible = false);
    ModRules.action('show', (value, _) -> spriteOf(Std.string(value)).visible = true);
    ModRules.action('tint', (value, args) -> spriteOf(Std.string(value)).color = HScript.color(args.string('to', '#FFFFFF')));
    ModRules.action('move', (value, args) ->
    {
      final target:Dynamic = targetOf(Std.string(value));
      final changes:Dynamic = {};
      for (field in ['x', 'y', 'alpha', 'angle'])
        if (args.has(field)) Reflect.setField(changes, field, args.float(field, 0));
      if (args.has('byX')) changes.x = target.x + args.float('byX', 0);
      if (args.has('byY')) changes.y = target.y + args.float('byY', 0);
      if (args.has('scale') && Std.isOfType(target, FlxSprite))
      {
        Reflect.setField(changes, 'scale.x', args.float('scale', 1));
        Reflect.setField(changes, 'scale.y', args.float('scale', 1));
      }
      if (Reflect.fields(changes).length == 0) throw '"move" needs x, y, byX, byY, scale, alpha or angle';
      HScript.tween(target, changes, Math.max(0.001, args.float('time', 0)), args.string('ease', 'quadOut'));
    });
  }

  static function addScreenActions():Void
  {
    ModRules.action('shake', (value, args) -> HScript.shake(args.toFloat(value, 0.01), args.float('time', 0.2), cameraOf(args.string('camera'))));
    ModRules.action('flash', (value, args) -> HScript.flash(HScript.color(Std.string(value ?? '#FFFFFF')), args.float('time', 0.5),
      cameraOf(args.string('camera'))));
    ModRules.action('fade', (value, args) -> HScript.fade(HScript.color(Std.string(value ?? '#000000')), args.float('time', 0.5), args.bool('back'),
      cameraOf(args.string('camera'))));
    ModRules.action('zoom', (value, args) -> HScript.zoom(args.toFloat(value, 1), args.float('time', 0), args.string('ease', 'quadOut'),
      cameraOf(args.string('camera'))));
    ModRules.action('bop', (value, args) -> HScript.setBop(args.toFloat(value, 1.015), Std.int(args.float('every', 4))));
    ModRules.action('focus', (value, args) ->
    {
      final ease:String = args.string('ease', 'quadOut');
      if (args.has('x') || args.has('y')) HScript.focusOn(args.float('x', 0), args.float('y', 0), args.float('time', 0.5), ease);
      else if (value == null) HScript.resetCamera();
      else
        HScript.focusCharacter(value, args.float('time', 0.5), ease);
    });
    ModRules.action('shader', (value, args) ->
    {
      final target:Dynamic = targetOf(args.string('target', 'game'));
      if (value == null || Std.string(value) == 'none')
      {
        HScript.clearShaders(target);
        return;
      }
      final shader = HScript.shader(Std.string(value));
      if (shader == null) throw 'There is no shader called "$value"';
      final values:Dynamic = args.get('values');
      if (values != null) HScript.setShaderValues(shader, values);
      HScript.applyShader(target, shader);
    });
    ModRules.action('sound', (value, args) -> HScript.sound(Std.string(value), args.float('volume', 1)));
    ModRules.action('music', (value, args) -> HScript.music(Std.string(value), args.float('volume', 1), args.bool('loop', true)));
    ModRules.action('log', (value, _) -> HScript.print(value));
  }

  static function addGameActions():Void
  {
    ModRules.action('anim', (value, args) ->
    {
      final parts:Array<String> = words(value);
      final who:String = parts.length > 1 || args.has('name') ? parts[0] : 'bf';
      final name:String = args.string('name') ?? parts[parts.length - 1];
      final own:Null<FlxSprite> = objects.get(who);
      if (own != null) own.animation.play(name, true);
      else if (!HScript.playAnim(who, name)) throw 'There is no character called "$who"';
    });
    ModRules.action('character', (value, args) ->
    {
      if (!MultiSlice.changeCharacter(args.string('who', 'dad'), Std.string(value))) throw 'Could not change to the character "$value"';
    });
    ModRules.action('health', (value, args) -> HScript.setHealth(args.toFloat(value, 50) / 100 * Constants.HEALTH_MAX));
    ModRules.action('heal', (value, args) -> HScript.addHealth(args.toFloat(value, 5) / 100 * Constants.HEALTH_MAX));
    ModRules.action('hurt', (value, args) -> HScript.addHealth(-args.toFloat(value, 5) / 100 * Constants.HEALTH_MAX));
    ModRules.action('score', (value, args) -> HScript.addScore(Std.int(args.toFloat(value, 0))));
    ModRules.action('speed', (value, args) -> HScript.setScrollSpeed(args.toFloat(value, 1), args.float('time', 0), args.string('ease', 'quadOut'),
      args.string('who', 'both')));
    ModRules.action('event', (value, args) ->
    {
      needsGame();
      SongEventRegistry.handleEvent(new SongEventData(Conductor.instance.songPosition, Std.string(value), args.get('value')));
    });
    ModRules.action('save', (value, args) -> HScript.save(Std.string(value), args.get('to')));
    ModRules.action('cancel', (_, _) -> if (currentEvent != null && currentEvent.cancelable) currentEvent.cancelEvent());
    ModRules.action('endSong', (_, _) -> needsGame().endSong(true));
  }
}
