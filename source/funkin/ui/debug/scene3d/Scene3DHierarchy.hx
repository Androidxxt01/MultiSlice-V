package funkin.ui.debug.scene3d;

#if (FEATURE_HAXEUI && FEATURE_FOXLITE)
import funkin.data.scene3d.Scene3DData;
import funkin.ui.debug.EditorUI;
import haxe.ui.components.Button;
import haxe.ui.components.Label;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ListView;
import haxe.ui.containers.VBox;
import haxe.ui.events.MouseEvent;

using StringTools;

/**
 * The list at the left of the 3D Editor, with every object under the one it is inside of.
 */
class Scene3DHierarchy
{
  public final panel:VBox;

  final editor:Scene3DEditorState;
  final list:ListView;
  final search:TextField;
  final countLabel:Label;
  final addButton:Button;
  var names:Array<String> = [];
  var syncing:Bool = false;

  public function new(editor:Scene3DEditorState, width:Float, height:Float)
  {
    this.editor = editor;
    panel = new VBox();
    panel.width = width;
    panel.height = height;
    panel.customStyle.backgroundColor = EditorUI.PANEL_COLOR;
    panel.customStyle.paddingTop = 8;
    panel.customStyle.paddingLeft = 8;
    panel.customStyle.paddingRight = 8;
    panel.customStyle.paddingBottom = 8;

    final head:HBox = EditorUI.row();
    final title:Label = EditorUI.label('Objects');
    title.customStyle.fontBold = true;
    title.customStyle.fontSize = 15;
    head.addComponent(EditorUI.centered(title));
    countLabel = EditorUI.label('');
    countLabel.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    head.addComponent(EditorUI.centered(countLabel));
    head.addComponent(EditorUI.spacer());
    addButton = EditorUI.button('Add +', () -> EditorUI.popup(editor.addMenu(), addButton.screenLeft, addButton.screenTop + addButton.height));
    head.addComponent(EditorUI.centered(addButton));
    panel.addComponent(head);

    search = EditorUI.textField('', 'Search');
    search.onChange = _ -> refresh();
    panel.addComponent(search);

    list = new ListView();
    list.percentWidth = 100;
    list.percentHeight = 100;
    list.onChange = _ ->
    {
      if (syncing) return;
      final name:Null<String> = names[list.selectedIndex];
      if (name != null && name != editor.selected) haxe.ui.Toolkit.callLater(() -> editor.select(name, FlxG.keys.pressed.SHIFT || FlxG.keys.pressed.CONTROL));
    };
    list.registerEvent(MouseEvent.DBL_CLICK, _ -> editor.focusSelected());
    list.registerEvent(MouseEvent.RIGHT_CLICK, event -> editor.openContextMenu(event.screenX, event.screenY, editor.selected));
    panel.addComponent(list);

    final buttons:HBox = EditorUI.row();
    final made:Array<Button> = [];
    for (item in [
      {text: 'Clone', run: editor.duplicateSelected},
      {text: 'Delete', run: editor.deleteSelected},
      {text: 'Focus', run: editor.focusSelected}
    ])
    {
      final button:Button = EditorUI.button(item.text, item.run);
      made.push(button);
      buttons.addComponent(button);
    }
    EditorUI.shareWidth(made, width - 16);
    panel.addComponent(buttons);
  }

  public function refresh():Void
  {
    final objects:Array<Dynamic> = Scene3DData.objects(editor.data);
    final filter:String = (search.text ?? '').trim().toLowerCase();
    final rows:Array<{name:String, level:Int}> = [{name: Scene3DEditorState.CAMERA_ID, level: 0}];
    final done:Map<String, Bool> = [];

    function addChildren(parent:String, level:Int):Void
    {
      for (entry in objects)
      {
        final name:String = Scene3DData.string(entry, 'name', '');
        if (done.exists(name) || parentOf(entry) != parent) continue;
        done.set(name, true);
        rows.push({name: name, level: level});
        addChildren(name, level + 1);
      }
    }
    addChildren('', 0);
    for (entry in objects)
    {
      final name:String = Scene3DData.string(entry, 'name', '');
      if (!done.exists(name)) rows.push({name: name, level: 0});
    }

    syncing = true;
    names = [];
    final items:Array<Dynamic> = [];
    for (row in rows)
    {
      final label:String = Scene3DEditorState.titleOf(row.name);
      if (filter.length > 0 && label.toLowerCase().indexOf(filter) < 0) continue;
      names.push(row.name);
      items.push(itemOf(row.name, label, filter.length > 0 ? 0 : row.level));
    }
    list.dataSource.allowCallbacks = false;
    list.dataSource.clear();
    for (item in items) list.dataSource.add(item);
    list.dataSource.allowCallbacks = true;
    countLabel.text = Std.string(objects.length);
    syncing = false;
    mark();
  }

  function itemOf(name:String, label:String, level:Int):Dynamic
  {
    final entry:Null<Dynamic> = Scene3DData.findObject(editor.data, name);
    final type:String = entry == null ? 'camera' : Scene3DData.string(entry, 'type', 'empty');
    final hidden:Bool = entry != null && !Scene3DData.bool(entry, 'visible', true);
    final color:String = hidden ? '#6B7280' : switch (type)
    {
      case 'camera': '#8FB4FF';
      case 'empty': '#B9C0CE';
      case 'pointLight' | 'spotLight' | 'directionalLight': '#FFD98A';
      case 'sprite': '#9BE3C4';
      case 'model': '#D7B4FF';
      default: '#E8EBF0';
    };
    return {id: name, text: ''.rpad(' ', level * 4) + label, color: color};
  }

  function parentOf(entry:Dynamic):String
  {
    final parent:String = Scene3DData.string(entry, 'parent', '');
    return parent.length > 0 && parent != Scene3DData.string(entry, 'name', '') && Scene3DData.findObject(editor.data, parent) != null ? parent : '';
  }

  /**
   * Shows which object is selected.
   */
  public function mark():Void
  {
    final index:Int = names.indexOf(editor.selected);
    if (list.selectedIndex == index) return;
    syncing = true;
    list.selectedIndex = index;
    syncing = false;
  }
}
#end
