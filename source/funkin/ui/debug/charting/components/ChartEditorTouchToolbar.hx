package funkin.ui.debug.charting.components;

#if FEATURE_CHART_EDITOR
import funkin.ui.debug.charting.commands.items.MoveItemsCommand;
import funkin.ui.debug.charting.commands.notes.FlipNotesCommand;
import funkin.ui.debug.charting.commands.notes.RemoveStackedNotesCommand;
import funkin.ui.debug.charting.commands.selection.DeselectAllItemsCommand;
import funkin.ui.debug.charting.commands.selection.InvertSelectedItemsCommand;
import funkin.ui.debug.charting.commands.selection.SelectAllItemsCommand;
import funkin.ui.debug.charting.components.palette.ChartEditorCommandPalette;
import haxe.ui.components.Button;
import haxe.ui.components.Label;
import haxe.ui.containers.Grid;
import haxe.ui.containers.VBox;
import haxe.ui.core.Screen;

@:access(funkin.ui.debug.charting.ChartEditorState)
class ChartEditorTouchToolbar extends VBox
{
  static final BUTTON_WIDTH:Int = 88;

  static final BUTTON_HEIGHT:Int = 44;

  static final COLUMNS:Int = 3;

  public static var instance:Null<ChartEditorTouchToolbar> = null;

  final editor:ChartEditorState;

  var grid:Grid;

  var toggleButton:Button;

  var infoLabel:Label;

  var multiButton:Null<Button> = null;

  var boxButton:Null<Button> = null;

  var collapsed:Bool = false;

  public function new(state:ChartEditorState)
  {
    super();
    this.editor = state;

    customStyle.backgroundColor = 0x20242E;
    customStyle.backgroundOpacity = 0.9;
    customStyle.paddingLeft = 6;
    customStyle.paddingRight = 6;
    customStyle.paddingTop = 6;
    customStyle.paddingBottom = 6;
    customStyle.verticalSpacing = 4;

    toggleButton = new Button();
    toggleButton.text = 'Tools';
    toggleButton.width = BUTTON_WIDTH * COLUMNS + 8;
    toggleButton.height = 36;
    toggleButton.onClick = _ -> setCollapsed(!collapsed);
    addComponent(toggleButton);

    infoLabel = new Label();
    infoLabel.customStyle.color = 0xFFFFFF;
    infoLabel.customStyle.fontSize = 12;
    addComponent(infoLabel);

    grid = new Grid();
    grid.columns = COLUMNS;
    grid.customStyle.horizontalSpacing = 4;
    grid.customStyle.verticalSpacing = 4;
    addComponent(grid);

    multiButton = addButton('Multi: Off', toggleMulti);
    boxButton = addButton('Box: Off', toggleBox);
    addButton('Stacked', removeStacked);

    addButton('Select All', () -> editor.performCommand(new SelectAllItemsCommand(true, true)));
    addButton('Deselect', () -> editor.performCommand(new DeselectAllItemsCommand()));
    addButton('Invert', () -> editor.performCommand(new InvertSelectedItemsCommand()));

    addButton('Nudge -', () -> nudgeSelection(-1));
    addButton('Nudge +', () -> nudgeSelection(1));
    addButton('Flip', flipSelection);

    refreshInfo();
  }

  public static function showToolbar(state:ChartEditorState):ChartEditorTouchToolbar
  {
    if (instance != null) return instance;
    final toolbar:ChartEditorTouchToolbar = new ChartEditorTouchToolbar(state);
    toolbar.left = 8;
    toolbar.top = ChartEditorState.TOP_BAR_HEIGHT + 8;
    Screen.instance.addComponent(toolbar);
    instance = toolbar;
    return toolbar;
  }

  public static function hideToolbar():Void
  {
    if (instance == null) return;
    Screen.instance.removeComponent(instance);
    instance = null;
  }

  function addButton(text:String, callback:Void->Void):Button
  {
    final button:Button = new Button();
    button.text = text;
    button.width = BUTTON_WIDTH;
    button.height = BUTTON_HEIGHT;
    button.onClick = function(_)
    {
      if (editor.isHaxeUIDialogOpen && ChartEditorCommandPalette.instance == null) return;
      callback();
      refreshInfo();
    };
    grid.addComponent(button);
    return button;
  }

  function setCollapsed(value:Bool):Void
  {
    collapsed = value;
    grid.hidden = collapsed;
    infoLabel.hidden = collapsed;
    toggleButton.text = collapsed ? 'Tools' : 'Tools (Hide)';
    refreshInfo();
  }

  public function isCollapsed():Bool
  {
    return collapsed;
  }

  public function applySession(collapsedState:Bool):Void
  {
    setCollapsed(collapsedState);
    if (multiButton != null) multiButton.text = editor.touchMultiSelect ? 'Multi: On' : 'Multi: Off';
    if (boxButton != null) boxButton.text = editor.touchBoxSelect ? 'Box: On' : 'Box: Off';
  }

  public function refreshInfo():Void
  {
    final covered:Bool = editor.docks?.left.current != null;
    if (hidden != covered) hidden = covered;
    final selected:Int = editor.currentNoteSelection.length + editor.currentEventSelection.length;
    infoLabel.text = 'Snap 1/${editor.noteSnapQuant}  Zoom ${editor.zoomLevelIndex + 1}/${ChartEditorState.ZOOM_LEVELS.length}  Selected $selected';
  }

  override function onReady():Void
  {
    super.onReady();
    setCollapsed(collapsed);
  }

  function hasSelection():Bool
  {
    return editor.currentNoteSelection.length > 0 || editor.currentEventSelection.length > 0;
  }

  function flipSelection():Void
  {
    if (editor.currentNoteSelection.length == 0) return;
    editor.performCommand(new FlipNotesCommand(editor.currentNoteSelection));
  }

  function nudgeSelection(direction:Int):Void
  {
    if (!hasSelection()) return;
    editor.performCommand(new MoveItemsCommand(editor.currentNoteSelection, editor.currentEventSelection, editor.noteSnapRatio * direction, 0, true));
  }

  function removeStacked():Void
  {
    if (editor.currentNoteSelection.length > 0) editor.performCommand(new RemoveStackedNotesCommand(editor.currentNoteSelection));
    else
      editor.performCommand(new RemoveStackedNotesCommand());
  }

  function toggleMulti():Void
  {
    editor.touchMultiSelect = !editor.touchMultiSelect;
    if (multiButton != null) multiButton.text = editor.touchMultiSelect ? 'Multi: On' : 'Multi: Off';
  }

  function toggleBox():Void
  {
    editor.touchBoxSelect = !editor.touchBoxSelect;
    if (boxButton != null) boxButton.text = editor.touchBoxSelect ? 'Box: On' : 'Box: Off';
  }
}
#end
