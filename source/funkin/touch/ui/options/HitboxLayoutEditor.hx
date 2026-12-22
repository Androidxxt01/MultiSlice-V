package funkin.touch.ui.options;

#if FEATURE_TOUCH_CONTROLS
import flixel.FlxG;
import flixel.input.FlxPointer;
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.util.FlxDestroyUtil;
import funkin.audio.FunkinSound;
import funkin.graphics.FunkinCamera;
import funkin.graphics.FunkinSprite;
import funkin.touch.ui.FunkinHitbox;
import funkin.touch.ui.FunkinHitbox.FunkinHint;
import funkin.touch.ui.FunkinHitbox.FunkinHitboxControlSchemes;
import funkin.touch.ui.HitboxLayout;
import funkin.touch.ui.HitboxLayout.HitboxHintLayout;
import funkin.ui.MusicBeatSubState;
import funkin.util.system.HapticUtil;
import funkin.util.input.TouchUtil;

typedef EditorButton =
{
  var bg:FunkinSprite;
  var label:FlxText;
  var action:Void->Void;
}

class HitboxLayoutEditor extends MusicBeatSubState
{
  static inline final SCALE_STEP:Float = 0.1;

  static inline final BUTTON_WIDTH:Int = 150;

  static inline final BUTTON_HEIGHT:Int = 64;

  var editorCamera:FunkinCamera;

  var scheme:String;

  var layoutHitbox:Null<FunkinHitbox> = null;

  var working:Array<HitboxHintLayout> = [];

  var selectedIndex:Int = -1;

  var dragging:Bool = false;

  var grabX:Float = 0;

  var grabY:Float = 0;

  var pinchBase:Float = 1;

  var wasPinching:Bool = false;

  var buttons:Array<EditorButton> = [];

  var modeButton:Null<EditorButton> = null;

  var infoText:FlxText;

  var world:FlxPoint = FlxPoint.get();

  var previousUpdate:Bool = false;

  var previousDraw:Bool = false;

  public function new()
  {
    super();
    scheme = HitboxLayout.isEditable(Preferences.controlsScheme) ? Preferences.controlsScheme : FunkinHitboxControlSchemes.DoubleThumbDPad;
  }

  override public function create():Void
  {
    hideControlsWithController = false;
    super.create();

    previousUpdate = FlxG.state.persistentUpdate;
    previousDraw = FlxG.state.persistentDraw;
    FlxG.state.persistentUpdate = false;
    FlxG.state.persistentDraw = false;

    editorCamera = new FunkinCamera('hitboxLayoutEditor');
    editorCamera.bgColor = 0xFF101018;
    FlxG.cameras.add(editorCamera, false);

    infoText = new FlxText(0, 96, FlxG.width, '');
    infoText.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    infoText.cameras = [editorCamera];

    rebuild(HitboxLayout.get(scheme));

    final labels:Array<String> = ['Mode', '-', '+', 'Reset', 'Save'];
    final actions:Array<Void->Void> = [switchScheme, scaleSelected.bind(-SCALE_STEP), scaleSelected.bind(SCALE_STEP), reset, saveAndClose];
    final spacing:Int = 16;
    final total:Int = labels.length * BUTTON_WIDTH + (labels.length - 1) * spacing;
    var x:Float = (FlxG.width - total) / 2;
    for (i in 0...labels.length)
    {
      final button:EditorButton = createButton(x, 16, labels[i], actions[i]);
      if (i == 0) modeButton = button;
      x += BUTTON_WIDTH + spacing;
    }

    add(infoText);
    refreshInfo();

    addBackButton(FlxG.width - 230, FlxG.height - 200, FlxColor.WHITE, cancel, 0.6);
  }

  function createButton(x:Float, y:Float, text:String, action:Void->Void):EditorButton
  {
    final bg:FunkinSprite = new FunkinSprite(x, y).makeSolidColor(BUTTON_WIDTH, BUTTON_HEIGHT, 0xCC2A2540);
    bg.cameras = [editorCamera];
    add(bg);

    final label:FlxText = new FlxText(x, y + (BUTTON_HEIGHT - 30) / 2, BUTTON_WIDTH, text);
    label.setFormat(Paths.font('vcr.ttf'), 28, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    label.cameras = [editorCamera];
    add(label);

    final button:EditorButton = {bg: bg, label: label, action: action};
    buttons.push(button);
    return button;
  }

  function rebuild(?layout:Null<Array<HitboxHintLayout>>):Void
  {
    if (layoutHitbox != null)
    {
      remove(layoutHitbox, true);
      layoutHitbox = FlxDestroyUtil.destroy(layoutHitbox);
    }

    HitboxLayout.preview = layout;
    HitboxLayout.previewScheme = scheme;
    layoutHitbox = new FunkinHitbox(scheme, false);
    HitboxLayout.preview = null;
    HitboxLayout.previewScheme = null;

    layoutHitbox.active = false;
    layoutHitbox.effects = false;
    layoutHitbox.cameras = [editorCamera];
    insert(0, layoutHitbox);

    working = [];
    for (i in 0...layoutHitbox.members.length)
    {
      final hint:Null<FunkinHint> = layoutHitbox.members[i];
      if (hint == null) continue;
      hint.cameras = [editorCamera];
      final scale:Float = layout != null && i < layout.length ? layout[i].scale : 1;
      working.push({x: hint.x + hint.width / 2, y: hint.y + hint.height / 2, scale: scale});
    }

    if (selectedIndex >= working.length) selectedIndex = -1;
    highlight();
  }

  function highlight():Void
  {
    if (layoutHitbox == null) return;
    for (i in 0...layoutHitbox.members.length)
    {
      final hint:Null<FunkinHint> = layoutHitbox.members[i];
      if (hint == null) continue;
      hint.alpha = i == selectedIndex ? 1 : 0.55;
      hint.color = i == selectedIndex ? FlxColor.WHITE : 0xFFB0B0B0;
    }
  }

  function refreshInfo():Void
  {
    final mode:String = scheme == FunkinHitboxControlSchemes.Arrows ? 'Arrows' : 'D-Pad';
    if (modeButton != null) modeButton.label.text = mode;
    infoText.text = selectedIndex >= 0 ? 'Drag to move, pinch or use - and + to resize (${Math.round(working[selectedIndex].scale * 100)}%)' : 'Tap a button to select it';
  }

  function switchScheme():Void
  {
    scheme = scheme == FunkinHitboxControlSchemes.Arrows ? FunkinHitboxControlSchemes.DoubleThumbDPad : FunkinHitboxControlSchemes.Arrows;
    selectedIndex = -1;
    rebuild(HitboxLayout.get(scheme));
    refreshInfo();
  }

  function scaleSelected(change:Float):Void
  {
    if (selectedIndex < 0) return;
    setScale(working[selectedIndex].scale + change);
  }

  function setScale(value:Float):Void
  {
    if (selectedIndex < 0) return;
    final clamped:Float = Math.round(Math.max(HitboxLayout.MIN_SCALE, Math.min(HitboxLayout.MAX_SCALE, value)) * 100) / 100;
    if (Math.abs(clamped - working[selectedIndex].scale) < 0.01) return;
    working[selectedIndex].scale = clamped;
    rebuild(working.copy());
    refreshInfo();
  }

  function reset():Void
  {
    HitboxLayout.clear(scheme);
    selectedIndex = -1;
    rebuild(null);
    refreshInfo();
    HapticUtil.vibrate(0, 0.02, 0.6);
  }

  function saveAndClose():Void
  {
    HitboxLayout.set(scheme, working);
    FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu'), 0.6);
    close();
  }

  function cancel():Void
  {
    close();
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    final pointer:Null<FlxPointer> = TouchUtil.touch;
    if (pointer == null || layoutHitbox == null) return;
    pointer.getWorldPosition(editorCamera, world);

    if (TouchUtil.pinching && selectedIndex >= 0)
    {
      if (!wasPinching) pinchBase = working[selectedIndex].scale;
      wasPinching = true;
      dragging = false;
      final target:Float = pinchBase * TouchUtil.pinchScale;
      if (Math.abs(target - working[selectedIndex].scale) >= 0.05) setScale(target);
      return;
    }

    if (wasPinching)
    {
      if (!TouchUtil.pressed) wasPinching = false;
      return;
    }

    if (TouchUtil.justPressed)
    {
      for (button in buttons)
      {
        if (button.bg.overlapsPoint(world, true, editorCamera))
        {
          button.bg.alpha = 0.6;
          button.action();
          FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu'), 0.5);
          return;
        }
      }

      selectedIndex = pick();
      dragging = selectedIndex >= 0;
      if (dragging)
      {
        grabX = world.x - working[selectedIndex].x;
        grabY = world.y - working[selectedIndex].y;
        HapticUtil.vibrate(0, 0.01, 0.4);
      }
      highlight();
      refreshInfo();
    }

    if (dragging && TouchUtil.pressed && selectedIndex >= 0)
    {
      final hint:Null<FunkinHint> = layoutHitbox.members[selectedIndex];
      if (hint != null)
      {
        final halfWidth:Float = hint.width / 2;
        final halfHeight:Float = hint.height / 2;
        final centerX:Float = Math.max(halfWidth, Math.min(FlxG.width - halfWidth, world.x - grabX));
        final centerY:Float = Math.max(halfHeight, Math.min(FlxG.height - halfHeight, world.y - grabY));
        working[selectedIndex].x = centerX;
        working[selectedIndex].y = centerY;
        hint.setPosition(centerX - halfWidth, centerY - halfHeight);
      }
    }

    if (TouchUtil.justReleased)
    {
      dragging = false;
      for (button in buttons)
        button.bg.alpha = 1;
    }
  }

  function pick():Int
  {
    if (layoutHitbox == null) return -1;
    var i:Int = layoutHitbox.members.length - 1;
    while (i >= 0)
    {
      final hint:Null<FunkinHint> = layoutHitbox.members[i];
      if (hint != null && hint.containsWorldPoint(world, editorCamera)) return i;
      i--;
    }
    return -1;
  }

  override public function destroy():Void
  {
    FlxG.state.persistentUpdate = previousUpdate;
    FlxG.state.persistentDraw = previousDraw;
    world = FlxDestroyUtil.put(world);
    if (editorCamera != null && FlxG.cameras.list.contains(editorCamera)) FlxG.cameras.remove(editorCamera);
    super.destroy();
  }
}
#end
