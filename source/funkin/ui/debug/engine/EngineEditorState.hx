package funkin.ui.debug.engine;

#if FEATURE_HAXEUI
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.engine.EngineConfig;
import funkin.engine.EngineField;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.ui.debug.EditorUI;
import funkin.util.file.FileUtil;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;
import haxe.ui.focus.FocusManager;
import openfl.net.FileFilter;

/**
 * Edits the engine itself: identity, gameplay rules, HUD, screens and player options.
 * Saves to a mod's `data/engine.json` or exports `EngineDefaults.hx` to build the changes into the engine.
 */
class EngineEditorState extends UIState
{
  static final PANEL_WIDTH:Int = 560;

  static final SOURCE_FILE:String = 'source/funkin/engine/EngineDefaults.hx';

  /**
   * The values being edited, kept while testing the game.
   */
  static var pending:Null<Map<String, Dynamic>> = null;

  static var lastSection:String = 'identity';

  static var lastMod:String = '';

  var values:Map<String, Dynamic>;

  var saved:String = '';

  var section:String = lastSection;

  var syncing:Bool = false;

  var exitArmed:Bool = false;

  var camPreview:FunkinCamera;

  var camUI:FunkinCamera;

  var preview:FlxTypedGroup<FlxSprite>;

  var sectionDropDown:DropDown;

  var modDropDown:DropDown;

  var fields:VBox;

  var statusLabel:Label;

  var previewDirty:Bool = true;

  public function new()
  {
    super();
    values = pending ?? EngineConfig.snapshot();
    pending = null;
  }

  override public function create():Void
  {
    FlxG.sound.music?.stop();

    final camBackground:FunkinCamera = new FunkinCamera('engineEditorBackground');
    camBackground.bgColor = 0xFF101018;
    camPreview = new FunkinCamera('engineEditorPreview', PANEL_WIDTH, 0, FlxG.width - PANEL_WIDTH, FlxG.height);
    camPreview.bgColor = 0xFF1A1A2A;
    camUI = new FunkinCamera('engineEditorUI');
    camUI.bgColor.alpha = 0;
    FlxG.cameras.reset(camBackground);
    FlxG.cameras.add(camPreview, false);
    FlxG.cameras.add(camUI, true);
    FlxG.cameras.setDefaultDrawTarget(camBackground, false);
    FlxG.cameras.setDefaultDrawTarget(camUI, true);

    super.create();

    root.cameras = [camUI];
    root.scrollFactor.set();

    preview = new FlxTypedGroup<FlxSprite>();
    preview.cameras = [camPreview];
    add(preview);

    buildPanel();
    saved = EngineConfig.toJson(values);
    showSection(section);

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - 230, FlxG.height - 160, FlxColor.WHITE, exitEditor, 0.5);
    #end

    Cursor.show();
  }

  function buildPanel():Void
  {
    final scroll:ScrollView = new ScrollView();
    scroll.width = PANEL_WIDTH;
    scroll.height = FlxG.height;
    scroll.percentContentWidth = 100;
    if (funkin.ui.haxeui.HaxeUITouch.enabled) scroll.scrollMode = haxe.ui.constants.ScrollMode.INERTIAL;
    scroll.cameras = [camUI];
    scroll.scrollFactor.set();
    add(scroll);

    final panel:VBox = new VBox();
    panel.percentWidth = 100;
    panel.customStyle.paddingLeft = 8;
    panel.customStyle.paddingRight = 8;
    panel.customStyle.paddingTop = 8;
    panel.customStyle.paddingBottom = 8;
    scroll.addComponent(panel);

    panel.addComponent(EditorUI.title('Engine Editor'));
    panel.addComponent(EditorUI.wrapLabel('Change how ${EngineConfig.name} itself looks and plays. Save to a mod to share it, or export the code to build it into the engine.'));

    sectionDropDown = new DropDown();
    sectionDropDown.percentWidth = 100;
    for (id in EngineConfig.SECTIONS)
      sectionDropDown.dataSource.add({id: id, text: EngineConfig.SECTION_NAMES.get(id) ?? id});
    funkin.ui.haxeui.HaxeUITouch.applyTouchSize(sectionDropDown);
    sectionDropDown.onChange = _ -> if (!syncing) showSection(EditorUI.selectedId(sectionDropDown, section));
    panel.addComponent(EditorUI.labeled('Section', sectionDropDown));

    final mods:Array<String> = modIds();
    modDropDown = EditorUI.dropDown(mods.length > 0 ? mods : ['(no mods loaded)']);
    if (lastMod.length > 0) EditorUI.select(modDropDown, lastMod);
    modDropDown.onChange = _ -> lastMod = EditorUI.selectedId(modDropDown, lastMod);
    panel.addComponent(EditorUI.labeled('Mod', modDropDown));

    final saveRow:HBox = EditorUI.row();
    saveRow.addComponent(EditorUI.button('Save to Mod', saveToMod));
    saveRow.addComponent(EditorUI.button('Export Code', exportCode));
    panel.addComponent(saveRow);

    final fileRow:HBox = EditorUI.row();
    fileRow.addComponent(EditorUI.button('Open', openFile));
    fileRow.addComponent(EditorUI.button('Save File', saveFile));
    fileRow.addComponent(EditorUI.button('Apply', applyNow));
    fileRow.addComponent(EditorUI.button('Test', testGame));
    panel.addComponent(fileRow);

    final resetRow:HBox = EditorUI.row();
    resetRow.addComponent(EditorUI.button('Reset Section', resetSection));
    resetRow.addComponent(EditorUI.button('Code Defaults', resetAll));
    resetRow.addComponent(EditorUI.button('Reload', reloadFromFiles));
    panel.addComponent(resetRow);

    fields = new VBox();
    fields.percentWidth = 100;
    panel.addComponent(fields);

    panel.addComponent(EditorUI.wrapLabel('Ctrl+S saves to the mod, Ctrl+E exports the code, Ctrl+T tests, Esc leaves. "Apply" and "Test" use the changes without saving; open the editor again from the debug menu to keep editing.'));
    statusLabel = EditorUI.wrapLabel('');
    statusLabel.customStyle.marginTop = 6;
    panel.addComponent(statusLabel);
  }

  function showSection(id:String):Void
  {
    section = id;
    lastSection = id;
    syncing = true;
    EditorUI.select(sectionDropDown, id);
    syncing = false;
    rebuildFields();
    previewDirty = true;
  }

  function rebuildFields():Void
  {
    fields.removeAllComponents();
    if (section == 'options')
    {
      buildOptions();
      return;
    }
    fields.addComponent(EditorUI.title(EngineConfig.SECTION_NAMES.get(section) ?? section));
    for (entry in EngineConfig.fields())
    {
      if (entry.section != section) continue;
      fields.addComponent(fieldEditor(entry));
      final description:Label = EditorUI.wrapLabel(entry.description);
      description.customStyle.fontSize = 11;
      description.customStyle.color = 0xA0A0B8;
      description.customStyle.marginBottom = 4;
      fields.addComponent(description);
    }
  }

  function fieldEditor(entry:EngineField):HBox
  {
    final current:Dynamic = values.get(entry.id) ?? entry.factory;
    return switch (entry.type)
    {
      case BOOL:
        final box:CheckBox = EditorUI.check('', current == true, value -> change(entry.id, value));
        EditorUI.labeled(entry.label, box, 170);
      case INT | FLOAT:
        final precision:Int = entry.type == INT ? 0 : 2;
        final stepper:NumberStepper = EditorUI.stepper(current, entry.min ?? -1000000, entry.max ?? 1000000, entry.step ?? 1, precision);
        stepper.onChange = _ -> if (!syncing)
        {
          final number:Float = EditorUI.stepperValue(stepper, current);
          change(entry.id, entry.type == INT ? Std.int(number) : number);
        };
        EditorUI.labeled(entry.label, stepper, 170);
      case CHOICE:
        final drop:DropDown = EditorUI.dropDown(entry.choices ?? []);
        EditorUI.select(drop, Std.string(current));
        drop.onChange = _ -> if (!syncing) change(entry.id, EditorUI.selectedId(drop, Std.string(current)));
        EditorUI.labeled(entry.label, drop, 170);
      case COLOR:
        final color:Null<FlxColor> = EngineConfig.toColor(current);
        final input:TextField = EditorUI.textField(color != null ? EngineConfig.colorText(color) : '', '#RRGGBB');
        input.onChange = _ -> if (!syncing)
        {
          final parsed:Null<FlxColor> = EngineConfig.toColor(input.text);
          if (parsed != null) change(entry.id, parsed);
        };
        EditorUI.labeled(entry.label, input, 170);
      default:
        final input:TextField = EditorUI.textField(Std.string(current ?? ''));
        input.onChange = _ -> if (!syncing) change(entry.id, input.text ?? '');
        EditorUI.labeled(entry.label, input, 170);
    }
  }

  function buildOptions():Void
  {
    fields.addComponent(EditorUI.title('Option Defaults'));
    fields.addComponent(EditorUI.wrapLabel('Tick "Set" to give an option a new default. Players get it once and can still change it, unless you tick "Lock", which also hides the option.'));
    final defaults:Dynamic = Reflect.copy(values.get('options.defaults') ?? {});
    final locked:Array<String> = (values.get('options.locked') : Array<String>) ?? [];
    for (option in EngineConfig.OPTIONS)
    {
      final row:HBox = EditorUI.row();
      row.addComponent(EditorUI.label(option.name, 170));
      final has:Bool = Reflect.hasField(defaults, option.key);
      final current:Dynamic = has ? Reflect.field(defaults, option.key) : EngineConfig.getOption(option.key);
      var read:Void->Dynamic = () -> current;
      switch (option.type)
      {
        case BOOL:
          final box:CheckBox = EditorUI.check('On', current == true);
          box.onChange = _ -> if (!syncing && Reflect.hasField(currentDefaults(), option.key)) setOptionDefault(option.key, box.selected);
          read = () -> box.selected;
          row.addComponent(box);
        case INT:
          final stepper:NumberStepper = EditorUI.stepper(current ?? 0, option.min ?? 0, option.max ?? 100, option.min == 0 && option.max == 100 ? 10 : 1, 0);
          stepper.percentWidth = null;
          stepper.width = 120;
          stepper.onChange = _ -> if (!syncing && Reflect.hasField(currentDefaults(), option.key))
            setOptionDefault(option.key, Std.int(EditorUI.stepperValue(stepper, 0)));
          read = () -> Std.int(EditorUI.stepperValue(stepper, 0));
          row.addComponent(stepper);
        default:
          final input:TextField = EditorUI.textField(Std.string(current ?? ''));
          input.percentWidth = null;
          input.width = 120;
          input.onChange = _ -> if (!syncing && Reflect.hasField(currentDefaults(), option.key)) setOptionDefault(option.key, input.text ?? '');
          read = () -> input.text ?? '';
          row.addComponent(input);
      }
      final setBox:CheckBox = EditorUI.check('Set', has);
      final lockBox:CheckBox = EditorUI.check('Lock', locked.contains(option.key));
      setBox.onChange = _ -> if (!syncing)
      {
        if (setBox.selected) setOptionDefault(option.key, read());
        else
        {
          clearOptionDefault(option.key);
          syncing = true;
          lockBox.selected = false;
          syncing = false;
        }
      };
      lockBox.onChange = _ -> if (!syncing)
      {
        if (lockBox.selected && !setBox.selected)
        {
          syncing = true;
          setBox.selected = true;
          syncing = false;
          setOptionDefault(option.key, read());
        }
        setLocked(option.key, lockBox.selected);
      };
      row.addComponent(setBox);
      row.addComponent(lockBox);
      fields.addComponent(row);
    }

    fields.addComponent(EditorUI.title('Hidden Options'));
    fields.addComponent(EditorUI.wrapLabel('Hidden options keep their value but don\'t show in the Options menus.'));
    final hidden:Array<String> = (values.get('options.hidden') : Array<String>) ?? [];
    var row:Null<HBox> = null;
    var column:Int = 0;
    for (name in EngineConfig.OPTION_NAMES)
    {
      if (row == null || column >= 2)
      {
        row = EditorUI.row();
        fields.addComponent(row);
        column = 0;
      }
      final box:CheckBox = EditorUI.check(name, hidden.contains(name), selected -> setHidden(name, selected));
      box.width = (PANEL_WIDTH - 40) / 2;
      row.addComponent(box);
      column++;
    }
  }

  function currentDefaults():Dynamic
  {
    return values.get('options.defaults') ?? {};
  }

  function setOptionDefault(key:String, value:Dynamic):Void
  {
    final defaults:Dynamic = Reflect.copy(currentDefaults());
    Reflect.setField(defaults, key, value);
    change('options.defaults', defaults);
  }

  function clearOptionDefault(key:String):Void
  {
    final defaults:Dynamic = Reflect.copy(currentDefaults());
    Reflect.deleteField(defaults, key);
    change('options.defaults', defaults);
    setLocked(key, false);
  }

  function setLocked(key:String, locked:Bool):Void
  {
    final list:Array<String> = ((values.get('options.locked') : Array<String>) ?? []).copy();
    list.remove(key);
    if (locked) list.push(key);
    change('options.locked', list);
  }

  function setHidden(name:String, hidden:Bool):Void
  {
    if (syncing) return;
    final list:Array<String> = ((values.get('options.hidden') : Array<String>) ?? []).copy();
    list.remove(name);
    if (hidden) list.push(name);
    change('options.hidden', list);
  }

  function change(id:String, value:Dynamic):Void
  {
    values.set(id, value);
    previewDirty = true;
    exitArmed = false;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (previewDirty)
    {
      previewDirty = false;
      refreshPreview();
    }

    if (FocusManager.instance.focus != null) return;
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.S) saveToMod();
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.E) exportCode();
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.T) testGame();
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.O) openFile();
    if (FlxG.keys.justPressed.ESCAPE) exitEditor();
  }

  function refreshPreview():Void
  {
    preview.forEach(sprite -> sprite.destroy());
    preview.clear();
    final width:Int = FlxG.width - PANEL_WIDTH;
    final get:String->Dynamic = id -> values.get(id) ?? EngineConfig.field(id)?.factory;
    final name:String = Std.string(get('identity.name'));
    final version:String = funkin.util.Constants.VERSION;
    final identity = (template:String) -> EngineConfig.format(template, {name: name, version: version});

    var y:Float = 16;
    y = previewText('Window', Std.string(get('identity.windowTitle')).length > 0 ? identity(get('identity.windowTitle')) : lime.app.Application.current?.window?.title ?? name, y, width);
    y = previewText('Main menu corner', identity(Std.string(get('identity.versionText'))), y, width);
    y = previewText('Start screen', Std.string(get('screens.startScreen')) + (get('screens.titleIntro') == true ? ' with intro' : ' without intro'), y, width);
    final story:FlxSprite = new FlxSprite(16, y + 4).makeGraphic(width - 32, 24, EngineConfig.toColor(get('identity.storyColor')) ?? 0xFFF9CF51);
    preview.add(story);
    y += 44;

    final windows:Array<{name:String, ms:Float, color:FlxColor}> = [
      {name: 'Sick', ms: get('gameplay.sickWindow'), color: 0xFF4CFF7A},
      {name: 'Good', ms: get('gameplay.goodWindow'), color: 0xFF4CB8FF},
      {name: 'Bad', ms: get('gameplay.badWindow'), color: 0xFFFFD84C},
      {name: 'Shit', ms: get('gameplay.shitWindow'), color: 0xFFFF6A4C}
    ];
    final widest:Float = Math.max(1, get('gameplay.shitWindow'));
    final barWidth:Float = width - 32;
    final center:Float = 16 + barWidth / 2;
    final labelY:Float = y;
    addText(16, labelY, 'Hit windows (ms)', 16, FlxColor.WHITE);
    y += 26;
    var i:Int = windows.length;
    while (i-- > 0)
    {
      final window = windows[i];
      final half:Float = Math.max(1, Math.min(window.ms, widest)) / widest * barWidth / 2;
      final zone:FlxSprite = new FlxSprite(center - half, y).makeGraphic(Std.int(Math.max(2, half * 2)), 28, window.color);
      preview.add(zone);
    }
    final perfect:Float = Math.max(1, Math.min(get('gameplay.perfectWindow'), widest) / widest * barWidth / 2);
    preview.add(new FlxSprite(center - perfect, y).makeGraphic(Std.int(Math.max(2, perfect * 2)), 28, FlxColor.WHITE));
    y += 32;
    var x:Float = 16;
    for (window in windows)
    {
      final label:FlxText = addText(x, y, '${window.name} ${window.ms}', 14, window.color);
      x += label.width + 18;
    }
    y += 30;
    addText(16, y, 'Score ${get('gameplay.maxScore')} max, ${get('gameplay.missScore')} miss.  Health starts at ${get('gameplay.startingHealth')}%, Sick ${signed(get('gameplay.sickHealth'))}%, miss ${signed(get('gameplay.missHealth'))}%.', 14, 0xFFC8C8E0, width - 32);
    y += 50;

    final hudTop:Float = y;
    final hudHeight:Float = FlxG.height - hudTop - 16;
    preview.add(new FlxSprite(16, hudTop).makeGraphic(width - 32, Std.int(hudHeight), 0xFF05050A));
    addText(24, hudTop + 6, 'HUD', 14, 0xFF8080A0);
    final position:String = Std.string(get('hud.healthBarPosition'));
    final onTop:Bool = position == 'top' || (position == 'auto' && funkin.Preferences.downscroll);
    final barY:Float = onTop ? hudTop + 40 : hudTop + hudHeight - 60;
    final hudBar:Float = Math.min(width - 120, 600);
    final barX:Float = 16 + (width - 32 - hudBar) / 2;
    final health:Float = Math.max(0, Math.min(100, get('gameplay.startingHealth'))) / 100;
    preview.add(new FlxSprite(barX - 4, barY - 4).makeGraphic(Std.int(hudBar + 8), 18, FlxColor.BLACK));
    preview.add(new FlxSprite(barX, barY).makeGraphic(Std.int(hudBar), 10, EngineConfig.toColor(get('hud.opponentColor')) ?? FlxColor.RED));
    final playerWidth:Int = Std.int(Math.max(1, hudBar * health));
    preview.add(new FlxSprite(barX + hudBar - playerWidth, barY).makeGraphic(playerWidth, 10, EngineConfig.toColor(get('hud.playerColor')) ?? FlxColor.LIME));
    if (get('hud.showIcons') == true)
    {
      final iconX:Float = barX + hudBar * (1 - health);
      preview.add(new FlxSprite(iconX - 52, barY - 22).makeGraphic(48, 48, 0xFFAF66CE));
      preview.add(new FlxSprite(iconX + 4, barY - 22).makeGraphic(48, 48, 0xFF31B0D1));
    }
    if (get('hud.showScore') == true)
    {
      final template:String = Std.string(get('hud.scoreText'));
      final sample:Dynamic = {score: '123,450', breaks: '2', misses: '3', combo: '87', accuracy: '96.42%', rating: 'S'};
      final text:String = template.length > 0 ? EngineConfig.format(template, sample) : 'Combo Breaks: 2    •     Score: 123,450';
      final score:FlxText = addText(0, onTop ? barY + 26 : barY - 36, text, 18, FlxColor.WHITE);
      score.x = 16 + (width - 32 - score.width) / 2;
      score.setBorderStyle(OUTLINE, FlxColor.BLACK, 2);
    }
    if (get('hud.popups') == true) addText(barX + hudBar * 0.25, hudTop + hudHeight / 2 - 20, 'SICK!!  87', 28, 0xFF4CFF7A);
  }

  function previewText(title:String, text:String, y:Float, width:Int):Float
  {
    addText(16, y, title, 12, 0xFF8080A0);
    final body:FlxText = addText(16, y + 14, text, 18, FlxColor.WHITE, width - 32);
    return y + 18 + body.height + 6;
  }

  function addText(x:Float, y:Float, text:String, size:Int, color:FlxColor, fieldWidth:Float = 0):FlxText
  {
    final label:FlxText = new FlxText(x, y, fieldWidth, text, size);
    label.color = color;
    label.font = funkin.assets.Paths.font('ui/fonts/VCR OSD Mono');
    preview.add(label);
    return label;
  }

  function signed(value:Dynamic):String
  {
    final number:Float = value;
    return (number > 0 ? '+' : '') + Std.string(number);
  }

  function modIds():Array<String>
  {
    #if sys
    return [for (mod in polymod.Polymod.getLoadedMods()) if (mod != null && mod.modPath != null && sys.FileSystem.isDirectory(mod.modPath)) mod.id];
    #else
    return [];
    #end
  }

  function saveToMod():Void
  {
    #if sys
    final id:String = EditorUI.selectedId(modDropDown, '');
    var target:Null<polymod.Polymod.ModMetadata> = null;
    for (mod in polymod.Polymod.getLoadedMods())
      if (mod != null && mod.id == id) target = mod;
    if (target == null || target.modPath == null)
    {
      setStatus('Pick a loaded mod first, or use "Save File".');
      return;
    }
    final json:String = EngineConfig.toJson(values);
    final path:String = haxe.io.Path.join([target.modPath, EngineConfig.FILE_PATH]);
    try
    {
      sys.FileSystem.createDirectory(haxe.io.Path.directory(path));
      sys.io.File.saveContent(path, json);
    }
    catch (error:Dynamic)
    {
      setStatus('Couldn\'t write $path: $error');
      return;
    }
    lastMod = id;
    saved = json;
    EngineConfig.reload();
    setStatus('Saved to ${target.title ?? id} (${EngineConfig.FILE_PATH}) and applied.');
    #else
    saveFile();
    #end
  }

  function saveFile():Void
  {
    final json:String = EngineConfig.toJson(values);
    FileUtil.saveFile('Save Engine Settings', haxe.io.Bytes.ofString(json), [FileUtil.FILE_FILTER_JSON], function(path:String):Void {
      saved = json;
      setStatus('Saved to $path. Put it in ${EngineConfig.FILE_PATH} of your mod.');
    }, null, 'engine.json');
  }

  function exportCode():Void
  {
    final code:String = EngineConfig.toHaxe(values);
    #if sys
    final sourcePath:Null<String> = sourceFile();
    if (sourcePath != null)
    {
      try
      {
        sys.io.File.saveContent(sourcePath, code);
        setStatus('Exported to $sourcePath. Build the engine again to bake the changes in.');
        return;
      }
      catch (_:Dynamic) {}
    }
    #end
    FileUtil.saveFile('Export Engine Code', haxe.io.Bytes.ofString(code), [new FileFilter('Haxe Source', '*.hx')], function(path:String):Void {
      setStatus('Exported to $path. Replace $SOURCE_FILE with it and build the engine again.');
    }, null, 'EngineDefaults.hx');
  }

  #if sys
  function sourceFile():Null<String>
  {
    final roots:Array<String> = [Sys.getCwd()];
    final core:Null<String> = funkin.modding.PolymodHandler.CORE_FOLDER;
    if (core != null) roots.unshift(haxe.io.Path.join([core, '..']));
    for (root in roots)
    {
      final path:String = haxe.io.Path.normalize(haxe.io.Path.join([root, SOURCE_FILE]));
      if (sys.FileSystem.exists(path)) return path;
    }
    return null;
  }
  #end

  function openFile():Void
  {
    FileUtil.browseForFile('Open Engine Settings', [FileUtil.FILE_FILTER_JSON], function(file:funkin.util.file.FileUtil.SelectedFileData):Void {
      final parsed:Null<Dynamic> = EngineConfig.parse(file?.bytes?.toString());
      if (parsed == null)
      {
        setStatus('That file is not an engine.json.');
        return;
      }
      final loaded:Map<String, Dynamic> = EngineConfig.baseValues();
      EngineConfig.merge(loaded, EngineConfig.flatten(parsed));
      values = EngineConfig.normalize(loaded);
      showSection(section);
      setStatus('Opened ${file.name}.');
    });
  }

  function applyNow():Void
  {
    EngineConfig.set(values);
    EngineConfig.apply();
    setStatus('Applied for now. Leaving the editor without saving puts the saved values back.');
  }

  function testGame():Void
  {
    applyNow();
    pending = values;
    funkin.ui.title.TitleState.initialized = false;
    funkin.InitState.resetTitleState();
    switch (Std.string(values.get('screens.startScreen')))
    {
      case 'main-menu' | 'freeplay':
        funkin.ui.mainmenu.MainMenuState.openFreeplayOnStart = values.get('screens.startScreen') == 'freeplay';
        funkin.ui.transition.Transition.switchState(() -> new funkin.ui.mainmenu.MainMenuState(), {assetQuery: funkin.ui.mainmenu.MainMenuState.queryAssets});
      case 'story-menu':
        funkin.ui.transition.Transition.switchState(() -> new funkin.ui.story.StoryMenuState(), {assetQuery: funkin.ui.story.StoryMenuState.queryAssets});
      default:
        funkin.ui.transition.Transition.switchState(() -> new funkin.ui.title.TitleState(), {assetQuery: funkin.ui.title.TitleState.queryAssets});
    }
  }

  function resetSection():Void
  {
    final base:Map<String, Dynamic> = EngineConfig.baseValues();
    for (key => value in base)
      if (StringTools.startsWith(key, section + '.')) values.set(key, value);
    showSection(section);
    setStatus('${EngineConfig.SECTION_NAMES.get(section) ?? section} is back to the engine defaults.');
  }

  function resetAll():Void
  {
    values = EngineConfig.baseValues();
    showSection(section);
    setStatus('Everything is back to the engine defaults. Save to apply it to the mod.');
  }

  function reloadFromFiles():Void
  {
    EngineConfig.reload();
    values = EngineConfig.snapshot();
    saved = EngineConfig.toJson(values);
    showSection(section);
    setStatus(EngineConfig.sources.length > 0 ? 'Reloaded. Mods changing the engine: ${EngineConfig.sources.join(', ')}.' : 'Reloaded. No mod changes the engine.');
  }

  function exitEditor():Void
  {
    if (!exitArmed && EngineConfig.toJson(values) != saved)
    {
      exitArmed = true;
      setStatus('You have unsaved changes. Press Esc again to leave without saving, or Ctrl+S to save.');
      return;
    }
    pending = null;
    EngineConfig.reload();
    funkin.ui.debug.DebugMenuState.leaveEditor();
  }

  function setStatus(text:String):Void
  {
    if (!StringTools.startsWith(text, 'You have unsaved')) exitArmed = false;
    if (statusLabel != null) statusLabel.text = text;
  }
}
#end
