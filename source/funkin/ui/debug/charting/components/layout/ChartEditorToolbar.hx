package funkin.ui.debug.charting.components.layout;

#if FEATURE_CHART_EDITOR
import funkin.assets.Paths;
import funkin.ui.debug.charting.components.palette.ChartEditorCommandPalette;
import haxe.ui.components.Button;
import haxe.ui.components.Spacer;
import haxe.ui.components.VerticalRule;
import haxe.ui.containers.HBox;
import haxe.ui.core.Component;
import haxe.ui.events.MouseEvent;

private typedef ToolbarEntry =
{
  button:Button,
  ?enabled:Void->Bool,
  ?active:Void->Bool,
  ?text:Void->String
}

private typedef ToolbarSize =
{
  button:Button,
  share:Float
}

@:access(funkin.ui.debug.charting.ChartEditorState)
class ChartEditorToolbar extends HBox
{
  public static inline final HEIGHT:Int = #if FEATURE_TOUCH_CONTROLS 50 #else 38 #end;

  static inline final BUTTON_WIDTH:Float = #if FEATURE_TOUCH_CONTROLS 46 #else 32 #end;

  static inline final GAP:Float = 2;

  static final ICONS:String = 'ui/editors/chart-editor/icons/';

  final editor:ChartEditorState;

  final entries:Array<ToolbarEntry> = [];

  final sizes:Array<ToolbarSize> = [];

  var rules:Int = 0;

  var fitted:Float = -1;

  public function new(state:ChartEditorState)
  {
    super();
    editor = state;
    id = 'chartEditorToolbar';
    styleNames = 'toolbar';
    percentWidth = 100;
    height = HEIGHT;

    #if FEATURE_TOUCH_CONTROLS
    addButton('back', 'Leave the editor', () -> editor.quitChartEditor(true));
    #end
    addButton('save', 'Save Chart (Ctrl+S)', () -> press(editor.menubarItemSaveChart));
    addRule();
    addButton('undo', 'Undo (Ctrl+Z)', () -> press(editor.menubarItemUndo), () -> editor.undoHistory.length > 0);
    addButton('redo', 'Redo (Ctrl+Y)', () -> press(editor.menubarItemRedo), () -> editor.redoHistory.length > 0);
    addRule();
    addButton('cut', 'Cut (Ctrl+X)', () -> press(editor.menubarItemCut), hasSelection);
    addButton('copy', 'Copy (Ctrl+C)', () -> press(editor.menubarItemCopy), hasSelection);
    addButton('paste', 'Paste at the playhead (Ctrl+V)', () -> press(editor.menubarItemPaste));
    addButton('trash', 'Delete the selection (Delete)', () -> press(editor.menubarItemDelete), hasSelection);
    addButton('flip', 'Mirror the selected notes left to right (Ctrl+Shift+M)', () -> press(editor.menubarItemMirrorX), hasNotes);
    addRule();
    addStepper('magnet', 'Note snap. Click to go back to 1/16.', () -> '1/${editor.noteSnapQuant}', () -> press(editor.menuBarItemNoteSnapDecrease),
      () -> press(editor.menuBarItemNoteSnapIncrease), () -> editor.noteSnapQuantIndex = ChartEditorState.BASE_QUANT_INDEX);
    addStepper('search', 'Zoom. Click to go back to 1x.', () -> '${ChartEditorState.ZOOM_LEVELS[editor.zoomLevelIndex]}x', () -> editor.zoomLevelIndex--,
      () -> editor.zoomLevelIndex++, () -> editor.zoomLevelIndex = ChartEditorState.BASE_ZOOM_INDEX);
    addRule();
    addToggle('wave', 'Waveforms', () -> editor.menubarItemViewWaveforms.selected, value -> editor.menubarItemViewWaveforms.selected = value);
    addToggle('heat', 'Difficulty heatmap', () -> editor.showDifficultyHeatmap, value -> editor.menubarItemViewDifficultyHeatmap.selected = value);
    addToggle('metronome', 'Metronome', () -> !editor.metronomeMuted, value -> editor.menubarItemMuteMetronome.selected = !value);
    addToggle('hit', 'Hitsounds', () -> !editor.hitsoundsMuted, value -> editor.menubarItemMuteHitsounds.selected = !value);
    addRule();
    addButton('test', 'Playtest (Enter)', () -> press(editor.menubarItemPlaytestFull));
    addButton('command', 'Find a command (Ctrl+Shift+P)', () -> ChartEditorCommandPalette.openPalette(editor, '>'));

    final space:Spacer = new Spacer();
    space.percentWidth = 100;
    addComponent(space);

    addToggle('panel-left', 'Song panel', () -> isDockOpen(LEFT), value -> toggleDock(LEFT, value));
    addToggle('panel-right', 'Notes and events panel', () -> isDockOpen(RIGHT), value -> toggleDock(RIGHT, value));
  }

  public static function picture(name:String):haxe.ui.util.Variant
  {
    return Paths.file(ICONS + name, 'png').toString();
  }

  function hasSelection():Bool
  {
    return editor.currentNoteSelection.length > 0 || editor.currentEventSelection.length > 0;
  }

  function hasNotes():Bool
  {
    return editor.currentNoteSelection.length > 0;
  }

  function isDockOpen(side:ChartEditorDock.ChartEditorDockSide):Bool
  {
    return editor.docks?.isOpen(side) ?? false;
  }

  function toggleDock(side:ChartEditorDock.ChartEditorDockSide, value:Bool):Void
  {
    editor.docks?.setOpen(side, value);
  }

  static function press(item:Component):Void
  {
    if (item != null && !item.disabled) item.dispatch(new MouseEvent(MouseEvent.CLICK));
  }

  function run(action:Void->Void):Void
  {
    if (editor.isHaxeUIDialogOpen && ChartEditorCommandPalette.instance == null) return;
    action();
    sync();
  }

  function makeButton(name:String, tooltip:String, share:Float = 1):Button
  {
    final button:Button = new Button();
    button.allowFocus = false;
    button.styleNames = 'toolbarButton';
    button.tooltip = tooltip;
    button.verticalAlign = 'center';
    button.icon = picture(name);
    button.height = HEIGHT - 8;
    sizes.push({button: button, share: share});
    addComponent(button);
    return button;
  }

  function addButton(name:String, tooltip:String, action:Void->Void, ?enabled:Void->Bool):Button
  {
    final button:Button = makeButton(name, tooltip);
    button.onClick = _ -> run(action);
    if (enabled != null) entries.push({button: button, enabled: enabled});
    return button;
  }

  function addToggle(name:String, tooltip:String, active:Void->Bool, action:Bool->Void):Button
  {
    final button:Button = makeButton(name, tooltip);
    button.onClick = _ -> run(() -> action(!active()));
    entries.push({button: button, active: active});
    return button;
  }

  function addStepper(name:String, tooltip:String, text:Void->String, less:Void->Void, more:Void->Void, reset:Void->Void):Void
  {
    final minus:Button = makeButton('minus', tooltip, 0.7);
    minus.addClass('toolbarStep');
    minus.onClick = _ -> run(less);
    final value:Button = makeButton(name, tooltip, 2.3);
    value.addClass('toolbarValue');
    value.onClick = _ -> run(reset);
    value.onRightClick = _ -> run(less);
    entries.push({button: value, text: text});
    final plus:Button = makeButton('plus', tooltip, 0.7);
    plus.addClass('toolbarStep');
    plus.onClick = _ -> run(more);
  }

  function addRule():Void
  {
    final rule:VerticalRule = new VerticalRule();
    rule.height = 20;
    rule.verticalAlign = 'center';
    addComponent(rule);
    rules++;
  }

  function fit():Void
  {
    final room:Float = FlxG.width - paddingLeft;
    if (room == fitted) return;
    fitted = room;
    var shares:Float = 0;
    for (size in sizes)
      shares += size.share;
    final free:Float = room - (sizes.length + rules + 1) * GAP - rules * 3 - 12;
    final unit:Float = Math.min(BUTTON_WIDTH, free / shares);
    for (size in sizes)
      size.button.width = Math.floor(unit * size.share);
  }

  public function sync():Void
  {
    final space:Null<Float> = Main.debugDisplayPadding();
    final left:Float = space ?? 6;
    if (paddingLeft != left) paddingLeft = left;
    fit();
    for (entry in entries)
    {
      final button:Button = entry.button;
      if (entry.enabled != null)
      {
        final off:Bool = !entry.enabled();
        if (button.disabled != off) button.disabled = off;
      }
      if (entry.active != null)
      {
        final on:Bool = entry.active();
        if (button.hasClass('toolbarOn') != on)
        {
          if (on) button.addClass('toolbarOn');
          else
            button.removeClass('toolbarOn');
        }
      }
      if (entry.text != null)
      {
        final text:String = entry.text();
        if (button.text != text) button.text = text;
      }
    }
  }
}
#end
