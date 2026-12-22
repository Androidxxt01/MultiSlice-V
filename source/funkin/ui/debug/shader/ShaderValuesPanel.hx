package funkin.ui.debug.shader;

#if FEATURE_HAXEUI
import funkin.ui.debug.shader.ShaderUniforms.ShaderUniform;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.HorizontalSlider;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.popups.ColorPickerPopup;
import haxe.ui.containers.HBox;
import haxe.ui.containers.VBox;
import haxe.ui.util.Color;

class ShaderValuesPanel extends VBox
{
  static final NAME_WIDTH:Float = 120;

  static final NUMBER_WIDTH:Float = 110;

  static final AXES:Array<String> = ['x', 'y', 'z', 'w'];

  static final FROM_FILE:String = 'From file...';

  public final values:Map<String, Array<Float>> = [];

  public final textures:Map<String, String> = [];

  public var uniforms(default, null):Array<ShaderUniform> = [];

  public var onValue:Null<String->Void> = null;

  public var onPickTexture:Null<String->Void> = null;

  var signature:Null<String> = null;

  var syncing:Bool = false;

  public function new()
  {
    super();
    percentWidth = 100;
  }

  public function showUniforms(found:Array<ShaderUniform>, ?force:Bool = false):Void
  {
    final wanted:String = [for (entry in found) '${entry.name}:${entry.type}:${entry.min}:${entry.max}:${entry.color}:${entry.defaults.join(',')}'].join('|');
    uniforms = found;
    for (entry in found) prepare(entry);
    if (wanted == signature && !force) return;
    signature = wanted;
    build();
  }

  public function resetValues():Void
  {
    values.clear();
    textures.clear();
    showUniforms(uniforms, true);
    if (onValue != null) for (entry in uniforms) onValue(entry.name);
  }

  public function forget():Void
  {
    values.clear();
    textures.clear();
    signature = null;
  }

  function prepare(entry:ShaderUniform):Void
  {
    if (entry.type == 'sampler2D')
    {
      if (!textures.exists(entry.name)) textures.set(entry.name, ShaderTextures.NAMES[0]);
      return;
    }
    final known:Null<Array<Float>> = values.get(entry.name);
    if (known == null || known.length != entry.size) values.set(entry.name, entry.defaults.copy());
  }

  function build():Void
  {
    removeAllComponents();
    final shown:Array<ShaderUniform> = uniforms.filter(entry -> !ShaderUniforms.AUTO_NAMES.contains(entry.name));
    final auto:Array<String> = [for (entry in uniforms) if (ShaderUniforms.AUTO_NAMES.contains(entry.name)) entry.name];
    if (shown.length == 0) addComponent(EditorUI.wrapLabel('This shader has no values to change. Add one, for example: uniform float amount; // 0..2'));
    for (entry in shown)
    {
      if (entry.type == 'sampler2D') addTexture(entry);
      else if (ShaderUniforms.isSwitch(entry.type)) addSwitches(entry);
      else if (entry.color) addColor(entry);
      else if (entry.size == 1) addSlider(entry, 0, entry.name);
      else
        for (i in 0...entry.size) addSlider(entry, i, '${entry.name}.${AXES[i]}');
    }
    if (auto.length > 0)
    {
      final note = EditorUI.wrapLabel('Filled in by the engine: ${auto.join(', ')}');
      note.customStyle.color = 0x9AA3B2;
      addComponent(note);
    }
    if (shown.length > 0) addComponent(EditorUI.button('Reset Values', resetValues));
  }

  function changed(name:String):Void
  {
    if (onValue != null) onValue(name);
  }

  static function name(text:String):Label
  {
    final result:Label = EditorUI.label(text, NAME_WIDTH);
    result.verticalAlign = 'center';
    return result;
  }

  function valuesOf(entry:ShaderUniform):Array<Float>
  {
    return values.get(entry.name) ?? entry.defaults;
  }

  function addSlider(entry:ShaderUniform, index:Int, text:String):Void
  {
    final row:HBox = EditorUI.row();
    row.addComponent(name(text));

    final value:Float = valuesOf(entry)[index];
    final slider:HorizontalSlider = new HorizontalSlider();
    slider.percentWidth = 100;
    slider.verticalAlign = 'center';
    slider.min = Math.min(entry.min, value);
    slider.max = Math.max(entry.max, value);
    slider.step = entry.step;
    slider.pos = value;

    final number:NumberStepper = EditorUI.stepper(value, -100000, 100000, entry.step, ShaderUniforms.isWhole(entry.type) ? 0 : 3);
    number.percentWidth = null;
    number.width = NUMBER_WIDTH;

    slider.onChange = function(_):Void
    {
      if (syncing) return;
      final picked:Float = slider.pos;
      if (Math.abs(picked - valuesOf(entry)[index]) < 0.00001) return;
      syncing = true;
      valuesOf(entry)[index] = picked;
      number.pos = picked;
      syncing = false;
      changed(entry.name);
    };
    number.onChange = function(_):Void
    {
      if (syncing) return;
      final typed:Float = EditorUI.stepperValue(number, 0);
      if (Math.abs(typed - valuesOf(entry)[index]) < 0.00001) return;
      syncing = true;
      valuesOf(entry)[index] = typed;
      if (typed < slider.min) slider.min = typed;
      if (typed > slider.max) slider.max = typed;
      slider.pos = typed;
      syncing = false;
      changed(entry.name);
    };
    row.addComponent(slider);
    row.addComponent(number);
    addComponent(row);
  }

  function addSwitches(entry:ShaderUniform):Void
  {
    final row:HBox = EditorUI.row();
    row.addComponent(name(entry.name));
    for (i in 0...entry.size)
    {
      final index:Int = i;
      final check:CheckBox = EditorUI.check(entry.size == 1 ? 'On' : AXES[index], valuesOf(entry)[index] != 0, function(selected:Bool):Void
      {
        valuesOf(entry)[index] = selected ? 1 : 0;
        changed(entry.name);
      });
      row.addComponent(check);
    }
    addComponent(row);
  }

  function addColor(entry:ShaderUniform):Void
  {
    final row:HBox = EditorUI.row();
    row.addComponent(name(entry.name));
    final picker:ColorPickerPopup = new ColorPickerPopup();
    picker.percentWidth = 100;
    picker.selectedItem = cast(ShaderUniforms.toColor(valuesOf(entry)), Color);
    funkin.ui.haxeui.HaxeUITouch.applyTouchSize(picker);
    picker.onChange = function(_):Void
    {
      final item:Dynamic = picker.selectedItem;
      if (item == null) return;
      final color:Color = item;
      ShaderUniforms.fromColor(color.toInt() & 0xFFFFFF, valuesOf(entry));
      changed(entry.name);
    };
    row.addComponent(picker);
    addComponent(row);
    if (entry.size == 4) addSlider(entry, 3, '${entry.name}.a');
  }

  function addTexture(entry:ShaderUniform):Void
  {
    final row:HBox = EditorUI.row();
    row.addComponent(name(entry.name));
    final current:String = textures.get(entry.name) ?? ShaderTextures.NAMES[0];
    final names:Array<String> = ShaderTextures.NAMES.copy();
    if (!names.contains(current)) names.push(current);
    names.push(FROM_FILE);
    final list:DropDown = EditorUI.dropDown(names);
    EditorUI.select(list, current);
    list.onChange = function(_):Void
    {
      final picked:String = EditorUI.selectedId(list, current);
      if (picked == FROM_FILE)
      {
        EditorUI.select(list, textures.get(entry.name) ?? current);
        if (onPickTexture != null) onPickTexture(entry.name);
        return;
      }
      if (textures.get(entry.name) == picked) return;
      textures.set(entry.name, picked);
      changed(entry.name);
    };
    row.addComponent(list);
    addComponent(row);
  }
}
#end
