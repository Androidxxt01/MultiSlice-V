package funkin.ui.debug.scene3d;

#if (FEATURE_HAXEUI && FEATURE_FOXLITE)
import flixel.text.FlxText;
import flixel.util.FlxColor;
import foxlite.FoxCamera;
import foxlite.FoxModel;
import foxlite.FoxObject;
import foxlite.FoxScene;
import foxlite.FoxShader;
import foxlite.material.FoxMaterial;
import foxlite.mesh.FoxLineMesh;
import funkin.data.scene3d.Scene3DData;
import funkin.graphics.scene3d.Scene3DInstance;
import funkin.graphics.scene3d.Scene3DOrbit;
import funkin.ui.debug.EditorCanvas;
import funkin.ui.debug.scene3d.TransformGizmo.GizmoTool;
import openfl.geom.Vector3D;

private enum abstract ViewDrag(Int)
{
  var NOTHING;
  var ORBIT;
  var PAN;
  var LOOK;
  var GIZMO;
}

/**
 * The 3D view of the 3D Editor: the camera, what is under the pointer, the gizmo and everything drawn over the scene.
 */
class Scene3DViewport
{
  static inline final CLICK_DISTANCE:Float = 6;
  static inline final ICON_SIZE:Float = 30;
  static inline final BALL_RADIUS:Float = 34;
  static inline final GRID_LINES:Int = 20;

  static final SELECTED_COLOR:FlxColor = 0xFFFFB43B;
  static final HOVER_COLOR:FlxColor = 0x99FFFFFF;

  public final scene:FoxScene;
  public final camera:FoxCamera;
  public final orbit:Scene3DOrbit = new Scene3DOrbit();
  public final view:EditorView = new EditorView();
  public final gizmo:TransformGizmo = new TransformGizmo();
  public final canvas:EditorCanvas = new EditorCanvas();
  public final transformer:Scene3DTransformer = new Scene3DTransformer();
  public final labels:Array<FlxText> = [];

  public var showGrid:Bool = true;
  public var showIcons:Bool = true;
  public var localAxes:Bool = false;
  public var snapping:Bool = false;
  public var moveStep:Float = 0.25;
  public var turnStep:Float = 15;
  public var sizeStep:Float = 0.1;

  /**
   * Whether the pointer is busy with the view, so nothing else should react to it.
   */
  public var busy(get, never):Bool;

  inline function get_busy():Bool return dragging != NOTHING;

  public var transforming(get, never):Bool;

  inline function get_transforming():Bool return dragging == GIZMO;

  public var flying(get, never):Bool;

  inline function get_flying():Bool return dragging == LOOK;

  final editor:Scene3DEditorState;
  final box:SceneBox = new SceneBox();
  final dragLabel:FlxText;
  var grid:Null<FoxModel> = null;

  var dragging:ViewDrag = NOTHING;
  var dragButton:Int = 0;
  var dragMoved:Bool = false;
  var dragStartX:Float = 0;
  var dragStartY:Float = 0;
  var lastX:Float = 0;
  var lastY:Float = 0;
  var hovered:String = '';
  var hoverX:Float = -1;
  var hoverY:Float = -1;

  var pickX:Float = -100;
  var pickY:Float = -100;

  var goal:Null<Array<Float>> = null;

  public function new(editor:Scene3DEditorState, x:Float, y:Float, width:Int, height:Int)
  {
    this.editor = editor;
    scene = new FoxScene(width, height);
    scene.antialiasing = true;
    scene.scrollFactor.set();
    camera = new FoxCamera(0, 0, 0, 0xFF202028);
    camera.near = 0.05;
    camera.far = 3000;
    camera.fov = 60;
    scene.foxCameras.push(camera);
    orbit.focus(0, 0.5, 0, 16);
    orbit.yaw = 35;
    orbit.pitch = -28;

    for (letter in ['X', 'Y', 'Z'])
    {
      final label:FlxText = new FlxText(0, 0, 20, letter, 11);
      label.alignment = CENTER;
      label.bold = true;
      label.color = 0xFF14161A;
      label.scrollFactor.set();
      labels.push(label);
    }
    dragLabel = new FlxText(0, 0, 0, '', 14);
    dragLabel.setBorderStyle(OUTLINE, FlxColor.BLACK, 1);
    dragLabel.scrollFactor.set();
    dragLabel.visible = false;
    labels.push(dragLabel);
    place(x, y);
  }

  /**
   * Adds what needs the graphics card. Returns the problem, if there was one.
   */
  public function build(instance:Scene3DInstance):Null<String>
  {
    scene.add(instance.root);
    try
    {
      grid = createGrid();
      scene.add(grid);
    }
    catch (e:Dynamic)
    {
      grid = null;
      return 'grid: $e';
    }
    return null;
  }

  public function resize(x:Float, y:Float, width:Int, height:Int):Void
  {
    scene.setupBuffers(width, height);
    camera.aspect = camera.aspect;
    place(x, y);
  }

  function place(x:Float, y:Float):Void
  {
    scene.setPosition(x, y);
    view.setArea(x, y, scene.__width, scene.__height);
  }

  static function createGrid():FoxModel
  {
    final material:FoxMaterial = new FoxMaterial(FoxShader.fromAsset(FoxShader.BASIC, ['SOLID', 'UNSHADED', 'VERTEX_COLORS']));
    material.renderMode = 1;
    material.lineWidth = 1;
    final mesh:FoxLineMesh = new FoxLineMesh(material);
    for (index in -GRID_LINES...GRID_LINES + 1)
    {
      final color:FlxColor = index % 10 == 0 ? 0xFF565C6B : 0xFF3A3F4B;
      final alongZ:FlxColor = index == 0 ? TransformGizmo.AXIS_COLORS[2] : color;
      final alongX:FlxColor = index == 0 ? TransformGizmo.AXIS_COLORS[0] : color;
      mesh.addLine(new Vector3D(index, 0, -GRID_LINES), new Vector3D(index, 0, GRID_LINES), alongZ, alongZ);
      mesh.addLine(new Vector3D(-GRID_LINES, 0, index), new Vector3D(GRID_LINES, 0, index), alongX, alongX);
    }
    mesh.build();
    final model:FoxModel = new FoxModel(0, 0, 0);
    model.frustumCulling = false;
    model.castShadows = false;
    model.addMesh(mesh);
    return model;
  }

  public function update(elapsed:Float, overUI:Bool, keysFree:Bool):Void
  {
    followGoal(elapsed);
    handlePointer(overUI);
    if (flying) fly(elapsed);
    #if mobile
    handleTouch();
    #end

    orbit.apply(camera);
    camera.update(0);
    refreshView();
    updateGrid();
    if (!transforming) updateGizmo(keysFree);
  }

  function refreshView():Void
  {
    final eye:Array<Float> = orbit.position();
    view.near = camera.near;
    view.setCamera(eye[0], eye[1], eye[2], orbit.pitch, orbit.yaw, 0, camera.fov);
  }

  function updateGrid():Void
  {
    final model:Null<FoxModel> = grid;
    if (model == null) return;
    model.visible = showGrid;
    final step:Float = Math.pow(10, Math.max(0, Math.floor(Math.log(Math.max(1, orbit.distance) / 6) / Math.log(10))));
    final lift:Float = Math.max(0.004, Math.abs(view.eye[1]) * 0.0015);
    model.setPosition(0, view.eye[1] < 0 ? -lift : lift, 0);
    model.setScale(step, 1, step);
  }

  function updateGizmo(keysFree:Bool):Void
  {
    final names:Array<String> = editor.selection;
    gizmo.visible = names.length > 0;
    if (names.length == 0) return;
    var count:Int = 0;
    final sum:Array<Float> = [0, 0, 0];
    for (name in names)
    {
      final position:Null<Array<Float>> = positionOf(name);
      if (position == null) continue;
      for (i in 0...3) sum[i] += position[i];
      count++;
    }
    gizmo.visible = count > 0;
    if (count == 0) return;
    for (i in 0...3) gizmo.origin[i] = sum[i] / count;
    final axes:Array<Float> = localAxes || gizmo.tool == SCALE ? axesOf(editor.selected) : [1, 0, 0, 0, 1, 0, 0, 0, 1];
    for (axis in 0...3)
      for (i in 0...3)
        gizmo.axes[axis][i] = axes[axis * 3 + i];
  }

  public function positionOf(name:String):Null<Array<Float>>
  {
    if (name == Scene3DEditorState.CAMERA_ID) return Scene3DData.vector(Scene3DData.child(editor.data, 'camera'), 'position', 0);
    final node:Null<FoxObject> = editor.instance.get(name);
    return node == null ? null : SceneMath.position(node);
  }

  function axesOf(name:String):Array<Float>
  {
    if (name == Scene3DEditorState.CAMERA_ID)
    {
      final angles:Array<Float> = Scene3DData.vector(Scene3DData.child(editor.data, 'camera'), 'rotation', 0);
      return SceneMath.fromCameraAngles(angles[0], angles[1], angles[2]);
    }
    return SceneMath.unitAxes(SceneMath.basis(editor.instance.get(name)));
  }

  function handlePointer(overUI:Bool):Void
  {
    final x:Float = FlxG.mouse.viewX;
    final y:Float = FlxG.mouse.viewY;
    #if mobile
    if (FlxG.touches.list.length > 1)
    {
      if (transforming) finishTransform();
      dragging = NOTHING;
      return;
    }
    #end

    if (dragging == NOTHING)
    {
      if (overUI)
      {
        gizmo.clearHover();
        hovered = '';
        return;
      }
      if (FlxG.mouse.wheel != 0)
      {
        goal = null;
        orbit.zoom(Math.pow(0.88, Math.max(-4, Math.min(4, FlxG.mouse.wheel))));
      }
      #if !mobile
      hover(x, y);
      #end
      startDrag(x, y);
      return;
    }

    final down:Bool = switch (dragButton)
    {
      case 1: FlxG.mouse.pressed;
      case 2: FlxG.mouse.pressedRight;
      default: FlxG.mouse.pressedMiddle;
    };
    final dx:Float = x - lastX;
    final dy:Float = y - lastY;
    lastX = x;
    lastY = y;
    if (!dragMoved && Math.abs(x - dragStartX) + Math.abs(y - dragStartY) > CLICK_DISTANCE) dragMoved = true;

    if (!down)
    {
      final what:ViewDrag = dragging;
      dragging = NOTHING;
      if (what == GIZMO) finishTransform();
      else if (!dragMoved && dragButton == 1) click(x, y);
      else if (!dragMoved && dragButton == 2) editor.openContextMenu(x, y, pick(x, y));
      return;
    }

    switch (dragging)
    {
      case GIZMO:
        dragGizmo(x, y);
      case ORBIT if (dragMoved):
        orbit.orbit(-dx * 0.3, -dy * 0.3);
      case PAN if (dragMoved):
        orbit.pan(dx, dy, view.height, camera.fov);
      case LOOK if (dragMoved):
        final eye:Array<Float> = orbit.position();
        orbit.orbit(-dx * 0.18, -dy * 0.18);
        putEye(eye);
      default:
    }
  }

  function startDrag(x:Float, y:Float):Void
  {
    dragButton = FlxG.mouse.justPressed ? 1 : (FlxG.mouse.justPressedRight ? 2 : (FlxG.mouse.justPressedMiddle ? 3 : 0));
    if (dragButton == 0) return;
    dragStartX = lastX = x;
    dragStartY = lastY = y;
    dragMoved = false;
    goal = null;
    refreshView();
    if (dragButton == 1 && gizmo.grab(view, x, y))
    {
      editor.commitHistory();
      transformer.begin(editor.instance, editor.selection, gizmo.origin);
      dragging = GIZMO;
      return;
    }
    dragging = switch (dragButton)
    {
      case 1: FlxG.keys.pressed.SHIFT ? PAN : ORBIT;
      case 2: LOOK;
      default: PAN;
    };
  }

  function dragGizmo(x:Float, y:Float):Void
  {
    if (!dragMoved) return;
    gizmo.drag(view, x, y);
    final snap:Bool = snapping != FlxG.keys.pressed.CONTROL;
    switch (gizmo.tool)
    {
      case MOVE:
        if (snap) gizmo.snapMove(moveStep, !localAxes);
        transformer.move(gizmo.moved);
        for (i in 0...3) gizmo.origin[i] = transformer.pivot[i] + gizmo.moved[i];
      case ROTATE:
        if (snap) gizmo.snapTurn(turnStep);
        transformer.turn(gizmo.turnAxis, gizmo.turned);
      case SCALE:
        if (snap) gizmo.snapSize(sizeStep);
        transformer.resize(gizmo.resized);
      default:
    }
    editor.objectsMoved();
  }

  function finishTransform():Void
  {
    gizmo.release();
    transformer.end();
    editor.transformDone();
  }

  /**
   * Leaves the objects as they were before the drag.
   */
  public function cancelTransform():Bool
  {
    if (!transforming) return false;
    dragging = NOTHING;
    gizmo.release();
    transformer.end();
    editor.revertTransform();
    return true;
  }

  function putEye(eye:Array<Float>):Void
  {
    final forward:Array<Float> = orbit.forward();
    orbit.focus(eye[0] + forward[0] * orbit.distance, eye[1] + forward[1] * orbit.distance, eye[2] + forward[2] * orbit.distance);
  }

  function fly(elapsed:Float):Void
  {
    final keys = FlxG.keys.pressed;
    final ahead:Float = (keys.W ? 1 : 0) - (keys.S ? 1 : 0);
    final side:Float = (keys.D ? 1 : 0) - (keys.A ? 1 : 0);
    final rise:Float = (keys.E ? 1 : 0) - (keys.Q ? 1 : 0);
    if (ahead == 0 && side == 0 && rise == 0) return;
    dragMoved = true;
    final speed:Float = Math.max(2, orbit.distance * 0.8) * (keys.SHIFT ? 3 : 1) * elapsed;
    orbit.targetX += (view.forward[0] * ahead + view.right[0] * side) * speed;
    orbit.targetY += (view.forward[1] * ahead + rise) * speed;
    orbit.targetZ += (view.forward[2] * ahead + view.right[2] * side) * speed;
  }

  #if mobile
  function handleTouch():Void
  {
    if (!funkin.util.input.TouchGestureUtil.update()) return;
    final x:Float = funkin.util.input.TouchGestureUtil.centerX;
    if (x < view.x || x > view.x + view.width) return;
    goal = null;
    final ratio:Float = funkin.util.input.TouchGestureUtil.zoomRatio;
    if (ratio != 1 && ratio > 0) orbit.zoom(1 / ratio);
    orbit.pan(funkin.util.input.TouchGestureUtil.panX, funkin.util.input.TouchGestureUtil.panY, view.height, camera.fov);
  }
  #end

  function hover(x:Float, y:Float):Void
  {
    if (gizmo.hover(view, x, y) || ballAt(x, y) >= 0)
    {
      hovered = '';
      return;
    }
    if (x == hoverX && y == hoverY) return;
    hoverX = x;
    hoverY = y;
    hovered = pick(x, y);
  }

  function click(x:Float, y:Float):Void
  {
    final side:Int = ballAt(x, y);
    if (side >= 0)
    {
      final angles:Array<Float> = [[90.0, 0], [0.0, -89], [0.0, 0], [-90.0, 0], [0.0, 89], [180.0, 0]][side];
      lookFrom(angles[0], angles[1]);
      return;
    }
    final samePlace:Bool = Math.abs(x - pickX) + Math.abs(y - pickY) < 5;
    pickX = x;
    pickY = y;
    editor.select(pick(x, y, samePlace ? editor.selected : ''), FlxG.keys.pressed.SHIFT);
  }

  /**
   * The object at a point of the screen, or an empty text.
   *
   * @param after  When this one is there, gives the one behind it.
   */
  public function pick(x:Float, y:Float, after:String = ''):String
  {
    refreshView();
    final found:Array<String> = [];
    if (showIcons)
    {
      final reach:Float = ICON_SIZE / 2 + #if mobile 14 #else 3 #end;
      final icons:Array<{name:String, depth:Float}> = [];
      for (name in iconNames())
      {
        final position:Null<Array<Float>> = positionOf(name);
        if (position == null || !view.project(position[0], position[1], position[2])) continue;
        if (Math.abs(view.px - x) <= reach && Math.abs(view.py - y) <= reach) icons.push({name: name, depth: view.depth});
      }
      icons.sort((a, b) -> a.depth < b.depth ? -1 : 1);
      for (icon in icons) found.push(icon.name);
    }
    final ray:foxlite.math.FoxRay = camera.screenRay(x - view.x, y - view.y, view.width, view.height);
    for (hit in scene.raycastAll(ray, null, model -> model != grid, true))
    {
      final owner:String = ownerOf(hit.object);
      if (owner.length > 0 && !found.contains(owner)) found.push(owner);
    }
    if (found.length == 0) return '';
    final index:Int = after.length > 0 ? found.indexOf(after) : -1;
    return found[(index + 1) % found.length];
  }

  function ownerOf(object:Dynamic):String
  {
    var current:Null<FoxObject> = Std.isOfType(object, FoxObject) ? cast object : null;
    while (current != null)
    {
      for (name => node in editor.instance.nodes) if (node.node == current) return name;
      current = current.parent;
    }
    return '';
  }

  function iconNames():Array<String>
  {
    final result:Array<String> = [Scene3DEditorState.CAMERA_ID];
    for (entry in Scene3DData.objects(editor.data))
    {
      final type:String = Scene3DData.string(entry, 'type', 'empty');
      if (type == 'empty' || Scene3DData.isLight(type)) result.push(Scene3DData.string(entry, 'name', ''));
    }
    return result;
  }

  /**
   * Turns the view towards a side, without a jump.
   */
  public function lookFrom(yaw:Float, pitch:Float):Void
  {
    goal = [orbit.targetX, orbit.targetY, orbit.targetZ, orbit.distance, yaw, pitch];
  }

  /**
   * Moves the view so that the objects fill it.
   */
  public function frame(names:Array<String>):Void
  {
    final low:Array<Float> = [Math.POSITIVE_INFINITY, Math.POSITIVE_INFINITY, Math.POSITIVE_INFINITY];
    final high:Array<Float> = [Math.NEGATIVE_INFINITY, Math.NEGATIVE_INFINITY, Math.NEGATIVE_INFINITY];
    var any:Bool = false;
    for (name in names)
    {
      final position:Null<Array<Float>> = positionOf(name);
      if (position == null) continue;
      any = true;
      final measured:Bool = box.measure(shownBy(name));
      final center:Array<Float> = measured ? box.center : position;
      final radius:Float = measured ? box.radius : 0.5;
      for (i in 0...3)
      {
        low[i] = Math.min(low[i], center[i] - radius);
        high[i] = Math.max(high[i], center[i] + radius);
      }
    }
    if (!any) return;
    var size:Float = 0;
    for (i in 0...3) size = Math.max(size, high[i] - low[i]);
    final distance:Float = size / 2 / Math.tan(camera.fov * Math.PI / 360) * 1.8;
    goal = [(low[0] + high[0]) / 2, (low[1] + high[1]) / 2, (low[2] + high[2]) / 2, Math.max(0.6, distance), orbit.yaw, orbit.pitch];
  }

  /**
   * Looks from a position with some angles, at once.
   */
  public function lookThrough(position:Array<Float>, pitch:Float, yaw:Float):Void
  {
    goal = null;
    orbit.yaw = yaw;
    orbit.pitch = Math.max(-Scene3DOrbit.MAX_PITCH, Math.min(Scene3DOrbit.MAX_PITCH, pitch));
    putEye(position);
  }

  function followGoal(elapsed:Float):Void
  {
    final to:Null<Array<Float>> = goal;
    if (to == null) return;
    final amount:Float = 1 - Math.exp(-elapsed * 14);
    final turn:Float = Scene3DOrbit.wrap(to[4] - orbit.yaw);
    orbit.focus(orbit.targetX + (to[0] - orbit.targetX) * amount, orbit.targetY + (to[1] - orbit.targetY) * amount,
      orbit.targetZ + (to[2] - orbit.targetZ) * amount, orbit.distance + (to[3] - orbit.distance) * amount);
    orbit.yaw = Scene3DOrbit.wrap(orbit.yaw + turn * amount);
    orbit.pitch += (to[5] - orbit.pitch) * amount;
    final left:Float = Math.abs(turn) + Math.abs(to[5] - orbit.pitch) + (Math.abs(to[0] - orbit.targetX) + Math.abs(to[1] - orbit.targetY)
      + Math.abs(to[2] - orbit.targetZ) + Math.abs(to[3] - orbit.distance)) / Math.max(0.1, orbit.distance) * 50;
    if (left > 0.05) return;
    orbit.focus(to[0], to[1], to[2], to[3]);
    orbit.yaw = Scene3DOrbit.wrap(to[4]);
    orbit.pitch = to[5];
    goal = null;
  }

  /**
   * Draws everything that goes over the scene.
   */
  public function drawOverlay():Void
  {
    canvas.begin();
    refreshView();
    if (showIcons) drawHelpers();
    if (hovered.length > 0 && !editor.selection.contains(hovered) && box.measure(shownBy(hovered))) box.draw(canvas, view, 1.5, HOVER_COLOR);
    for (name in editor.selection)
    {
      final main:Bool = name == editor.selected;
      if (box.measure(shownBy(name))) box.draw(canvas, view, main ? 2 : 1.5, main ? SELECTED_COLOR : SELECTED_COLOR.withAlpha(150));
      drawParentLink(name);
    }
    gizmo.draw(canvas, view);
    drawBall();
    canvas.frame(view.x + 0.5, view.y + 0.5, view.width - 1, view.height - 1, 1, 0xFF0E1014);

    final text:String = transforming && dragMoved ? gizmo.describe() : '';
    dragLabel.visible = text.length > 0;
    if (text.length > 0)
    {
      if (dragLabel.text != text) dragLabel.text = text;
      dragLabel.setPosition(Math.min(lastX + 22, view.x + view.width - dragLabel.width - 6), Math.max(view.y + 4, lastY - 26));
    }
  }

  /**
   * What an object shows. An empty one shows what is inside of it.
   */
  function shownBy(name:String):Null<FoxObject>
  {
    return editor.instance.getContent(name) ?? editor.instance.get(name);
  }

  function drawParentLink(name:String):Void
  {
    final entry:Null<Dynamic> = Scene3DData.findObject(editor.data, name);
    final parent:String = entry == null ? '' : Scene3DData.string(entry, 'parent', '');
    if (parent.length == 0) return;
    final from:Null<Array<Float>> = positionOf(name);
    final to:Null<Array<Float>> = positionOf(parent);
    if (from != null && to != null) view.line(canvas, from[0], from[1], from[2], to[0], to[1], to[2], 1.5, 0xAA9AA3B2, true);
  }

  function drawHelpers():Void
  {
    drawStartCamera();
    for (entry in Scene3DData.objects(editor.data))
    {
      final type:String = Scene3DData.string(entry, 'type', 'empty');
      if (type != 'empty' && !Scene3DData.isLight(type)) continue;
      final name:String = Scene3DData.string(entry, 'name', '');
      final node:Null<FoxObject> = editor.instance.get(name);
      if (node == null) continue;
      final chosen:Bool = editor.selection.contains(name);
      final position:Array<Float> = SceneMath.position(node);
      final color:FlxColor = type == 'empty' ? 0xFFB9C0CE : Scene3DData.color(entry, 'color', FlxColor.WHITE);
      if (chosen && type != 'empty') drawLight(entry, type, node, position, color);
      if (!view.project(position[0], position[1], position[2])) continue;
      final visible:Bool = Scene3DData.bool(entry, 'visible', true);
      final icon:EditorIcon = switch (type)
      {
        case 'pointLight': BULB;
        case 'spotLight': SPOT;
        case 'directionalLight': SUN;
        default: EMPTY;
      };
      drawIcon(icon, color, chosen, name == hovered, visible);
    }
  }

  function drawIcon(icon:EditorIcon, color:FlxColor, chosen:Bool, lit:Bool, visible:Bool):Void
  {
    final size:Float = lit || chosen ? ICON_SIZE + 4 : ICON_SIZE;
    canvas.disc(view.px, view.py, size / 2 + 1, chosen ? SELECTED_COLOR : (lit ? 0xCCFFFFFF : 0x9914161A));
    canvas.disc(view.px, view.py, size / 2 - 1.5, 0xE61E2128);
    canvas.icon(icon, view.px, view.py, size * 0.72, color.withAlpha(visible ? 255 : 90));
  }

  function drawLight(entry:Dynamic, type:String, node:FoxObject, position:Array<Float>, color:FlxColor):Void
  {
    final line:FlxColor = color.withAlpha(170);
    final axes:Array<Float> = SceneMath.unitAxes(SceneMath.basis(node));
    final right:Array<Float> = [axes[0], axes[1], axes[2]];
    final up:Array<Float> = [axes[3], axes[4], axes[5]];
    final ahead:Array<Float> = [-axes[6], -axes[7], -axes[8]];
    switch (type)
    {
      case 'pointLight':
        final range:Float = Scene3DData.float(entry, 'range', 8);
        drawRing(position, [1, 0, 0], [0, 1, 0], range, line);
        drawRing(position, [0, 1, 0], [0, 0, 1], range, line);
        drawRing(position, [1, 0, 0], [0, 0, 1], range, line);
      case 'spotLight':
        final range:Float = Scene3DData.float(entry, 'range', 12);
        final half:Float = Math.PI / 4;
        final end:Array<Float> = [for (i in 0...3) position[i] + ahead[i] * range * Math.cos(half)];
        final radius:Float = range * Math.sin(half);
        drawRing(end, right, up, radius, line);
        for (side in [right, up])
          for (sign in [-1, 1])
            view.line(canvas, position[0], position[1], position[2], end[0] + side[0] * radius * sign, end[1] + side[1] * radius * sign,
              end[2] + side[2] * radius * sign, 1.5, line);
      default:
        final length:Float = 60 / view.pixelsPerUnit(position[0], position[1], position[2]);
        for (offset in [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]])
        {
          final start:Array<Float> = [for (i in 0...3) position[i] + (right[i] * offset[0] + up[i] * offset[1]) * length * 0.3];
          view.line(canvas, start[0], start[1], start[2], start[0] + ahead[0] * length * 2, start[1] + ahead[1] * length * 2,
            start[2] + ahead[2] * length * 2, 1.5, line);
        }
    }
  }

  function drawRing(center:Array<Float>, a:Array<Float>, b:Array<Float>, radius:Float, color:FlxColor):Void
  {
    final segments:Int = 40;
    var last:Array<Float> = [for (i in 0...3) center[i] + a[i] * radius];
    for (index in 1...segments + 1)
    {
      final angle:Float = index / segments * Math.PI * 2;
      final next:Array<Float> = [for (i in 0...3) center[i] + (a[i] * Math.cos(angle) + b[i] * Math.sin(angle)) * radius];
      view.line(canvas, last[0], last[1], last[2], next[0], next[1], next[2], 1.5, color);
      last = next;
    }
  }

  function drawStartCamera():Void
  {
    final settings:Dynamic = Scene3DData.child(editor.data, 'camera');
    final position:Array<Float> = Scene3DData.vector(settings, 'position', 0);
    final chosen:Bool = editor.selection.contains(Scene3DEditorState.CAMERA_ID);
    final color:FlxColor = chosen ? SELECTED_COLOR : 0xCC8FB4FF;
    final distance:Float = view.depthOf(position[0], position[1], position[2]);
    if (distance < view.near * 4) return;
    CameraShape.draw(canvas, view, position, axesOf(Scene3DEditorState.CAMERA_ID), Scene3DData.float(settings, 'fov', 70), 16 / 9,
      Math.max(0.4, Math.min(2.5, distance * 0.14)), chosen ? 2 : 1.5, color);
    if (view.project(position[0], position[1], position[2])) drawIcon(CAMERA, 0xFF8FB4FF, chosen, hovered == Scene3DEditorState.CAMERA_ID, true);
  }

  inline function ballX():Float return view.x + view.width - BALL_RADIUS - 24;

  inline function ballY():Float return view.y + BALL_RADIUS + 24;

  /**
   * Which end of the orientation ball is under a point: X, Y, Z and then their opposites, or `-1`.
   */
  function ballAt(x:Float, y:Float):Int
  {
    final dx:Float = x - ballX();
    final dy:Float = y - ballY();
    if (dx * dx + dy * dy > (BALL_RADIUS + 14) * (BALL_RADIUS + 14)) return -1;
    var best:Int = -1;
    var bestDepth:Float = Math.POSITIVE_INFINITY;
    for (side in 0...6)
    {
      final axis:Int = side % 3;
      final sign:Float = side < 3 ? 1 : -1;
      final ox:Float = dx - view.right[axis] * sign * BALL_RADIUS;
      final oy:Float = dy + view.up[axis] * sign * BALL_RADIUS;
      final depth:Float = view.forward[axis] * sign;
      if (ox * ox + oy * oy > 13 * 13 || depth >= bestDepth) continue;
      best = side;
      bestDepth = depth;
    }
    return best;
  }

  function drawBall():Void
  {
    final cx:Float = ballX();
    final cy:Float = ballY();
    canvas.disc(cx, cy, BALL_RADIUS + 14, 0x5514161A);
    final order:Array<Int> = [0, 1, 2, 3, 4, 5];
    final depthOf = (side:Int) -> view.forward[side % 3] * (side < 3 ? 1 : -1);
    order.sort((a, b) -> depthOf(a) > depthOf(b) ? -1 : 1);
    for (side in order)
    {
      final axis:Int = side % 3;
      final sign:Float = side < 3 ? 1 : -1;
      final x:Float = cx + view.right[axis] * sign * BALL_RADIUS;
      final y:Float = cy - view.up[axis] * sign * BALL_RADIUS;
      final color:FlxColor = TransformGizmo.AXIS_COLORS[axis];
      if (side < 3)
      {
        canvas.line(cx, cy, x, y, 2.5, color);
        canvas.disc(x, y, 10, color);
        labels[axis].setPosition(x - 10, y - labels[axis].height / 2);
        labels[axis].alpha = depthOf(side) > 0.5 ? 0.6 : 1;
      }
      else
      {
        canvas.disc(x, y, 7, color);
        canvas.disc(x, y, 5.2, 0xFF1E2128);
      }
    }
  }

}
#end
