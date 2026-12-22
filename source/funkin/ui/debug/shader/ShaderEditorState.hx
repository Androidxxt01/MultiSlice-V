package funkin.ui.debug.shader;

#if FEATURE_HAXEUI
import flixel.addons.display.FlxRuntimeShader;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.data.character.CharacterRegistry;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.data.stage.StageRegistry;
import funkin.graphics.FunkinCamera;
import funkin.graphics.shaders.RuntimePostEffectShader;
import funkin.input.Cursor;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.play.character.BaseCharacter;
import funkin.play.character.BaseCharacter.CharacterType;
import funkin.play.notes.Strumline;
import funkin.play.stage.Stage;
import funkin.ui.debug.EditorUI;
import funkin.ui.debug.shader.ShaderCompiler.ShaderIssue;
import funkin.ui.debug.shader.ShaderCompiler.ShaderResult;
import funkin.ui.debug.shader.ShaderExport.ShaderTarget;
import funkin.ui.debug.shader.ShaderUniforms.ShaderUniform;
import funkin.ui.haxeui.HaxeUITouch;
import funkin.ui.haxeui.components.editors.code.CodeArea;
import funkin.ui.haxeui.components.editors.code.CodeHighlighter;
import funkin.ui.scaling.FullScreenScaleMode;
import funkin.util.file.FileUtil;
import funkin.util.mobile.DeviceSupport;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.HorizontalSlider;
import haxe.ui.components.Label;
import haxe.ui.components.TextField;
import haxe.ui.containers.Grid;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ListView;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.TabView;
import haxe.ui.containers.VBox;
import haxe.ui.core.Component;
import haxe.ui.focus.FocusManager;
import openfl.display.BitmapData;
import openfl.display.ShaderInput;
import openfl.filters.ShaderFilter;
import openfl.net.FileFilter;

typedef ShaderDraft =
{
  var fragment:String;
  var vertex:String;
  var useVertex:Bool;
  var name:String;
  var values:Map<String, Array<Float>>;
  var textures:Map<String, String>;
}

class ShaderEditorState extends UIState
{
  static final DEFAULT_STAGE:String = 'mainStage';

  static final DANCE_INTERVAL:Float = 0.6;

  static final LIVE_DELAY:Float = 0.6;

  static final BAR_COLOR:Int = 0x16181D;

  static final PANEL_COLOR:Int = 0x22252B;

  static final ACCENT_COLOR:Int = 0x2F6FED;

  static final ERROR_COLOR:Int = 0xFF8A8A;

  static final MAX_SHOWN_ISSUES:Int = 4;

  static var draft:Null<ShaderDraft> = null;

  static var codeSize:Int = 0;

  static var lastMod:String = '';

  var camGame:FunkinCamera;

  var camHUD:FunkinCamera;

  var camUI:FunkinCamera;

  var stage:Null<Stage> = null;

  var hudStrumline:Null<Strumline> = null;

  var hudText:FlxText;

  var shader:Null<FlxRuntimeShader> = null;

  var uniforms:Array<ShaderUniform> = [];

  var shaderTime:Float = 0;

  var frameCount:Int = 0;

  var danceTimer:Float = 0;

  var baseZoom:Float = 1;

  var viewScale:Float = 1;

  var panelVisible:Bool = true;

  var keyboardTop:Float = 0;

  var ready:Bool = false;

  var topBar:HBox;

  var showButton:Button;

  var sidePanel:VBox;

  var codePanel:VBox;

  var tabs:TabView;

  var fragmentTab:Button;

  var vertexTab:Button;

  var fragmentArea:CodeArea;

  var vertexArea:CodeArea;

  var vertexBox:VBox;

  var useVertex:CheckBox;

  var undoButton:Button;

  var redoButton:Button;

  var issueList:ListView;

  var issues:Array<ShaderIssue> = [];

  var statusLabel:Label;

  var caretLabel:Label;

  var nameLabel:Label;

  var liveCheck:CheckBox;

  var originalButton:Button;

  var pauseButton:Button;

  var speedSlider:HorizontalSlider;

  var speedLabel:Label;

  var timeLabel:Label;

  var valuesPanel:ShaderValuesPanel;

  var stageDropDown:DropDown;

  var zoomSlider:HorizontalSlider;

  var zoomLabel:Label;

  var hudCheck:CheckBox;

  var danceCheck:CheckBox;

  var targetGame:CheckBox;

  var targetHUD:CheckBox;

  var targetStage:CheckBox;

  var targetBoyfriend:CheckBox;

  var targetGirlfriend:CheckBox;

  var targetDad:CheckBox;

  var templateDropDown:DropDown;

  var modShaderDropDown:DropDown;

  var modDropDown:DropDown;

  var exportNameField:TextField;

  var compiledFragment:String = '';

  var compiledVertex:String = '';

  var liveTimer:Float = 0;

  var liveDirty:Bool = false;

  var overwritePath:String = '';

  var dragging:Bool = false;

  var dragX:Float = 0;

  var dragY:Float = 0;

  public static function queryAssets(type:funkin.assets.Assets.AssetType):Array<funkin.assets.Paths.AssetPath>
  {
    final results:Array<funkin.assets.Paths.AssetPath> = [];
    try
    {
      for (path in StageRegistry.instance.queryAssets(type, DEFAULT_STAGE, {})) results.push(path);
      for (id in ['bf', 'gf', 'dad'])
      {
        for (path in CharacterRegistry.instance.queryAssets(type, id)) results.push(path);
      }
    }
    catch (e:Dynamic) {}
    return results;
  }

  override public function create():Void
  {
    FlxG.sound.music?.stop();

    camGame = new FunkinCamera('shaderGame');
    camHUD = new FunkinCamera('shaderHUD');
    camHUD.bgColor.alpha = 0;
    camUI = new FunkinCamera('shaderUI');
    camUI.bgColor.alpha = 0;
    FlxG.cameras.reset(camGame);
    FlxG.cameras.add(camHUD, false);
    FlxG.cameras.add(camUI, false);
    FlxG.cameras.setDefaultDrawTarget(camGame, true);

    super.create();
    root.cameras = [camUI];

    if (codeSize == 0) codeSize = HaxeUITouch.touchSized ? 17 : 14;
    loadStage(DEFAULT_STAGE);
    buildHUD();
    buildTopBar();
    buildSidePanel();
    buildCodePanel();
    layoutPanels();
    ready = true;

    #if mobile
    DeviceSupport.onKeyboardChange.add(onKeyboard);
    #end

    Cursor.show();
    if (draft != null) restoreDraft(draft);
    else
      loadTemplate('Basic');
  }

  function loadStage(id:String):Void
  {
    clearShaderTargets();
    if (stage != null)
    {
      remove(stage, true);
      try
      {
        stage.destroy();
      }
      catch (e:Dynamic) {}
      stage = null;
    }

    try
    {
      final created:Null<Stage> = StageRegistry.instance.fetchEntry(id);
      if (created == null)
      {
        setStatus('Stage $id was not found.', true);
        return;
      }
      created.revive();
      final event:ScriptEvent = ScriptEvent.get(CREATE);
      ScriptEventDispatcher.callEvent(created, event);
      event.finish();
      created.cameras = [camGame];
      insert(0, created);
      addCharacter(created, 'gf', GF);
      addCharacter(created, 'dad', DAD);
      addCharacter(created, 'bf', BF);
      created.refresh();
      stage = created;
      focusStage();
    }
    catch (e:Dynamic)
    {
      setStatus('Could not load stage $id: $e', true);
    }
  }

  function addCharacter(target:Stage, id:String, type:CharacterType):Void
  {
    try
    {
      final character:Null<BaseCharacter> = CharacterRegistry.instance.fetchEntry(id);
      if (character == null) return;
      character.cameras = [camGame];
      target.addCharacter(character, type);
    }
    catch (e:Dynamic) {}
  }

  function focusStage():Void
  {
    if (stage == null) return;
    baseZoom = stage.camZoom;
    applyZoom();
    final boyfriend:Null<BaseCharacter> = stage.getBoyfriend();
    final dad:Null<BaseCharacter> = stage.getDad();
    if (boyfriend != null && dad != null)
    {
      final left = dad.getMidpoint();
      final right = boyfriend.getMidpoint();
      camGame.focusOn(left.add(right.x, right.y).scale(0.5));
      left.put();
      right.put();
    }
  }

  function applyZoom():Void
  {
    final multiplier:Float = zoomSlider != null ? zoomSlider.pos / 100 : 1;
    final centerX:Float = camGame.scroll.x + camGame.width / 2;
    final centerY:Float = camGame.scroll.y + camGame.height / 2;
    camGame.zoom = baseZoom * Math.max(0.05, multiplier) * viewScale;
    camGame.scroll.set(centerX - camGame.width / 2, centerY - camGame.height / 2);
    if (zoomLabel != null) zoomLabel.text = '${Math.round(multiplier * 100)}%';
  }

  function setPreview(x:Float, y:Float, scale:Float):Void
  {
    final centerX:Float = camGame.scroll.x + camGame.width / 2;
    final centerY:Float = camGame.scroll.y + camGame.height / 2;
    final width:Int = Math.round(FlxG.width * scale);
    final height:Int = Math.round(FlxG.height * scale);
    viewScale = scale;
    for (camera in [camGame, camHUD])
    {
      camera.setPosition(Math.round(x), Math.round(y));
      camera.setSize(width, height);
    }
    camGame.scroll.set(centerX - width / 2, centerY - height / 2);
    camHUD.zoom = scale;
    camHUD.scroll.set((FlxG.width - width) / 2, (FlxG.height - height) / 2);
    applyZoom();
  }

  function buildHUD():Void
  {
    try
    {
      final strumline:Strumline = new Strumline(NoteStyleRegistry.instance.fetchDefault(), false, 1.0);
      strumline.x = FlxG.width / 2 + Constants.STRUMLINE_X_OFFSET;
      strumline.y = Preferences.downscroll ? FlxG.height - strumline.height - Constants.STRUMLINE_Y_OFFSET : Constants.STRUMLINE_Y_OFFSET;
      strumline.cameras = [camHUD];
      add(strumline);
      hudStrumline = strumline;
    }
    catch (e:Dynamic)
    {
      hudStrumline = null;
    }

    hudText = new FlxText(0, FlxG.height - 60, FlxG.width, 'Score: 0 | Misses: 0 | Rating: ?', 20);
    hudText.alignment = CENTER;
    hudText.setBorderStyle(OUTLINE, FlxColor.BLACK, 2);
    hudText.cameras = [camHUD];
    add(hudText);
  }

  static function bar(color:Int, height:Float):HBox
  {
    final result:HBox = new HBox();
    result.height = height;
    result.customStyle.backgroundColor = color;
    result.customStyle.paddingLeft = 8;
    result.customStyle.paddingRight = 8;
    result.customStyle.paddingTop = 4;
    result.customStyle.paddingBottom = 4;
    result.customStyle.horizontalSpacing = 6;
    return result;
  }

  static function spacer():Component
  {
    final result:Component = new Component();
    result.percentWidth = 100;
    return result;
  }

  static function centered<T:Component>(component:T):T
  {
    component.verticalAlign = 'center';
    return component;
  }

  static function barHeight():Float
  {
    return HaxeUITouch.touchSized ? 50 : 38;
  }

  function place(component:Component):Void
  {
    component.cameras = [camUI];
    add(component);
  }

  function buildTopBar():Void
  {
    topBar = bar(BAR_COLOR, barHeight());
    topBar.addComponent(centered(EditorUI.button('Exit', exitEditor)));
    final title:Label = EditorUI.label('Shader Editor');
    title.customStyle.fontBold = true;
    title.customStyle.fontSize = 16;
    title.customStyle.marginLeft = 6;
    topBar.addComponent(centered(title));
    nameLabel = EditorUI.label('');
    nameLabel.customStyle.color = 0x9AA3B2;
    topBar.addComponent(centered(nameLabel));
    topBar.addComponent(spacer());
    liveCheck = EditorUI.check('Live', true, function(selected:Bool):Void
    {
      if (ready && selected) liveDirty = isEdited();
    });
    topBar.addComponent(centered(liveCheck));
    originalButton = EditorUI.button('Show Original', () -> refreshTargets());
    originalButton.toggle = true;
    topBar.addComponent(centered(originalButton));
    topBar.addComponent(centered(EditorUI.button('Hide Panels', togglePanels)));
    final apply:Button = EditorUI.button('Apply', applyCode);
    apply.customStyle.backgroundColor = ACCENT_COLOR;
    apply.customStyle.color = 0xFFFFFF;
    topBar.addComponent(centered(apply));
    place(topBar);

    showButton = EditorUI.button('Show Panels', togglePanels);
    showButton.hidden = true;
    place(showButton);
  }

  function buildSidePanel():Void
  {
    sidePanel = new VBox();
    sidePanel.customStyle.verticalSpacing = 0;
    sidePanel.customStyle.backgroundColor = PANEL_COLOR;

    final timeBar:HBox = bar(BAR_COLOR, barHeight());
    timeBar.percentWidth = 100;
    pauseButton = EditorUI.button('Pause', () -> pauseButton.text = pauseButton.selected ? 'Play' : 'Pause');
    pauseButton.toggle = true;
    timeBar.addComponent(centered(pauseButton));
    timeBar.addComponent(centered(EditorUI.button('Restart', () ->
    {
      shaderTime = 0;
      frameCount = 0;
    })));
    timeLabel = EditorUI.label('0.00 s', 74);
    timeBar.addComponent(centered(timeLabel));
    timeBar.addComponent(spacer());
    timeBar.addComponent(centered(EditorUI.label('Speed')));
    speedSlider = new HorizontalSlider();
    speedSlider.width = 120;
    speedSlider.min = 0;
    speedSlider.max = 4;
    speedSlider.step = 0.1;
    speedSlider.pos = 1;
    speedSlider.onChange = _ -> speedLabel.text = '${EditorUI.formatNumber(speedSlider.pos, 1)}x';
    timeBar.addComponent(centered(speedSlider));
    speedLabel = EditorUI.label('1x', 34);
    timeBar.addComponent(centered(speedLabel));
    sidePanel.addComponent(timeBar);

    tabs = new TabView();
    tabs.percentWidth = 100;
    tabs.percentHeight = 100;
    if (HaxeUITouch.touchSized) tabs.buttonHeight = 40;
    sidePanel.addComponent(tabs);

    valuesPanel = new ShaderValuesPanel();
    valuesPanel.onValue = pushUniform;
    valuesPanel.onPickTexture = pickTexture;
    page('Values').addComponent(valuesPanel);
    buildScenePage(page('Scene'));
    buildShadersPage(page('Shaders'));
    buildExportPage(page('Export'));
    tabs.pageIndex = 0;
    place(sidePanel);
  }

  function page(text:String):VBox
  {
    final built = EditorUI.panel(100, 100);
    built.scroll.percentWidth = 100;
    built.scroll.percentHeight = 100;
    built.scroll.customStyle.borderSize = 0;
    built.scroll.text = text;
    tabs.addComponent(built.scroll);
    return built.content;
  }

  function buildScenePage(content:VBox):Void
  {
    content.addComponent(EditorUI.label('Put the shader on'));
    final grid:Grid = new Grid();
    grid.columns = 3;
    grid.percentWidth = 100;
    targetGame = target(grid, 'Game camera', true);
    targetHUD = target(grid, 'HUD camera', false);
    targetStage = target(grid, 'Stage props', false);
    targetBoyfriend = target(grid, 'Boyfriend', false);
    targetGirlfriend = target(grid, 'Girlfriend', false);
    targetDad = target(grid, 'Opponent', false);
    content.addComponent(grid);

    stageDropDown = EditorUI.dropDown(EditorUI.sorted(StageRegistry.instance.listEntryIds()), true);
    EditorUI.select(stageDropDown, DEFAULT_STAGE);
    stageDropDown.onChange = function(_):Void
    {
      final id:String = EditorUI.selectedId(stageDropDown, DEFAULT_STAGE);
      if (stage != null && stage.id == id) return;
      loadStage(id);
      refreshTargets();
    };
    content.addComponent(EditorUI.labeled('Stage', stageDropDown, 60));

    final zoomRow:HBox = EditorUI.row();
    zoomRow.addComponent(centered(EditorUI.label('Zoom', 60)));
    zoomSlider = new HorizontalSlider();
    zoomSlider.percentWidth = 100;
    zoomSlider.min = 10;
    zoomSlider.max = 400;
    zoomSlider.step = 5;
    zoomSlider.pos = 100;
    zoomSlider.onChange = _ -> applyZoom();
    zoomRow.addComponent(centered(zoomSlider));
    zoomLabel = EditorUI.label('100%', 44);
    zoomRow.addComponent(centered(zoomLabel));
    zoomRow.addComponent(centered(EditorUI.button('Reset', () ->
    {
      zoomSlider.pos = 100;
      focusStage();
    })));
    content.addComponent(zoomRow);

    final shown:HBox = EditorUI.row();
    hudCheck = EditorUI.check('Show the HUD', true, selected -> camHUD.visible = selected);
    danceCheck = EditorUI.check('Characters dance', true);
    shown.addComponent(hudCheck);
    shown.addComponent(danceCheck);
    content.addComponent(shown);
  }

  function target(grid:Grid, text:String, selected:Bool):CheckBox
  {
    final check:CheckBox = EditorUI.check(text, selected, _ -> refreshTargets());
    grid.addComponent(check);
    return check;
  }

  function buildShadersPage(content:VBox):Void
  {
    templateDropDown = EditorUI.dropDown(ShaderTemplates.NAMES);
    final templateRow:HBox = EditorUI.labeled('Template', templateDropDown, 90);
    templateRow.addComponent(EditorUI.button('Load', () -> loadTemplate(EditorUI.selectedId(templateDropDown, 'Basic'))));
    content.addComponent(templateRow);

    modShaderDropDown = EditorUI.dropDown([], true);
    final modRow:HBox = EditorUI.labeled('From game', modShaderDropDown, 90);
    modRow.addComponent(EditorUI.button('Load', loadModShader));
    content.addComponent(modRow);
    refreshModShaders();

    exportNameField = EditorUI.textField('shader', 'Shader file name');
    exportNameField.onChange = _ -> refreshName();
    content.addComponent(EditorUI.labeled('File name', exportNameField, 90));
    final files:HBox = EditorUI.row();
    files.addComponent(EditorUI.button('Open File', openShader));
    files.addComponent(EditorUI.button('Save .frag', saveShader));
    files.addComponent(EditorUI.button('Save .vert', saveVertex));
    content.addComponent(files);

    #if sys
    final mods:Array<String> = [for (mod in loadedMods()) mod.id];
    if (mods.length > 0)
    {
      modDropDown = EditorUI.dropDown(mods);
      if (lastMod.length > 0) EditorUI.select(modDropDown, lastMod);
      final saveRow:HBox = EditorUI.labeled('Mod', modDropDown, 90);
      saveRow.addComponent(EditorUI.button('Save to Mod', saveToMod));
      content.addComponent(saveRow);
    }
    #end
    content.addComponent(EditorUI.wrapLabel('Shadertoy code works too: paste it in the code area and press Apply.'));
  }

  function buildExportPage(content:VBox):Void
  {
    content.addComponent(EditorUI.wrapLabel('Copies the code that loads this shader with the current values and targets. Save the shader as shaders/<name>.frag in your mod first.'));
    final row:HBox = EditorUI.row();
    row.addComponent(EditorUI.button('Copy HScript', () -> copyExport(false)));
    row.addComponent(EditorUI.button('Copy Lua', () -> copyExport(true)));
    content.addComponent(row);
  }

  function buildCodePanel():Void
  {
    codePanel = new VBox();
    codePanel.customStyle.verticalSpacing = 0;
    codePanel.customStyle.backgroundColor = PANEL_COLOR;

    final tools:HBox = bar(BAR_COLOR, barHeight());
    tools.percentWidth = 100;
    fragmentTab = EditorUI.button('Fragment', () -> showCode(false));
    fragmentTab.toggle = true;
    vertexTab = EditorUI.button('Vertex', () -> showCode(true));
    vertexTab.toggle = true;
    tools.addComponent(centered(fragmentTab));
    tools.addComponent(centered(vertexTab));
    tools.addComponent(spacer());
    undoButton = EditorUI.button('Undo', () -> currentArea().undo());
    redoButton = EditorUI.button('Redo', () -> currentArea().redo());
    tools.addComponent(centered(undoButton));
    tools.addComponent(centered(redoButton));
    tools.addComponent(centered(EditorUI.button('A-', () -> resizeCode(-1))));
    tools.addComponent(centered(EditorUI.button('A+', () -> resizeCode(1))));
    codePanel.addComponent(tools);

    fragmentArea = makeArea();
    codePanel.addComponent(fragmentArea);

    vertexBox = new VBox();
    vertexBox.percentWidth = 100;
    vertexBox.percentHeight = 100;
    useVertex = EditorUI.check('Use this vertex shader', false, _ -> codeChanged());
    useVertex.customStyle.marginLeft = 8;
    useVertex.customStyle.marginTop = 6;
    vertexBox.addComponent(useVertex);
    vertexArea = makeArea();
    vertexBox.addComponent(vertexArea);
    codePanel.addComponent(vertexBox);

    issueList = new ListView();
    issueList.percentWidth = 100;
    issueList.height = 0;
    issueList.hidden = true;
    issueList.onChange = _ -> openIssue();
    codePanel.addComponent(issueList);

    final foot:HBox = bar(BAR_COLOR, 26);
    foot.percentWidth = 100;
    statusLabel = EditorUI.label('');
    statusLabel.percentWidth = 100;
    foot.addComponent(centered(statusLabel));
    caretLabel = EditorUI.label('');
    caretLabel.customStyle.color = 0x9AA3B2;
    foot.addComponent(centered(caretLabel));
    codePanel.addComponent(foot);

    showCode(false);
    place(codePanel);
  }

  function makeArea():CodeArea
  {
    final area:CodeArea = new CodeArea();
    area.percentWidth = 100;
    area.percentHeight = 100;
    area.fontSize = codeSize;
    area.tokenizer = CodeHighlighter.glsl;
    area.onCodeChange = codeChanged;
    return area;
  }

  function resizeCode(step:Int):Void
  {
    codeSize = Std.int(Math.max(10, Math.min(28, codeSize + step)));
    fragmentArea.fontSize = codeSize;
    vertexArea.fontSize = codeSize;
  }

  function showCode(vertex:Bool):Void
  {
    fragmentTab.selected = !vertex;
    vertexTab.selected = vertex;
    for (tab in [fragmentTab, vertexTab])
    {
      tab.customStyle.backgroundColor = tab.selected ? 0x3A4356 : null;
      tab.customStyle.color = tab.selected ? 0xFFFFFF : null;
      tab.invalidateComponentStyle();
    }
    fragmentArea.hidden = vertex;
    vertexBox.hidden = !vertex;
    vertexArea.hidden = !vertex;
  }

  function currentArea():CodeArea
  {
    return vertexTab.selected ? vertexArea : fragmentArea;
  }

  function layoutPanels():Void
  {
    final inset:Float = FullScreenScaleMode.gameNotchSize.x;
    final top:Float = topBar.height;
    topBar.hidden = sidePanel.hidden = codePanel.hidden = !panelVisible;
    showButton.hidden = panelVisible;
    if (!panelVisible)
    {
      Main.debugDisplayMinY = 0;
      setPreview(0, 0, 1);
      showButton.left = FlxG.width - inset - 130;
      showButton.top = 10;
      return;
    }

    Main.reserveTopArea(top);
    final width:Float = FlxG.width - inset * 2;
    final codeWidth:Float = Math.round(Math.max(480, Math.min(720, width * 0.44)));
    final sideWidth:Float = width - codeWidth;
    final room:Float = FlxG.height - top;
    topBar.left = 0;
    topBar.top = 0;
    topBar.width = FlxG.width;
    topBar.customStyle.paddingLeft = 8 + inset;
    topBar.customStyle.paddingRight = 8 + inset;
    topBar.invalidateComponentStyle();

    final scale:Float = Math.min(sideWidth / FlxG.width, room * 0.56 / FlxG.height);
    final previewHeight:Float = Math.round(FlxG.height * scale);
    setPreview(inset + (sideWidth - FlxG.width * scale) / 2, top, scale);

    sidePanel.left = inset;
    sidePanel.top = top + previewHeight;
    sidePanel.width = sideWidth;
    sidePanel.height = room - previewHeight;

    codePanel.left = inset + sideWidth;
    codePanel.top = top;
    codePanel.width = codeWidth;
    codePanel.height = Math.max(160, (keyboardTop > 0 ? keyboardTop : FlxG.height) - top);
  }

  #if mobile
  function onKeyboard(visible:Bool, height:Int):Void
  {
    final covered:Float = height * FlxG.height / Math.max(1, FlxG.stage.stageHeight);
    keyboardTop = visible && height > 0 && currentArea().hasFocus() ? FlxG.height - covered : 0;
    if (panelVisible) layoutPanels();
  }
  #end

  function togglePanels():Void
  {
    panelVisible = !panelVisible;
    layoutPanels();
  }

  override public function onResize(width:Int, height:Int):Void
  {
    super.onResize(width, height);
    if (ready) layoutPanels();
  }

  function setItems(dropDown:DropDown, items:Array<{id:String, text:String}>):Void
  {
    dropDown.dataSource.clear();
    for (item in items) dropDown.dataSource.add(item);
    if (items.length > 0) dropDown.selectedIndex = 0;
  }

  function refreshModShaders():Void
  {
    final found:Array<String> = [];
    final counts:Map<String, Int> = [];
    for (id in openfl.utils.Assets.list())
    {
      if (!id.toLowerCase().endsWith('.frag') || found.contains(id)) continue;
      found.push(id);
      final short:String = shortName(id);
      counts.set(short, (counts.get(short) ?? 0) + 1);
    }
    final items:Array<{id:String, text:String}> = [];
    for (id in found)
    {
      final short:String = shortName(id);
      items.push({id: id, text: (counts.get(short) ?? 0) > 1 ? '$short (${haxe.io.Path.directory(id)})' : short});
    }
    items.sort((a, b) -> a.text < b.text ? -1 : (a.text > b.text ? 1 : 0));
    setItems(modShaderDropDown, items);
  }

  static function shortName(id:String):String
  {
    return haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(id));
  }

  function loadModShader():Void
  {
    final id:String = EditorUI.selectedId(modShaderDropDown, '');
    if (id.length == 0) return;
    try
    {
      final vertexId:String = haxe.io.Path.withoutExtension(id) + '.vert';
      final hasVertex:Bool = openfl.utils.Assets.exists(vertexId);
      loadCode(openfl.utils.Assets.getText(id), hasVertex ? openfl.utils.Assets.getText(vertexId) : null, shortName(id));
    }
    catch (e:Dynamic)
    {
      setStatus('Could not load ${shortName(id)}: $e', true);
    }
  }

  function loadTemplate(name:String):Void
  {
    loadCode(ShaderTemplates.get(name), null, name.toLowerCase().replace(' ', '-'));
  }

  function loadCode(fragment:String, vertex:Null<String>, name:String):Void
  {
    if (fragmentArea.code.length == 0) fragmentArea.code = fragment;
    else
      fragmentArea.replaceCode(fragment);
    vertexArea.code = vertex ?? ShaderTemplates.DEFAULT_VERTEX;
    useVertex.selected = vertex != null;
    exportNameField.text = name;
    refreshName();
    valuesPanel.forget();
    showCode(false);
    applyCode();
  }

  function restoreDraft(saved:ShaderDraft):Void
  {
    fragmentArea.code = saved.fragment;
    vertexArea.code = saved.vertex;
    useVertex.selected = saved.useVertex;
    exportNameField.text = saved.name;
    refreshName();
    for (name => values in saved.values) valuesPanel.values.set(name, values);
    for (name => texture in saved.textures) valuesPanel.textures.set(name, texture);
    applyCode();
  }

  function keepDraft():Void
  {
    if (fragmentArea == null) return;
    draft =
      {
        fragment: fragmentArea.getSavedCode(),
        vertex: vertexArea.getSavedCode(),
        useVertex: useVertex.selected,
        name: exportName(),
        values: valuesPanel.values.copy(),
        textures: valuesPanel.textures.copy()
      };
  }

  function refreshName():Void
  {
    nameLabel.text = '${exportName()}.frag';
    overwritePath = '';
  }

  function vertexCode():Null<String>
  {
    return useVertex.selected ? vertexArea.code : null;
  }

  function isEdited():Bool
  {
    return fragmentArea.code != compiledFragment || (vertexCode() ?? '') != compiledVertex;
  }

  function codeChanged():Void
  {
    liveDirty = true;
    liveTimer = 0;
  }

  function applyCode():Void
  {
    final source:String = fragmentArea.code;
    if (ShaderTemplates.isShadertoy(source) && !~/void\s+main\s*\(/.match(source))
    {
      fragmentArea.replaceCode(ShaderTemplates.convertShadertoy(source));
      valuesPanel.forget();
      compile(false);
      if (issues.length == 0) setStatus('Converted from Shadertoy and applied.');
      return;
    }
    compile(false);
  }

  function compile(live:Bool):Void
  {
    final fragment:String = fragmentArea.code;
    final vertex:Null<String> = vertexCode();
    liveDirty = false;
    final result:ShaderResult = ShaderCompiler.compile(fragment, vertex);
    showIssues(result);
    final compiled:Null<FlxRuntimeShader> = result.shader;
    if (compiled == null) return;
    shader = compiled;
    compiledFragment = fragment;
    compiledVertex = vertex ?? '';
    uniforms = ShaderUniforms.parse(fragment);
    if (vertex != null)
    {
      for (entry in ShaderUniforms.parse(vertex))
        if (uniforms.filter(known -> known.name == entry.name).length == 0) uniforms.push(entry);
    }
    valuesPanel.showUniforms(uniforms);
    for (entry in uniforms) pushUniform(entry.name);
    pushAutoUniforms(0);
    refreshTargets();
    setStatus(live ? 'Updated.' : 'Compiled and applied.');
  }

  function showIssues(result:ShaderResult):Void
  {
    issues = result.issues;
    fragmentArea.setErrors([for (issue in issues) if (!issue.vertex && issue.line > 0) issue.line]);
    vertexArea.setErrors([for (issue in issues) if (issue.vertex && issue.line > 0) issue.line]);
    issueList.dataSource.clear();
    for (issue in issues) issueList.dataSource.add({text: ShaderCompiler.describe(issue)});
    issueList.hidden = issues.length == 0;
    issueList.height = Math.min(issues.length, MAX_SHOWN_ISSUES) * (HaxeUITouch.touchSized ? 36 : 28) + 4;
    if (result.shader != null) return;
    if (issues.length == 0) setStatus(result.error, true);
    else
      setStatus('${issues.length} ${issues.length == 1 ? 'error' : 'errors'}. The last working shader is still on.', true);
  }

  function openIssue():Void
  {
    final index:Int = issueList.selectedIndex;
    if (index < 0 || index >= issues.length) return;
    final issue:ShaderIssue = issues[index];
    showCode(issue.vertex);
    if (issue.line > 0) currentArea().goToLine(issue.line);
    haxe.ui.Toolkit.callLater(() -> issueList.selectedIndex = -1);
  }

  function pushUniform(name:String):Void
  {
    final current:Null<FlxRuntimeShader> = shader;
    if (current == null || !current.hasParameter(name) || ShaderUniforms.AUTO_NAMES.contains(name)) return;
    for (entry in uniforms)
    {
      if (entry.name != name) continue;
      if (entry.type == 'sampler2D')
      {
        final texture:String = valuesPanel.textures.get(name) ?? ShaderTextures.NAMES[0];
        current.setBitmapData(name, ShaderTextures.get(texture));
        final input:ShaderInput<BitmapData> = Reflect.field(current.data, name);
        input.wrap = REPEAT;
        input.filter = LINEAR;
        return;
      }
      final values:Array<Float> = valuesPanel.values.get(name) ?? entry.defaults;
      if (ShaderUniforms.isWhole(entry.type)) current.setIntArray(name, [for (value in values) Std.int(value)]);
      else if (ShaderUniforms.isSwitch(entry.type)) current.setBoolArray(name, [for (value in values) value != 0]);
      else
        current.setFloatArray(name, values.copy());
      return;
    }
  }

  function pushAutoUniforms(elapsed:Float):Void
  {
    final current:Null<FlxRuntimeShader> = shader;
    if (current == null) return;
    if (Std.isOfType(current, RuntimePostEffectShader)) (cast current : RuntimePostEffectShader).updateViewInfo(FlxG.width, FlxG.height, camGame);
    for (entry in uniforms)
    {
      if (!current.hasParameter(entry.name)) continue;
      switch (entry.name)
      {
        case 'iTime' | 'uTime' | 'time' | 'iGlobalTime':
          if (entry.type == 'float') current.setFloat(entry.name, shaderTime);
        case 'iTimeDelta':
          if (entry.type == 'float') current.setFloat(entry.name, elapsed);
        case 'iFrame':
          if (entry.type == 'int') current.setInt(entry.name, frameCount);
          else if (entry.type == 'float') current.setFloat(entry.name, frameCount);
        case 'iResolution' | 'uScreenResolution':
          if (entry.size > 1) current.setFloatArray(entry.name, [FlxG.width, FlxG.height, 1.0, 1.0].slice(0, entry.size));
        case 'uCameraBounds':
          if (entry.size == 4) current.setFloatArray(entry.name, [camGame.viewLeft, camGame.viewTop, camGame.viewRight, camGame.viewBottom]);
        case 'uFrameBounds':
          if (entry.size == 4) current.setFloatArray(entry.name, [0.0, 0.0, 1.0, 1.0]);
        case 'iMouse':
          final x:Float = (FlxG.mouse.gameX - camGame.x) / viewScale;
          final y:Float = FlxG.height - (FlxG.mouse.gameY - camGame.y) / viewScale;
          final pressed:Float = FlxG.mouse.pressed ? 1 : 0;
          if (entry.size > 1) current.setFloatArray(entry.name, [x, y, pressed, 0.0].slice(0, entry.size));
        default:
      }
    }
  }

  function refreshTargets():Void
  {
    if (!ready) return;
    clearShaderTargets();
    final current:Null<FlxRuntimeShader> = shader;
    if (current == null || originalButton.selected) return;
    if (targetGame.selected) camGame.filters = [new ShaderFilter(current)];
    if (targetHUD.selected) camHUD.filters = [new ShaderFilter(current)];
    if (stage == null) return;
    if (targetStage.selected)
    {
      for (member in stage.members)
      {
        if (member == null || Std.isOfType(member, BaseCharacter)) continue;
        member.shader = current;
      }
    }
    if (targetBoyfriend.selected) setCharacterShader(stage.getBoyfriend(), current);
    if (targetGirlfriend.selected) setCharacterShader(stage.getGirlfriend(), current);
    if (targetDad.selected) setCharacterShader(stage.getDad(), current);
  }

  function setCharacterShader(character:Null<BaseCharacter>, current:Null<FlxRuntimeShader>):Void
  {
    if (character != null) character.shader = current;
  }

  function clearShaderTargets():Void
  {
    if (camGame != null) camGame.filters = [];
    if (camHUD != null) camHUD.filters = [];
    if (stage == null) return;
    for (member in stage.members)
    {
      if (member != null) member.shader = null;
    }
  }

  function pickTexture(uniform:String):Void
  {
    FileUtil.browseForFile('Open Image', [new FileFilter('PNG or JPG image', '*.png;*.jpg;*.jpeg')], function(file:funkin.util.file.FileUtil.SelectedFileData):Void
    {
      final bytes:Null<haxe.io.Bytes> = file?.bytes;
      final bitmap:Null<BitmapData> = bytes == null ? null : BitmapData.fromBytes(bytes);
      if (bitmap == null)
      {
        setStatus('Could not read that image.', true);
        return;
      }
      ShaderTextures.add(file.name, bitmap);
      valuesPanel.textures.set(uniform, file.name);
      valuesPanel.showUniforms(uniforms, true);
      pushUniform(uniform);
    });
  }

  function openShader():Void
  {
    FileUtil.browseForFile('Open Shader', [new FileFilter('GLSL Shader', '*.frag;*.glsl;*.fs;*.txt')], function(file:funkin.util.file.FileUtil.SelectedFileData):Void
    {
      final text:Null<String> = file?.bytes?.toString();
      if (text == null)
      {
        setStatus('Could not read that file.', true);
        return;
      }
      loadCode(text, null, haxe.io.Path.withoutExtension(file.name));
    });
  }

  function saveShader():Void
  {
    final bytes:haxe.io.Bytes = haxe.io.Bytes.ofString(fragmentArea.getSavedCode());
    FileUtil.saveFile('Save Shader', bytes, [new FileFilter('GLSL Fragment Shader', '*.frag')], function(path:String):Void
    {
      exportNameField.text = shortName(path);
      refreshName();
      setStatus('Saved to $path');
    }, null, '${exportName()}.frag');
  }

  function saveVertex():Void
  {
    final bytes:haxe.io.Bytes = haxe.io.Bytes.ofString(vertexArea.getSavedCode());
    FileUtil.saveFile('Save Vertex Shader', bytes, [new FileFilter('GLSL Vertex Shader', '*.vert')], path -> setStatus('Saved to $path'), null,
      '${exportName()}.vert');
  }

  #if sys
  static function loadedMods():Array<polymod.Polymod.ModMetadata>
  {
    return [for (mod in polymod.Polymod.getLoadedMods()) if (mod != null && mod.modPath != null && sys.FileSystem.exists(mod.modPath) && sys.FileSystem.isDirectory(mod.modPath)) mod];
  }

  function saveToMod():Void
  {
    final id:String = EditorUI.selectedId(modDropDown, '');
    for (mod in loadedMods())
    {
      if (mod.id != id) continue;
      final folder:String = haxe.io.Path.join([mod.modPath, 'shaders']);
      final path:String = haxe.io.Path.join([folder, '${exportName()}.frag']);
      try
      {
        final code:String = fragmentArea.getSavedCode();
        if (sys.FileSystem.exists(path) && overwritePath != path && sys.io.File.getContent(path) != code)
        {
          overwritePath = path;
          setStatus('${exportName()}.frag already exists in $id. Press Save to Mod again to replace it.', true);
          return;
        }
        sys.FileSystem.createDirectory(folder);
        sys.io.File.saveContent(path, code);
        if (useVertex.selected) sys.io.File.saveContent(haxe.io.Path.join([folder, '${exportName()}.vert']), vertexArea.getSavedCode());
        overwritePath = '';
        lastMod = id;
        setStatus('Saved to shaders/${exportName()}.frag in ${mod.title ?? id}.');
      }
      catch (e:Dynamic)
      {
        setStatus('Could not write $path: $e', true);
      }
      return;
    }
    setStatus('Pick a loaded mod first.', true);
  }
  #end

  function exportName():String
  {
    final name:String = ~/[\\\/:*?"<>|]+/g.replace((exportNameField?.text ?? '').trim(), '-');
    return name.length > 0 ? name : 'shader';
  }

  function copyExport(lua:Bool):Void
  {
    final targets:Array<ShaderTarget> = [];
    if (targetGame.selected) targets.push({lua: 'game', hx: 'FlxG.camera', camera: true});
    if (targetHUD.selected) targets.push({lua: 'hud', hx: 'PlayState.instance.camHUD', camera: true});
    if (targetBoyfriend.selected) targets.push({lua: 'boyfriend', hx: 'PlayState.instance.currentStage.getBoyfriend()', camera: false});
    if (targetGirlfriend.selected) targets.push({lua: 'gf', hx: 'PlayState.instance.currentStage.getGirlfriend()', camera: false});
    if (targetDad.selected) targets.push({lua: 'dad', hx: 'PlayState.instance.currentStage.getDad()', camera: false});
    if (targets.length == 0) targets.push({lua: 'game', hx: 'FlxG.camera', camera: true});
    final code:String = lua ? ShaderExport.lua(exportName(), targets, uniforms, valuesPanel.values) : ShaderExport.hscript(exportName(), targets, uniforms,
      valuesPanel.values, ShaderCompiler.usesPostEffect(compiledFragment));
    lime.system.Clipboard.text = code;
    setStatus('Copied the ${lua ? 'Lua' : 'HScript'} code to the clipboard.');
  }

  function setStatus(text:String, isError:Bool = false):Void
  {
    if (statusLabel == null) return;
    statusLabel.text = text.replace('\n', ' ');
    statusLabel.customStyle.color = isError ? ERROR_COLOR : 0xC9D1DE;
    statusLabel.invalidateComponentStyle();
  }

  function exitEditor():Void
  {
    keepDraft();
    clearShaderTargets();
    funkin.ui.debug.DebugMenuState.leaveEditor();
  }

  override public function destroy():Void
  {
    #if mobile
    DeviceSupport.onKeyboardChange.remove(onKeyboard);
    #end
    super.destroy();
  }

  function overPreview(x:Float, y:Float):Bool
  {
    return x >= camGame.x && y >= camGame.y && x < camGame.x + camGame.width && y < camGame.y + camGame.height;
  }

  function changeZoom(factor:Float):Void
  {
    zoomSlider.pos = Math.max(zoomSlider.min, Math.min(zoomSlider.max, zoomSlider.pos * factor));
    applyZoom();
  }

  function updateView():Void
  {
    #if FLX_TOUCH
    if (funkin.util.input.TouchGestureUtil.update())
    {
      dragging = false;
      if (funkin.util.input.TouchGestureUtil.zoomRatio != 1) changeZoom(funkin.util.input.TouchGestureUtil.zoomRatio);
      camGame.scroll.x -= funkin.util.input.TouchGestureUtil.panX / camGame.zoom;
      camGame.scroll.y -= funkin.util.input.TouchGestureUtil.panY / camGame.zoom;
      return;
    }
    #end
    final x:Float = FlxG.mouse.gameX;
    final y:Float = FlxG.mouse.gameY;
    final over:Bool = overPreview(x, y);
    if (FlxG.mouse.justPressed) dragging = over && !haxe.ui.core.Screen.instance.hasSolidComponentUnderPoint(x, y);
    if (!FlxG.mouse.pressed) dragging = false;
    if (dragging && !FlxG.mouse.justPressed)
    {
      camGame.scroll.x -= (x - dragX) / camGame.zoom;
      camGame.scroll.y -= (y - dragY) / camGame.zoom;
    }
    dragX = x;
    dragY = y;
    if (over && FlxG.mouse.wheel != 0) changeZoom(FlxG.mouse.wheel > 0 ? 1.1 : 1 / 1.1);
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (!ready) return;
    updateView();

    if (!pauseButton.selected)
    {
      shaderTime += elapsed * speedSlider.pos;
      frameCount++;
    }
    timeLabel.text = '${EditorUI.formatNumber(shaderTime, 2)} s';
    pushAutoUniforms(pauseButton.selected ? 0 : elapsed * speedSlider.pos);

    final area:CodeArea = currentArea();
    area.tick(elapsed);
    undoButton.disabled = !area.canUndo;
    redoButton.disabled = !area.canRedo;
    final place:String = 'Ln ${area.caretLine}, Col ${area.caretColumn}';
    if (caretLabel.text != place) caretLabel.text = place;

    if (liveDirty && liveCheck.selected)
    {
      liveTimer += elapsed;
      if (liveTimer >= LIVE_DELAY)
      {
        liveDirty = false;
        if (isEdited()) compile(true);
        else if (issues.length > 0) compile(true);
      }
    }

    danceTimer += elapsed;
    if (danceTimer >= DANCE_INTERVAL && stage != null)
    {
      danceTimer = 0;
      if (danceCheck.selected)
      {
        for (character in [stage.getBoyfriend(), stage.getGirlfriend(), stage.getDad()])
          if (character != null) character.dance(true);
      }
    }

    updateKeys();
  }

  function updateKeys():Void
  {
    final command:Bool = FlxG.keys.pressed.CONTROL #if mac || FlxG.keys.pressed.WINDOWS #end;
    if (command && FlxG.keys.justPressed.ENTER) applyCode();
    if (command && FlxG.keys.justPressed.S) saveShader();
    if (FocusManager.instance.focus == null && !currentArea().hasFocus())
    {
      if (FlxG.keys.justPressed.ESCAPE) exitEditor();
      if (FlxG.keys.justPressed.TAB) togglePanels();
    }
    #if android
    if (FlxG.android.justReleased.BACK) exitEditor();
    #end
  }
}
#end
