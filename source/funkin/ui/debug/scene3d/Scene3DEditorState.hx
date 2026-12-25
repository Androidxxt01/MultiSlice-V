package funkin.ui.debug.scene3d;

#if (FEATURE_HAXEUI && FEATURE_FOXLITE)
import flixel.text.FlxText;
import flixel.util.FlxColor;
import foxlite.FoxObject;
import funkin.data.scene3d.Scene3DData;
import funkin.graphics.FunkinCamera;
import funkin.graphics.scene3d.Scene3DInstance;
import funkin.input.Cursor;
import funkin.ui.debug.EditorUI;
import funkin.ui.debug.scene3d.TransformGizmo.GizmoTool;
import funkin.util.file.FileUtil;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.Button;
import haxe.ui.components.Label;
import haxe.ui.containers.HBox;
import haxe.ui.containers.dialogs.CommandPalette;
import haxe.ui.containers.dialogs.Dialogs;
import haxe.ui.containers.menus.MenuBar;
import haxe.ui.core.Component;
import haxe.ui.core.Screen;
import haxe.ui.util.Shortcuts;

using StringTools;

/**
 * Makes 3D scenes for games, characters and stages.
 */
class Scene3DEditorState extends UIState
{
  /**
   * The name that the start camera has in the selection.
   */
  public static inline final CAMERA_ID:String = '@camera';

  public static final TYPE_NAMES:Map<String, String> = [
    'empty' => 'Empty',
    'cube' => 'Cube',
    'plane' => 'Plane',
    'sphere' => 'Sphere',
    'cylinder' => 'Cylinder',
    'cone' => 'Cone',
    'torus' => 'Torus',
    'floor' => 'Floor',
    'model' => 'Model',
    'sprite' => 'Sprite',
    'pointLight' => 'Point Light',
    'spotLight' => 'Spot Light',
    'directionalLight' => 'Sun'
  ];

  static inline final LEFT_WIDTH:Int = 236;
  static inline final RIGHT_WIDTH:Int = 330;
  static inline final FOOT_HEIGHT:Int = 26;
  static inline final HISTORY_LIMIT:Int = 100;

  static var clipboard:Null<Array<Dynamic>> = null;

  public var data(default, null):Dynamic;
  public var instance(default, null):Scene3DInstance;

  /**
   * The names of the selected objects. The last one is the main one.
   */
  public final selection:Array<String> = [];

  public var selected(get, never):String;

  function get_selected():String return selection.length > 0 ? selection[selection.length - 1] : '';

  var filePath:String = '';

  var viewport:Scene3DViewport;
  var hierarchy:Scene3DHierarchy;
  var inspector:Scene3DInspector;
  var camUI:FunkinCamera;

  var topBar:HBox;
  var foot:HBox;
  var titleLabel:Label;
  var statusLabel:Label;
  var infoLabel:Label;
  var spaceButton:Button;
  var snapButton:Button;
  final toolButtons:Map<String, Button> = [];
  var diagnostics:FlxText;

  var panelsHidden:Bool = false;
  var layoutWidth:Int = 0;
  var layoutHeight:Int = 0;

  var dirty:Bool = false;
  var listDirty:Bool = false;
  var valuesDirty:Bool = false;
  var touched:Bool = false;

  var history:Array<String> = [];
  var future:Array<String> = [];
  var snapshot:String = '';
  var savedSnapshot:String = '';
  var historyTimer:Float = 0;

  var shortcuts:Null<Shortcuts> = null;

  var showDiagnostics:Bool = false;
  var autoDiagnostics:Bool = false;
  var framesDrawn:Int = 0;
  var blankFrames:Int = 0;

  /**
   * What was saved and where the view was before playing the scene.
   */
  static var kept:Null<{saved:String, view:Array<Float>, selection:Array<String>}> = null;

  public function new(?initialData:Dynamic, ?path:String)
  {
    super();
    data = initialData != null ? Scene3DData.normalize(Scene3DData.copy(initialData)) : Scene3DData.defaults('game');
    if (path != null) filePath = path;
  }

  public static function titleOf(name:String):String
  {
    return name == CAMERA_ID ? 'Start Camera' : name;
  }

  override public function create():Void
  {
    FlxG.sound.music?.stop();

    final camBackground:FunkinCamera = new FunkinCamera('scene3DEditorBackground');
    camBackground.bgColor = 0xFF101018;
    camUI = new FunkinCamera('scene3DEditorUI');
    camUI.bgColor.alpha = 0;
    FlxG.cameras.reset(camBackground);
    FlxG.cameras.add(camUI, false);
    FlxG.cameras.setDefaultDrawTarget(camBackground, true);

    super.create();
    root.cameras = [camUI];
    root.scrollFactor.set();

    viewport = new Scene3DViewport(this, viewLeft(), viewTop(), viewWidth(), viewHeight());
    add(viewport.scene);
    add(viewport.canvas);
    for (label in viewport.labels) add(label);
    instance = new Scene3DInstance(data, 'data/${Scene3DData.PATH_PREFIX}');
    final problem:Null<String> = viewport.build(instance);
    instance.applyEnvironment(viewport.scene, viewport.camera);

    diagnostics = new FlxText(viewLeft() + 10, viewTop() + 8, viewWidth() - 120, '', 13);
    diagnostics.setBorderStyle(OUTLINE, FlxColor.BLACK, 1);
    diagnostics.color = 0xFFFFD27A;
    diagnostics.scrollFactor.set();
    diagnostics.visible = false;
    add(diagnostics);
    foxlite.renderer.FoxRenderer.onIssue.add(onRendererIssue);

    buildTopBar();
    hierarchy = new Scene3DHierarchy(this, LEFT_WIDTH, viewHeight());
    place(hierarchy.panel);
    inspector = new Scene3DInspector(this, RIGHT_WIDTH, viewHeight());
    place(inspector.panel);
    buildFoot();
    layout();

    final first:Null<String> = [for (name in instance.names()) if (!isLight(name)) name][0] ?? instance.names()[0];
    if (first != null) selection.push(first);
    snapshot = Scene3DData.serialize(data);
    savedSnapshot = snapshot;
    final before = kept;
    kept = null;
    if (before != null)
    {
      savedSnapshot = before.saved;
      viewport.orbit.focus(before.view[0], before.view[1], before.view[2], before.view[3]);
      viewport.orbit.yaw = before.view[4];
      viewport.orbit.pitch = before.view[5];
      selection.resize(0);
      for (name in before.selection) selection.push(name);
    }
    setTool(MOVE);
    setSnapping(false);
    setLocalAxes(false);
    inspector.show(false);
    refreshAll();
    buildShortcuts();

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - RIGHT_WIDTH - 230, FlxG.height - 190, FlxColor.WHITE, exitEditor, 0.5);
    #end

    Cursor.show();
    final problems:Array<String> = instance.errors.copy();
    if (problem != null) problems.push(problem);
    setStatus(problems.length > 0 ? 'Some parts could not be built: ' + problems.join(' | ') : HELP);
  }

  static final HELP:String = #if mobile 'Drag to turn the view, two fingers to move and zoom. Drag the arrows to change the object.' #else 'Drag turns the view, the middle button moves it, the right button with WASD flies. Drag the arrows to change the object.' #end;

  function isLight(name:String):Bool
  {
    final entry:Null<Dynamic> = Scene3DData.findObject(data, name);
    return entry != null && Scene3DData.isLight(Scene3DData.string(entry, 'type', 'empty'));
  }

  function place(component:Component):Void
  {
    component.cameras = [camUI];
    component.scrollFactor.set();
    EditorUI.releaseKeys(component);
    EditorUI.withoutFocus(() -> add(component));
  }

  inline function viewLeft():Int return panelsHidden ? 0 : LEFT_WIDTH;

  inline function viewTop():Int return Std.int(EditorUI.barHeight());

  inline function viewWidth():Int return Std.int(Math.max(64, FlxG.width - (panelsHidden ? 0 : LEFT_WIDTH + RIGHT_WIDTH)));

  inline function viewHeight():Int return Std.int(Math.max(64, FlxG.height - viewTop() - FOOT_HEIGHT));

  function buildTopBar():Void
  {
    topBar = EditorUI.bar(EditorUI.barHeight());
    final menus:MenuBar = new MenuBar();
    menus.customStyle.backgroundColor = EditorUI.BAR_COLOR;
    menus.customStyle.borderSize = 0;
    menus.customStyle.filter = [];
    menus.customStyle.padding = 0;
    final scenes:Array<String> = listModScenes();
    menus.addComponent(EditorUI.menu('File', [
      {text: 'New', shortcut: 'Ctrl+N', action: askNewScene},
      {text: 'Open...', shortcut: 'Ctrl+O', action: openFile},
      {
        text: 'Open from Mods',
        items: scenes.length > 0 ? [for (id in scenes) {text: id, action: () -> loadModScene(id)}] : [{text: 'No scenes found'}]
      },
      {text: 'Save...', shortcut: 'Ctrl+S', action: saveFile},
      null,
      {text: 'Play', shortcut: 'P', action: playScene},
      null,
      {text: 'Exit', shortcut: 'Esc', action: exitEditor}
    ]));
    menus.addComponent(EditorUI.menu('Edit', [
      {text: 'Undo', shortcut: 'Ctrl+Z', action: undo},
      {text: 'Redo', shortcut: 'Ctrl+Y', action: redo},
      null,
      {text: 'Copy', shortcut: 'Ctrl+C', action: copySelected},
      {text: 'Paste', shortcut: 'Ctrl+V', action: pasteClipboard},
      {text: 'Duplicate', shortcut: 'Ctrl+D', action: duplicateSelected},
      {text: 'Delete', shortcut: 'Del', action: deleteSelected},
      null,
      {text: 'Group', shortcut: 'Ctrl+G', action: groupSelected},
      {text: 'Select All', shortcut: 'Ctrl+A', action: selectAll},
      {text: 'Show or Hide', shortcut: 'H', action: toggleVisible},
      {text: 'Put on the Ground', shortcut: 'B', action: dropToGround}
    ]));
    menus.addComponent(EditorUI.menu('Add', addMenu()));
    menus.addComponent(EditorUI.menu('View', [
      {text: 'Focus', shortcut: 'F', action: focusSelected},
      {text: 'Show Everything', shortcut: 'Shift+F', action: focusAll},
      {text: 'Look from the Start Camera', shortcut: 'Home', action: goToStartView},
      null,
      {text: 'Front', shortcut: '1', action: () -> viewFrom(0, 0, 'Front')},
      {text: 'Right', shortcut: '3', action: () -> viewFrom(90, 0, 'Right')},
      {text: 'Top', shortcut: '7', action: () -> viewFrom(0, -89, 'Top')},
      null,
      {text: 'Grid', shortcut: 'Shift+G', action: toggleGrid},
      {text: 'Icons', shortcut: 'Shift+I', action: toggleIcons},
      {text: 'Panels', shortcut: 'N', action: togglePanels},
      {text: 'Renderer Details', action: toggleDiagnostics},
      {text: 'All Commands', shortcut: 'Ctrl+Shift+P', action: () -> CommandPalette.show()}
    ]));
    topBar.addComponent(EditorUI.centered(menus));

    titleLabel = EditorUI.label('');
    titleLabel.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    topBar.addComponent(EditorUI.centered(titleLabel));
    topBar.addComponent(EditorUI.spacer());

    for (item in [
      {tool: SELECT, text: 'Select'},
      {tool: MOVE, text: 'Move'},
      {tool: ROTATE, text: 'Rotate'},
      {tool: SCALE, text: 'Scale'}
    ])
    {
      final button:Button = EditorUI.toggle(item.text, () -> setTool(item.tool));
      toolButtons.set(item.tool, button);
      topBar.addComponent(EditorUI.centered(button));
    }
    spaceButton = EditorUI.toggle('Local', () -> setLocalAxes(!viewport.localAxes));
    snapButton = EditorUI.toggle('Snap', () -> setSnapping(!viewport.snapping));
    topBar.addComponent(EditorUI.centered(spaceButton));
    topBar.addComponent(EditorUI.centered(snapButton));
    topBar.addComponent(EditorUI.spacer());
    topBar.addComponent(EditorUI.centered(EditorUI.button('Undo', undo)));
    topBar.addComponent(EditorUI.centered(EditorUI.button('Redo', redo)));
    topBar.addComponent(EditorUI.centered(EditorUI.button('Play', playScene)));
    topBar.addComponent(EditorUI.centered(EditorUI.button('Exit', exitEditor)));
    place(topBar);
  }

  function buildFoot():Void
  {
    foot = EditorUI.bar(FOOT_HEIGHT);
    statusLabel = EditorUI.label('');
    statusLabel.percentWidth = 100;
    foot.addComponent(EditorUI.centered(statusLabel));
    infoLabel = EditorUI.label('');
    infoLabel.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    foot.addComponent(EditorUI.centered(infoLabel));
    place(foot);
  }

  function layout():Void
  {
    layoutWidth = FlxG.width;
    layoutHeight = FlxG.height;
    topBar.width = FlxG.width;
    foot.width = FlxG.width;
    foot.top = FlxG.height - FOOT_HEIGHT;
    hierarchy.panel.hidden = panelsHidden;
    inspector.panel.hidden = panelsHidden;
    hierarchy.panel.top = inspector.panel.top = viewTop();
    hierarchy.panel.height = inspector.panel.height = viewHeight();
    inspector.panel.left = FlxG.width - RIGHT_WIDTH;
    viewport.resize(viewLeft(), viewTop(), viewWidth(), viewHeight());
    diagnostics.setPosition(viewLeft() + 10, viewTop() + 8);
    diagnostics.fieldWidth = viewWidth() - 120;
    Main.debugDisplayAnchor = BOTTOM_LEFT;
    Main.debugDisplayMargin.set(viewLeft(), FOOT_HEIGHT);
  }

  /**
   * What can be added, as the lines of a menu.
   */
  public function addMenu():Array<Null<EditorMenuItem>>
  {
    final line = (type:String) -> ({text: TYPE_NAMES.get(type) ?? type, action: () -> addObject(type)} : EditorMenuItem);
    return [
      line('cube'), line('sphere'), line('cylinder'), line('cone'), line('torus'), line('plane'), line('floor'),
      null,
      line('sprite'), line('model'), line('empty'),
      null,
      line('pointLight'), line('spotLight'), line('directionalLight')
    ];
  }

  public function openContextMenu(x:Float, y:Float, name:String):Void
  {
    if (name.length > 0 && !selection.contains(name)) select(name);
    final items:Array<Null<EditorMenuItem>> = [{text: 'Add', items: addMenu()}];
    if (clipboard != null) items.push({text: 'Paste', shortcut: 'Ctrl+V', action: pasteClipboard});
    if (name == CAMERA_ID)
    {
      items.push(null);
      items.push({text: 'Look Through It', shortcut: 'Home', action: goToStartView});
      items.push({text: 'Put It Here', action: useCurrentView});
    }
    else if (name.length > 0)
    {
      items.push(null);
      items.push({text: 'Focus', shortcut: 'F', action: focusSelected});
      items.push({text: 'Copy', shortcut: 'Ctrl+C', action: copySelected});
      items.push({text: 'Duplicate', shortcut: 'Ctrl+D', action: duplicateSelected});
      items.push({text: 'Group', shortcut: 'Ctrl+G', action: groupSelected});
      items.push({text: 'Show or Hide', shortcut: 'H', action: toggleVisible});
      items.push({text: 'Put on the Ground', shortcut: 'B', action: dropToGround});
      items.push(null);
      items.push({text: 'Delete', shortcut: 'Del', action: deleteSelected});
    }
    EditorUI.popup(items, x, y);
  }

  function listModScenes():Array<String>
  {
    final prefix:String = 'assets/data/${Scene3DData.PATH_PREFIX}';
    final result:Array<String> = [];
    for (path in openfl.utils.Assets.list(TEXT))
    {
      if (!path.startsWith(prefix) || !path.endsWith('.json')) continue;
      final id:String = path.substr(prefix.length, path.length - prefix.length - 5);
      if (!result.contains(id)) result.push(id);
    }
    result.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    return result;
  }

  function refreshAll():Void
  {
    instance.sync();
    instance.applyEnvironment(viewport.scene, viewport.camera);
    keepSelection();
    hierarchy.refresh();
    inspector.rebuild();
  }

  function keepSelection():Void
  {
    for (name in selection.copy()) if (name != CAMERA_ID && instance.get(name) == null) selection.remove(name);
  }

  public function selectedEntry():Null<Dynamic>
  {
    if (selected.length == 0) return null;
    return selected == CAMERA_ID ? Scene3DData.child(data, 'camera') : Scene3DData.findObject(data, selected);
  }

  /**
   * Selects an object, or nothing with an empty name.
   *
   * @param more  Keeps what is selected already, or takes the object out when it is one of them.
   */
  public function select(name:String, more:Bool = false):Void
  {
    if (more)
    {
      if (name.length == 0) return;
      if (selection.contains(name)) selection.remove(name);
      else
        selection.push(name);
    }
    else
    {
      if (selection.length == (name.length > 0 ? 1 : 0) && selected == name) return;
      selection.resize(0);
      if (name.length > 0) selection.push(name);
    }
    selectionChanged();
  }

  function selectionChanged():Void
  {
    hierarchy.mark();
    if (selection.length > 0) inspector.showObject();
    else
      inspector.rebuild();
  }

  function selectAll():Void
  {
    selection.resize(0);
    for (name in instance.names()) selection.push(name);
    selectionChanged();
  }

  function cycleSelection(step:Int):Void
  {
    final names:Array<String> = instance.names();
    if (names.length == 0) return;
    final index:Int = names.indexOf(selected);
    select(names[((index < 0 ? 0 : index + step) % names.length + names.length) % names.length]);
  }

  function setTool(tool:GizmoTool):Void
  {
    if (viewport.busy) return;
    viewport.gizmo.tool = tool;
    for (id => button in toolButtons) EditorUI.setOn(button, id == tool);
  }

  function setLocalAxes(value:Bool):Void
  {
    viewport.localAxes = value;
    EditorUI.setOn(spaceButton, value);
  }

  function setSnapping(value:Bool):Void
  {
    viewport.snapping = value;
    EditorUI.setOn(snapButton, value);
  }

  function toggleSnap():Void
  {
    setSnapping(!viewport.snapping);
    setStatus(viewport.snapping ? 'Snapping on: ${viewport.moveStep} units, ${viewport.turnStep} degrees, ${viewport.sizeStep} scale. Hold Ctrl to move freely.' : 'Snapping off. Hold Ctrl to snap.');
  }

  function toggleGrid():Void
  {
    viewport.showGrid = !viewport.showGrid;
  }

  function toggleIcons():Void
  {
    viewport.showIcons = !viewport.showIcons;
  }

  function togglePanels():Void
  {
    panelsHidden = !panelsHidden;
    layout();
  }

  function toggleDiagnostics():Void
  {
    showDiagnostics = !showDiagnostics;
    autoDiagnostics = false;
  }

  function addObject(type:String):Void
  {
    final name:String = Scene3DData.uniqueName(data, TYPE_NAMES.get(type) ?? 'Object');
    final entry:Dynamic = Scene3DData.objectDefaults(type, name);
    if (type != 'directionalLight')
    {
      final position:Array<Float> = Scene3DData.vector(entry, 'position', 0);
      final height:Float = Math.abs(viewport.orbit.targetY) < 1.5 ? 0 : viewport.orbit.targetY;
      entry.position = [round(viewport.orbit.targetX), position[1] + round(height), round(viewport.orbit.targetZ)];
    }
    Scene3DData.objects(data).push(entry);
    choose([name]);
    setStatus('Added $name.');
  }

  /**
   * Shows a change in what objects there are, with some of them selected.
   */
  function choose(names:Array<String>):Void
  {
    selection.resize(0);
    for (name in names) selection.push(name);
    refreshAll();
    commitHistory();
  }

  function chosenObjects():Array<String>
  {
    return [for (name in selection) if (name != CAMERA_ID) name];
  }

  /**
   * The selected objects with everything that is inside of them, outer ones first.
   */
  function chosenTrees():Array<Dynamic>
  {
    final names:Array<String> = chosenObjects();
    final result:Array<Dynamic> = [];
    for (entry in Scene3DData.objects(data))
    {
      if (names.contains(Scene3DData.string(entry, 'name', '')) || Scene3DTransformer.hasAncestorIn(instance, entry, names)) result.push(entry);
    }
    return result;
  }

  /**
   * Adds copies with free names, still inside of each other like the originals.
   */
  function addCopies(entries:Array<Dynamic>):Array<Dynamic>
  {
    final renamed:Map<String, String> = [];
    final copies:Array<Dynamic> = [];
    for (entry in entries)
    {
      final copy:Dynamic = Scene3DData.copy(entry);
      final name:String = Scene3DData.string(entry, 'name', 'Object');
      copy.name = Scene3DData.uniqueName(data, ~/ \d+$/.replace(name, ''));
      renamed.set(name, copy.name);
      Scene3DData.objects(data).push(copy);
      copies.push(copy);
    }
    for (copy in copies)
    {
      final parent:String = Scene3DData.string(copy, 'parent', '');
      final moved:Null<String> = renamed.get(parent);
      if (moved != null) copy.parent = moved;
      else if (Scene3DData.findObject(data, parent) == null) copy.parent = '';
    }
    return copies;
  }

  static function outerNames(copies:Array<Dynamic>):Array<String>
  {
    final names:Array<String> = [for (copy in copies) Scene3DData.string(copy, 'name', '')];
    return [for (copy in copies) if (!names.contains(Scene3DData.string(copy, 'parent', ''))) Scene3DData.string(copy, 'name', '')];
  }

  public function duplicateSelected():Void
  {
    final entries:Array<Dynamic> = chosenTrees();
    if (entries.length == 0) return;
    final names:Array<String> = outerNames(addCopies(entries));
    choose(names);
    setStatus('Duplicated into ${names.join(', ')}.');
  }

  function copySelected():Void
  {
    final entries:Array<Dynamic> = chosenTrees();
    if (entries.length == 0) return;
    clipboard = [for (entry in entries) Scene3DData.copy(entry)];
    setStatus('Copied ${chosenObjects().join(', ')}.');
  }

  function pasteClipboard():Void
  {
    final entries:Null<Array<Dynamic>> = clipboard;
    if (entries == null)
    {
      setStatus('Nothing to paste. Copy an object with Ctrl+C first.');
      return;
    }
    final names:Array<String> = outerNames(addCopies(entries));
    choose(names);
    setStatus('Pasted ${names.join(', ')}.');
  }

  public function deleteSelected():Void
  {
    final names:Array<String> = chosenObjects();
    if (names.length == 0)
    {
      if (selected == CAMERA_ID) setStatus('The start camera is part of every scene.');
      return;
    }
    for (name in names)
    {
      final entry:Null<Dynamic> = Scene3DData.findObject(data, name);
      if (entry == null) continue;
      final outer:String = Scene3DData.string(entry, 'parent', '');
      for (other in Scene3DData.objects(data))
      {
        final child:String = Scene3DData.string(other, 'name', '');
        if (Scene3DData.string(other, 'parent', '') == name && !names.contains(child)) Scene3DTransformer.setParent(instance, child, outer);
      }
      Scene3DData.objects(data).remove(entry);
    }
    choose([]);
    setStatus('Deleted ${names.join(', ')}.');
  }

  function groupSelected():Void
  {
    final names:Array<String> = [
      for (name in chosenObjects()) if (!Scene3DTransformer.hasAncestorIn(instance, Scene3DData.findObject(data, name), chosenObjects())) name
    ];
    if (names.length == 0) return;
    final center:Array<Float> = [0, 0, 0];
    for (name in names)
    {
      final position:Array<Float> = SceneMath.position(instance.get(name));
      for (i in 0...3) center[i] += position[i] / names.length;
    }
    final group:String = Scene3DData.uniqueName(data, 'Group');
    final entry:Dynamic = Scene3DData.objectDefaults('empty', group);
    entry.position = [for (value in center) round(value)];
    Scene3DData.objects(data).push(entry);
    instance.sync();
    instance.root.update(0);
    for (name in names) Scene3DTransformer.setParent(instance, name, group);
    choose([group]);
    setStatus('Grouped ${names.length} into $group.');
  }

  function toggleVisible():Void
  {
    final names:Array<String> = chosenObjects();
    if (names.length == 0) return;
    final show:Bool = !Scene3DData.bool(Scene3DData.findObject(data, names[names.length - 1]), 'visible', true);
    for (name in names)
    {
      final entry:Null<Dynamic> = Scene3DData.findObject(data, name);
      if (entry != null) entry.visible = show;
    }
    refreshAll();
    commitHistory();
  }

  function dropToGround():Void
  {
    final box:SceneBox = new SceneBox();
    for (name in chosenObjects())
    {
      final node:Null<FoxObject> = instance.get(name);
      if (node == null || isLight(name)) continue;
      final lowest:Float = box.measure(node) ? box.bottom() : SceneMath.position(node)[1];
      viewport.transformer.begin(instance, [name], SceneMath.position(node));
      viewport.transformer.move([0, -lowest, 0]);
      viewport.transformer.end();
    }
    objectsMoved();
    transformDone();
  }

  public function focusSelected():Void
  {
    if (selection.length > 0) viewport.frame(selection);
  }

  function focusAll():Void
  {
    final names:Array<String> = [for (name in instance.names()) if (!isLight(name)) name];
    viewport.frame(names.length > 0 ? names : [CAMERA_ID]);
  }

  function viewFrom(yaw:Float, pitch:Float, name:String):Void
  {
    viewport.lookFrom(yaw, pitch);
    setStatus('$name view.');
  }

  /**
   * The objects that the selected one can be put inside of.
   */
  public function possibleParents():Array<String>
  {
    return [
      for (name in instance.names())
        if (name != selected && !Scene3DTransformer.hasAncestorIn(instance, Scene3DData.findObject(data, name), [selected])) name
    ];
  }

  public function setParent(parent:String):Void
  {
    for (name in chosenObjects())
    {
      if (name == parent) continue;
      Scene3DTransformer.setParent(instance, name, parent);
    }
    refreshAll();
    commitHistory();
    setStatus(parent.length > 0 ? 'Now inside of $parent.' : 'Now outside of everything.');
  }

  public function renameSelected(value:String):Void
  {
    final before:String = selected;
    final name:String = value.trim();
    final entry:Null<Dynamic> = Scene3DData.findObject(data, before);
    if (entry == null || name.length == 0 || name == before || name == CAMERA_ID) return;
    if (Scene3DData.findObject(data, name) != null)
    {
      setStatus('Another object is already called $name.');
      return;
    }
    for (other in Scene3DData.objects(data)) if (Scene3DData.string(other, 'parent', '') == before) other.parent = name;
    final settings:Dynamic = Reflect.field(data, 'camera');
    if (Scene3DData.string(settings, 'target', '') == before) settings.target = name;
    final character:Dynamic = Reflect.field(data, 'character');
    if (Scene3DData.string(character, 'model', '') == before) character.model = name;
    entry.name = name;
    selection[selection.length - 1] = name;
    instance.sync();
    listDirty = true;
  }

  /**
   * Shows a value that a field changed.
   */
  public function valueChanged(inList:Bool = false):Void
  {
    dirty = true;
    touched = true;
    if (inList) listDirty = true;
  }

  /**
   * Shows positions that changed by dragging.
   */
  public function objectsMoved():Void
  {
    instance.sync();
    valuesDirty = true;
  }

  public function transformDone():Void
  {
    valuesDirty = true;
    commitHistory();
  }

  public function revertTransform():Void
  {
    restore(snapshot);
    setStatus('Left as it was.');
  }

  public function useCurrentView():Void
  {
    final settings:Dynamic = Scene3DData.child(data, 'camera');
    settings.position = [for (value in viewport.orbit.position()) round(value)];
    settings.rotation = [round(viewport.orbit.pitch), round(viewport.orbit.yaw), 0.0];
    setStatus('The start camera sees what you see now.');
    valuesDirty = true;
    commitHistory();
  }

  public function goToStartView():Void
  {
    final settings:Dynamic = Scene3DData.child(data, 'camera');
    final rotation:Array<Float> = Scene3DData.vector(settings, 'rotation', 0);
    viewport.lookThrough(Scene3DData.vector(settings, 'position', 0), rotation[0], rotation[1]);
  }

  static inline function round(value:Float):Float
  {
    return Scene3DTransformer.round(value);
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (dirty)
    {
      dirty = false;
      instance.sync();
      instance.applyEnvironment(viewport.scene, viewport.camera);
      reportErrors();
    }

    if (FlxG.width != layoutWidth || FlxG.height != layoutHeight) layout();
    viewport.update(elapsed, overUI(), true);
    updateDiagnostics();

    if (listDirty)
    {
      listDirty = false;
      hierarchy.refresh();
    }
    if (valuesDirty)
    {
      valuesDirty = false;
      inspector.refreshValues();
    }

    if (FlxG.mouse.justReleased || FlxG.keys.justReleased.ANY) touched = true;
    historyTimer -= elapsed;
    if (touched && historyTimer <= 0 && !FlxG.mouse.pressed && !viewport.busy)
    {
      touched = false;
      historyTimer = 0.4;
      commitHistory();
    }
    updateInfo();
  }

  override public function draw():Void
  {
    viewport.drawOverlay();
    super.draw();
  }

  var lastErrors:String = '';

  function reportErrors():Void
  {
    final text:String = instance.errors.join(' | ');
    if (text == lastErrors) return;
    lastErrors = text;
    if (text.length > 0) setStatus(text);
  }

  function overUI():Bool
  {
    if (EditorUI.popupOpen) return true;
    final x:Float = FlxG.mouse.viewX;
    final y:Float = FlxG.mouse.viewY;
    if (x < viewLeft() || y < viewTop() || x >= viewLeft() + viewWidth() || y >= viewTop() + viewHeight()) return true;
    return Screen.instance.hasSolidComponentUnderPoint(x, y);
  }

  function updateInfo():Void
  {
    final changed:Bool = snapshot != savedSnapshot;
    final title:String = '${Scene3DData.string(data, 'name', 'Untitled')}${changed ? ' *' : ''}';
    if (titleLabel.text != title) titleLabel.text = title;
    final eye:Array<Float> = viewport.view.eye;
    final info:String = '${selection.length > 1 ? '${selection.length} selected   ' : ''}View ${Math.round(eye[0] * 10) / 10}, ${Math.round(eye[1] * 10) / 10}, ${Math.round(eye[2] * 10) / 10}';
    if (infoLabel.text != info) infoLabel.text = info;
  }

  function onRendererIssue(message:String):Void
  {
    setStatus('3D renderer: $message (View > Renderer Details shows more)');
  }

  function updateDiagnostics():Void
  {
    framesDrawn++;
    final drawCalls:Int = foxlite.renderer.FoxRenderer.drawCalls;
    if (framesDrawn > 20 && drawCalls == 0) blankFrames++;
    else if (drawCalls > 0) blankFrames = 0;
    if (!showDiagnostics && !autoDiagnostics && (blankFrames > 30 || foxlite.renderer.FoxRenderer.issues.length > 0))
    {
      autoDiagnostics = true;
      showDiagnostics = true;
      setStatus('The 3D view has a problem, the details are over it. View > Renderer Details hides them.');
    }
    diagnostics.visible = showDiagnostics;
    if (!showDiagnostics || framesDrawn % 15 != 0) return;
    var text:String = viewport.scene.describe();
    if (blankFrames > 30) text = 'Nothing was drawn in the last frames.\n' + text;
    if (instance.errors.length > 0) text += '\nScene: ' + instance.errors.join(' | ');
    diagnostics.text = text;
  }

  function buildShortcuts():Void
  {
    final keys:Shortcuts = new Shortcuts();
    shortcuts = keys;
    CommandPalette.clear();
    function bind(combo:String, title:String, action:Void->Void):Void
    {
      final guarded:Void->Void = () -> if (!viewport.flying && !viewport.transforming) action();
      keys.add(combo, guarded);
      if (title.length > 0) CommandPalette.register(title, action, combo, 'Scene');
    }
    bind('Ctrl+Z', 'Undo', undo);
    bind('Ctrl+Y', 'Redo', redo);
    bind('Ctrl+Shift+Z', '', redo);
    bind('Ctrl+S', 'Save Scene', saveFile);
    bind('Ctrl+N', 'New Scene', askNewScene);
    bind('Ctrl+O', 'Open Scene', openFile);
    bind('Ctrl+D', 'Duplicate', duplicateSelected);
    bind('Ctrl+C', 'Copy', copySelected);
    bind('Ctrl+V', 'Paste', pasteClipboard);
    bind('Ctrl+G', 'Group', groupSelected);
    bind('Ctrl+A', 'Select All', selectAll);
    bind('Delete', 'Delete', deleteSelected);
    bind('Tab', 'Next Object', () -> cycleSelection(1));
    bind('Shift+Tab', 'Previous Object', () -> cycleSelection(-1));
    bind('Q', 'Select Tool', () -> setTool(SELECT));
    bind('W', 'Move Tool', () -> setTool(MOVE));
    bind('E', 'Rotate Tool', () -> setTool(ROTATE));
    bind('R', 'Scale Tool', () -> setTool(SCALE));
    bind('L', 'Local or World Axes', () -> setLocalAxes(!viewport.localAxes));
    bind('G', 'Toggle Snapping', toggleSnap);
    bind('H', 'Show or Hide Selection', toggleVisible);
    bind('B', 'Put on the Ground', dropToGround);
    bind('F', 'Focus Selection', focusSelected);
    bind('Shift+F', 'Show Everything', focusAll);
    bind('Home', 'Look from the Start Camera', goToStartView);
    bind('1', 'Front View', () -> viewFrom(0, 0, 'Front'));
    bind('3', 'Right View', () -> viewFrom(90, 0, 'Right'));
    bind('7', 'Top View', () -> viewFrom(0, -89, 'Top'));
    bind('Shift+G', 'Toggle Grid', toggleGrid);
    bind('Shift+I', 'Toggle Icons', toggleIcons);
    bind('N', 'Toggle Panels', togglePanels);
    bind('P', 'Play Scene', playScene);
    CommandPalette.register('Put the Start Camera Here', useCurrentView, '', 'Scene');
    CommandPalette.register('Renderer Details', toggleDiagnostics, '', 'Scene');
    CommandPalette.register('Exit Editor', exitEditor, 'Escape', 'Scene');
    keys.add('Escape', () ->
    {
      if (EditorUI.popupOpen) EditorUI.closePopup();
      else if (!viewport.cancelTransform()) exitEditor();
    });
    CommandPalette.bind(keys);
    keys.listen();
  }

  /**
   * Keeps how the scene is now, to be able to come back to it.
   */
  public function commitHistory():Void
  {
    final current:String = Scene3DData.serialize(data);
    if (current == snapshot) return;
    history.push(snapshot);
    if (history.length > HISTORY_LIMIT) history.shift();
    future = [];
    snapshot = current;
  }

  function restore(text:String):Void
  {
    final parsed:Null<Dynamic> = Scene3DData.parse(text);
    if (parsed == null) return;
    data = parsed;
    snapshot = text;
    instance.setData(data);
    refreshAll();
  }

  function undo():Void
  {
    commitHistory();
    if (history.length == 0)
    {
      setStatus('Nothing to undo.');
      return;
    }
    future.push(snapshot);
    restore(history.pop());
    setStatus('Undone.');
  }

  function redo():Void
  {
    commitHistory();
    if (future.length == 0)
    {
      setStatus('Nothing to redo.');
      return;
    }
    history.push(snapshot);
    restore(future.pop());
    setStatus('Redone.');
  }

  function askNewScene():Void
  {
    Dialogs.prompt('Name of the new scene', 'New 3D Scene', 'Untitled', newScene);
  }

  function newScene(?name:String):Void
  {
    final kind:String = Scene3DData.string(data, 'kind', 'game');
    final fresh:Dynamic = Scene3DData.defaults(kind);
    if (name != null && name.trim().length > 0) fresh.name = name.trim();
    openData(fresh, '');
    setStatus('New $kind scene.');
  }

  function loadModScene(id:String):Void
  {
    if (id.length == 0) return;
    openData(Scene3DData.load(id), id);
    savedSnapshot = snapshot;
    setStatus('Loaded $id.');
  }

  function openFile():Void
  {
    FileUtil.browseForFile('Open 3D Scene', [FileUtil.FILE_FILTER_JSON], function(file:funkin.util.file.FileUtil.SelectedFileData):Void
    {
      final parsed:Null<Dynamic> = Scene3DData.parse(file?.bytes?.toString() ?? '');
      if (parsed == null)
      {
        setStatus('That file is not a 3D scene.');
        return;
      }
      openData(parsed, haxe.io.Path.withoutExtension(file.name));
      savedSnapshot = snapshot;
      setStatus('Opened ${file.name}.');
    });
  }

  function openData(value:Dynamic, path:String):Void
  {
    commitHistory();
    data = value;
    filePath = path;
    instance.setData(data);
    selection.resize(0);
    refreshAll();
    commitHistory();
    instance.root.update(0);
    focusAll();
  }

  function fileId():String
  {
    if (filePath.length > 0) return haxe.io.Path.withoutDirectory(filePath);
    final name:String = Scene3DData.string(data, 'name', 'scene').toLowerCase();
    final cleaned:String = ~/[^a-z0-9_-]+/g.replace(name, '-');
    return cleaned.length > 0 ? cleaned : 'scene';
  }

  function saveFile():Void
  {
    commitHistory();
    final id:String = fileId();
    final saving:String = snapshot;
    FileUtil.saveFile('Save 3D Scene', haxe.io.Bytes.ofString(saving), [FileUtil.FILE_FILTER_JSON], function(path:String):Void
    {
      savedSnapshot = saving;
      setStatus('Saved to $path. Put it in data/${Scene3DData.PATH_PREFIX}$id.json of your mod.');
    }, null, '$id.json');
  }

  function playScene():Void
  {
    commitHistory();
    final saved:Dynamic = Scene3DData.copy(data);
    final path:String = filePath;
    final id:String = fileId();
    final orbit = viewport.orbit;
    final view:Array<Float> = [orbit.targetX, orbit.targetY, orbit.targetZ, orbit.distance, orbit.yaw, orbit.pitch];
    final returnTo = {saved: savedSnapshot, view: view, selection: selection.copy()};
    Scene3DData.setPreview(id, saved);
    funkin.ui.transition.Transition.switchState(() -> new funkin.ui.scene3d.Scene3DPlayState(id, saved, () ->
    {
      Scene3DData.setPreview(id, null);
      kept = returnTo;
      funkin.ui.transition.Transition.switchState(() -> new Scene3DEditorState(saved, path), {assetQuery: funkin.ui.transition.Transition.NO_ASSETS});
    }), {assetQuery: funkin.ui.transition.Transition.NO_ASSETS});
  }

  function exitEditor():Void
  {
    commitHistory();
    if (snapshot == savedSnapshot)
    {
      funkin.ui.debug.DebugMenuState.leaveEditor();
      return;
    }
    Dialogs.confirm('You have unsaved changes in this scene.\n\nLeave the editor anyway?', 'Leave Editor', () -> funkin.ui.debug.DebugMenuState.leaveEditor());
  }

  function setStatus(text:String):Void
  {
    if (statusLabel != null) statusLabel.text = text;
  }

  override public function destroy():Void
  {
    EditorUI.closePopup();
    shortcuts?.unlisten();
    foxlite.renderer.FoxRenderer.onIssue.remove(onRendererIssue);
    instance?.destroy();
    super.destroy();
  }
}
#end
