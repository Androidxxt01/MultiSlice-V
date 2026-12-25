package funkin.ui.debug.scene3d;

#if (FEATURE_HAXEUI && FEATURE_FOXLITE)
import funkin.data.scene3d.Scene3DData;
import funkin.ui.debug.EditorUI;
import haxe.ui.components.Button;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;

using StringTools;

/**
 * The panel at the right of the 3D Editor, with the values of the selected object and the ones of the scene.
 */
class Scene3DInspector
{
  static inline final NONE:String = '(none)';
  static inline final LABEL_WIDTH:Float = 92;

  public final panel:VBox;

  final editor:Scene3DEditorState;
  final objectTab:Button;
  final sceneTab:Button;
  final scroll:ScrollView;
  final fields:VBox;
  final vectors:Map<String, Array<NumberStepper>> = [];
  var showScene:Bool = false;
  var syncing:Bool = false;

  public function new(editor:Scene3DEditorState, width:Float, height:Float)
  {
    this.editor = editor;
    panel = new VBox();
    panel.width = width;
    panel.height = height;
    panel.customStyle.backgroundColor = EditorUI.PANEL_COLOR;
    panel.customStyle.paddingTop = 0;
    panel.customStyle.verticalSpacing = 0;

    final tabs:HBox = EditorUI.bar(EditorUI.barHeight(), 0x1B1E24);
    tabs.percentWidth = 100;
    objectTab = EditorUI.toggle('Object', () -> show(false));
    sceneTab = EditorUI.toggle('Scene', () -> show(true));
    for (tab in [objectTab, sceneTab]) tabs.addComponent(EditorUI.centered(tab));
    EditorUI.shareWidth([objectTab, sceneTab], width - 16, 6);
    panel.addComponent(tabs);

    final built = EditorUI.panel(100, 100);
    scroll = built.scroll;
    scroll.percentWidth = 100;
    scroll.percentHeight = 100;
    fields = built.content;
    panel.addComponent(scroll);
  }

  public function show(scene:Bool):Void
  {
    showScene = scene;
    EditorUI.setOn(objectTab, !scene);
    EditorUI.setOn(sceneTab, scene);
    scroll.vscrollPos = 0;
    rebuild();
  }

  public function showObject():Void
  {
    if (showScene) show(false);
    else
      rebuild();
  }

  /**
   * Makes the fields again, for another object or after its kind changed.
   */
  public function rebuild():Void
  {
    syncing = true;
    fields.removeAllComponents();
    vectors.clear();
    if (showScene) buildScene();
    else if (editor.selected == Scene3DEditorState.CAMERA_ID) buildCamera();
    else
      buildObject();
    EditorUI.releaseKeys(fields);
    syncing = false;
  }

  /**
   * Writes the numbers that changed by dragging in the view.
   */
  public function refreshValues():Void
  {
    final entry:Null<Dynamic> = editor.selectedEntry();
    if (entry == null || showScene) return;
    syncing = true;
    for (field => steppers in vectors)
    {
      final values:Array<Float> = Scene3DData.vector(entry, field, fallbackOf(field));
      for (index in 0...steppers.length) if (steppers[index].pos != values[index]) steppers[index].pos = values[index];
    }
    syncing = false;
  }

  function buildObject():Void
  {
    final entry:Null<Dynamic> = editor.selectedEntry();
    if (entry == null)
    {
      fields.addComponent(EditorUI.wrapLabel('Click something in the view or in the list to change it here.'));
      return;
    }
    final type:String = Scene3DData.string(entry, 'type', 'empty');
    fields.addComponent(EditorUI.title(Scene3DEditorState.TYPE_NAMES.get(type) ?? type));
    if (editor.selection.length > 1) fields.addComponent(EditorUI.wrapLabel('${editor.selection.length} objects selected. These are the values of the last one.'));

    final nameInput:TextField = EditorUI.textField(editor.selected);
    nameInput.onChange = _ -> if (!syncing) editor.renameSelected(nameInput.text ?? '');
    fields.addComponent(EditorUI.labeled('Name', nameInput, LABEL_WIDTH));

    choiceRow('Inside of', editor.possibleParents(), Scene3DData.string(entry, 'parent', ''), value -> editor.setParent(value));

    fields.addComponent(EditorUI.check('Visible', Scene3DData.bool(entry, 'visible', true), value ->
    {
      if (syncing) return;
      entry.visible = value;
      editor.valueChanged(true);
    }));

    fields.addComponent(EditorUI.title('Transform'));
    vectorRow(entry, 'position', 'Position', 0.1, 2, -10000, 10000);
    vectorRow(entry, 'rotation', 'Rotation', 5, 2, -360, 360);
    if (!Scene3DData.isLight(type)) vectorRow(entry, 'scale', 'Scale', 0.1, 3, -1000, 1000);

    switch (type)
    {
      case 'cube':
        fields.addComponent(EditorUI.title('Shape'));
        vectorRow(entry, 'size', 'Size', 0.1, 2, 0.01, 1000);
        materialFields(entry);
      case 'plane':
        fields.addComponent(EditorUI.title('Shape'));
        vectorRow(entry, 'size', 'Size', 0.1, 2, 0.01, 1000, 2);
        materialFields(entry);
      case 'sphere' | 'cylinder' | 'cone' | 'torus' | 'floor':
        fields.addComponent(EditorUI.title('Shape'));
        vectorRow(entry, 'size', type == 'torus' ? 'Ring, Tube' : 'Size', 0.1, 2, 0.01, 1000, type == 'sphere' ? 1 : (type == 'floor' ? 3 : 2));
        numberRow(entry, 'segments', 'Segments', 24, 3, 128, 1, 0);
        if (type == 'floor') numberRow(entry, 'tiling', 'Tiling', 1, 0.01, 100, 0.5, 2);
        textRow(entry, 'asset', 'Texture', 'images/path');
        materialFields(entry);
      case 'sprite':
        fields.addComponent(EditorUI.title('Image'));
        textRow(entry, 'asset', 'Image', 'images/path');
        vectorRow(entry, 'size', 'Size', 0.1, 2, 0, 1000, 2);
        checkRow(entry, 'billboard', 'Always face the camera', false);
        materialFields(entry);
      case 'model':
        fields.addComponent(EditorUI.title('Model'));
        textRow(entry, 'asset', 'File', 'models/thing.glb');
        choiceRow('Animation', editor.instance.animationNames(editor.selected), Scene3DData.string(entry, 'animation', ''), value ->
        {
          entry.animation = value;
          editor.valueChanged();
        });
        checkRow(entry, 'castShadows', 'Cast shadows', true);
      case 'pointLight' | 'spotLight' | 'directionalLight':
        fields.addComponent(EditorUI.title('Light'));
        colorRow(entry, 'color', 'Color', '#FFFFFF');
        numberRow(entry, 'energy', 'Energy', 1, 0, 100, 0.1, 2);
        if (type != 'directionalLight') numberRow(entry, 'range', 'Range', 8, 0.1, 1000, 0.5, 1);
        checkRow(entry, 'shadow', 'Shadows', false);
      default:
    }
  }

  function materialFields(entry:Dynamic):Void
  {
    fields.addComponent(EditorUI.title('Material'));
    colorRow(entry, 'color', 'Color', '#FFFFFF');
    colorRow(entry, 'emissive', 'Glow', '#000000');
    numberRow(entry, 'alpha', 'Opacity', 1, 0, 1, 0.05, 2);
    numberRow(entry, 'roughness', 'Roughness', 0.5, 0, 1, 0.05, 2);
    numberRow(entry, 'metallic', 'Metallic', 0, 0, 1, 0.05, 2);
    checkRow(entry, 'unshaded', 'Ignore the lights', false);
    checkRow(entry, 'castShadows', 'Cast shadows', true);
  }

  function buildCamera():Void
  {
    final settings:Dynamic = Scene3DData.child(editor.data, 'camera');
    fields.addComponent(EditorUI.title('Start Camera'));
    fields.addComponent(EditorUI.wrapLabel('What the player sees when the scene opens.'));
    final buttons:HBox = EditorUI.row();
    buttons.addComponent(EditorUI.button('Put It Here', editor.useCurrentView));
    buttons.addComponent(EditorUI.button('Look Through It', editor.goToStartView));
    fields.addComponent(buttons);
    fields.addComponent(EditorUI.title('Transform'));
    vectorRow(settings, 'position', 'Position', 0.1, 2, -10000, 10000);
    vectorRow(settings, 'rotation', 'Rotation', 5, 2, -360, 360);
    fields.addComponent(EditorUI.title('Lens'));
    numberRow(settings, 'fov', 'FOV', 70, 10, 150, 1, 0);
    fields.addComponent(EditorUI.title('Behavior'));
    choiceRow('Mode', Scene3DData.CAMERA_MODES, Scene3DData.string(settings, 'mode', 'orbit'), value ->
    {
      settings.mode = value.length > 0 ? value : 'orbit';
      editor.valueChanged();
    }, false);
    choiceRow('Orbits', editor.instance.names(), Scene3DData.string(settings, 'target', ''), value ->
    {
      settings.target = value;
      editor.valueChanged();
    });
  }

  function buildScene():Void
  {
    final data:Dynamic = editor.data;
    fields.addComponent(EditorUI.title('Scene'));
    final nameInput:TextField = EditorUI.textField(Scene3DData.string(data, 'name', 'Untitled'));
    nameInput.onChange = _ -> if (!syncing && nameInput.text != Scene3DData.string(data, 'name', ''))
    {
      data.name = nameInput.text;
      editor.valueChanged();
    };
    fields.addComponent(EditorUI.labeled('Name', nameInput, LABEL_WIDTH));
    choiceRow('Used as', Scene3DData.KINDS, Scene3DData.string(data, 'kind', 'game'), value ->
    {
      data.kind = value;
      editor.valueChanged();
      haxe.ui.Toolkit.callLater(rebuild);
    }, false);

    final environment:Dynamic = Scene3DData.child(data, 'environment');
    fields.addComponent(EditorUI.title('Environment'));
    colorRow(environment, 'background', 'Background', '#202028');
    colorRow(environment, 'ambient', 'Ambient', '#5A5A66');
    textRow(environment, 'sky', 'Sky image', 'images/sky (panorama)');
    fields.addComponent(EditorUI.title('Fog'));
    checkRow(environment, 'fog', 'Fog', false);
    colorRow(environment, 'fogColor', 'Color', '#202028');
    numberRow(environment, 'fogStart', 'Start', 10, 0, 10000, 1, 1);
    numberRow(environment, 'fogEnd', 'End', 60, 0, 10000, 1, 1);

    switch (Scene3DData.string(data, 'kind', 'game'))
    {
      case 'game':
        buildGame(data);
      case 'character':
        buildCharacter(data);
      case 'stage':
        fields.addComponent(EditorUI.title('Stage'));
        fields.addComponent(EditorUI.wrapLabel('Add it to a stage JSON in "models": [{"assetPath": "data/scenes3d/your-scene-id.json", "position": [0, 0], "zIndex": 0}]. One unit is 100 pixels.'));
      default:
    }
  }

  function buildGame(data:Dynamic):Void
  {
    final game:Dynamic = Scene3DData.child(data, 'game');
    fields.addComponent(EditorUI.title('Game'));
    final scriptInput:TextField = EditorUI.textField(Scene3DData.string(data, 'script', ''), 'extends Scene3DGame');
    scriptInput.onChange = _ -> if (!syncing) data.script = (scriptInput.text ?? '').trim();
    fields.addComponent(EditorUI.labeled('Script class', scriptInput, LABEL_WIDTH));
    numberRow(game, 'playerSpeed', 'Speed', 5, 0, 1000, 0.5, 1);
    textRow(game, 'music', 'Music', 'music key');
    fields.addComponent(EditorUI.wrapLabel('Start it from a script with funkin.ui.scene3d.Scene3DPlayState.start("your-scene-id").'));
  }

  function buildCharacter(data:Dynamic):Void
  {
    final character:Dynamic = Scene3DData.child(data, 'character');
    final animations:Dynamic = Scene3DData.child(character, 'animations');
    final model:String = Scene3DData.string(character, 'model', '');
    fields.addComponent(EditorUI.title('Character'));
    choiceRow('Model', editor.instance.names(), model, value ->
    {
      character.model = value;
      haxe.ui.Toolkit.callLater(rebuild);
    });
    final clips:Array<String> = editor.instance.animationNames(model);
    for (animation in Scene3DData.CHARACTER_ANIMATIONS)
    {
      choiceRow(animation, clips, Scene3DData.string(animations, animation, ''), value ->
      {
        Reflect.setField(animations, animation, value);
        if (value.length > 0 && model.length > 0) editor.instance.play(model, value, true);
      });
    }
    fields.addComponent(EditorUI.wrapLabel('Use it in a character JSON with "model3D": {"scene": "your-scene-id", "scale": 1, "offset": [0, 0]}.'));
  }

  /**
   * Whether a field shows the same number, which it can round or keep inside its limits.
   */
  static function sameShown(shown:Float, value:Float, precision:Int, min:Float, max:Float):Bool
  {
    return Math.abs(shown - Math.max(min, Math.min(max, value))) <= 0.51 * Math.pow(10, -precision);
  }

  static function fallbackOf(field:String):Float
  {
    return field == 'scale' || field == 'size' ? 1 : 0;
  }

  function vectorRow(entry:Dynamic, field:String, title:String, step:Float, precision:Int, min:Float, max:Float, count:Int = 3):Void
  {
    final values:Array<Float> = Scene3DData.vector(entry, field, fallbackOf(field));
    final row:HBox = EditorUI.row();
    row.customStyle.horizontalSpacing = 3;
    row.addComponent(EditorUI.centered(EditorUI.label(title, 62)));
    final steppers:Array<NumberStepper> = [];
    for (index in 0...count)
    {
      final stepper:NumberStepper = EditorUI.stepper(values[index], min, max, step, precision);
      stepper.percentWidth = 100 / count;
      if (count == 3)
      {
        stepper.customStyle.borderBottomColor = (TransformGizmo.AXIS_COLORS[index].rgb : Int);
        stepper.customStyle.borderBottomSize = 2;
      }
      stepper.onChange = _ -> if (!syncing)
      {
        final current:Array<Float> = Scene3DData.vector(entry, field, fallbackOf(field));
        final value:Float = EditorUI.stepperValue(stepper, current[index]);
        if (sameShown(value, current[index], precision, min, max)) return;
        current[index] = value;
        Reflect.setField(entry, field, current);
        editor.valueChanged();
      };
      steppers.push(stepper);
      row.addComponent(stepper);
    }
    vectors.set(field, steppers);
    fields.addComponent(row);
  }

  function textRow(entry:Dynamic, field:String, title:String, placeholder:String):Void
  {
    final input:TextField = EditorUI.textField(Scene3DData.string(entry, field, ''), placeholder);
    input.onChange = _ -> if (!syncing && input.text != Scene3DData.string(entry, field, ''))
    {
      Reflect.setField(entry, field, input.text);
      editor.valueChanged();
    };
    fields.addComponent(EditorUI.labeled(title, input, LABEL_WIDTH));
  }

  function colorRow(entry:Dynamic, field:String, title:String, placeholder:String):Void
  {
    fields.addComponent(EditorUI.labeled(title, EditorUI.colorField(Scene3DData.string(entry, field, ''), placeholder, value ->
    {
      if (syncing) return;
      Reflect.setField(entry, field, value);
      editor.valueChanged();
    }), LABEL_WIDTH));
  }

  function numberRow(entry:Dynamic, field:String, title:String, fallback:Float, min:Float, max:Float, step:Float, precision:Int):Void
  {
    final stepper:NumberStepper = EditorUI.stepper(Scene3DData.float(entry, field, fallback), min, max, step, precision);
    stepper.onChange = _ -> if (!syncing)
    {
      final value:Float = EditorUI.stepperValue(stepper, fallback);
      if (sameShown(value, Scene3DData.float(entry, field, fallback), precision, min, max)) return;
      Reflect.setField(entry, field, value);
      editor.valueChanged();
    };
    fields.addComponent(EditorUI.labeled(title, stepper, LABEL_WIDTH));
  }

  function checkRow(entry:Dynamic, field:String, title:String, fallback:Bool):Void
  {
    fields.addComponent(EditorUI.check(title, Scene3DData.bool(entry, field, fallback), value ->
    {
      if (syncing) return;
      Reflect.setField(entry, field, value);
      editor.valueChanged();
    }));
  }

  function choiceRow(title:String, options:Array<String>, current:String, onChange:String->Void, optional:Bool = true):Void
  {
    final ids:Array<String> = optional ? [NONE].concat(options) : options;
    final dropDown:DropDown = EditorUI.dropDown(ids, ids.length > 8);
    EditorUI.select(dropDown, current.length > 0 ? current : NONE);
    var last:String = current.length > 0 ? current : (optional ? NONE : '');
    dropDown.onChange = _ -> if (!syncing)
    {
      final value:String = EditorUI.selectedId(dropDown, NONE);
      if (value == last) return;
      last = value;
      onChange(value == NONE ? '' : value);
    };
    fields.addComponent(EditorUI.labeled(title, dropDown, LABEL_WIDTH));
  }
}
#end
