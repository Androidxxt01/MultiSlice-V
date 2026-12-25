package funkin.ui.chess;

#if FEATURE_FOXLITE
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.group.FlxGroup;
import flixel.math.FlxPoint;
import flixel.tweens.FlxEase;
import flixel.util.FlxColor;
import foxlite.FoxCamera;
import foxlite.FoxModel;
import foxlite.FoxObject;
import foxlite.FoxScene;
import foxlite.extras.FoxOrbitControls;
import foxlite.extras.FoxPicker;
import foxlite.lights.FoxDirectionalLight;
import foxlite.material.FoxMaterial;
import foxlite.math.FoxRay;
import foxlite.mesh.FoxMesh;
import foxlite.mesh.FoxMeshData;
import funkin.chess.ChessBoard;
import funkin.chess.ChessMove;
import openfl.geom.Vector3D;

class ChessBoard3D extends FlxGroup
{
  public static final LIGHT_SQUARE:FlxColor = 0xFFA7A9BE;

  public static final DARK_SQUARE:FlxColor = 0xFF5A5C6C;

  public static final FRAME:FlxColor = 0xFF33343D;

  public static final WHITE_PIECE:FlxColor = 0xFFD3D6E6;

  public static final BLACK_PIECE:FlxColor = 0xFF4A4C57;

  public static final SELECT:FlxColor = 0xFF88CBDC;

  public static final LAST:FlxColor = 0xFF238199;

  public static final DANGER:FlxColor = 0xFFE0455F;

  static final OUTLINE:Float = 0.028;

  static final LIFT:Float = 0.22;

  public final scene:FoxScene;

  public final view:FoxCamera;

  public final controls:FoxOrbitControls;

  public var busy(get, never):Bool;

  public var animationSpeed:Float = 1;

  public var shadows(get, set):Bool;

  final picker:FoxPicker;

  final light:FoxDirectionalLight;

  final models:Array<Null<ChessPieceModel>> = [for (_ in 0...64) null];

  final shapes:Map<Int, Array<FoxMesh>> = new Map();

  final fills:Array<FoxMaterial>;

  final outlineMaterial:FoxMaterial;

  final owned:Array<FoxMesh> = [];

  final animations:Array<ChessAnimation> = [];

  final tileMarks:Array<FoxModel> = [];

  final dotMarks:Array<FoxModel> = [];

  final ringMarks:Array<FoxModel> = [];

  var tileMesh:FoxMesh;

  var dotMesh:FoxMesh;

  var ringMesh:FoxMesh;

  final markMaterials:Map<Int, FoxMaterial> = new Map();

  final ray:FoxRay = new FoxRay();

  final point:FlxPoint = FlxPoint.get();

  final floor:Vector3D = new Vector3D();

  final up:Vector3D = new Vector3D(0, 1, 0);

  var selected:Int = -1;

  var targets:Array<Int> = [];

  var lastFrom:Int = -1;

  var lastTo:Int = -1;

  var checked:Int = -1;

  var cursor:Int = -1;

  var held:Int = -1;

  var time:Float = 0;

  public function new(width:Int, height:Int, renderScale:Float = 1, ?viewCamera:FlxCamera, detail:Int = 28)
  {
    super();
    final scale:Float = Math.max(0.25, renderScale);
    scene = new FoxScene(Math.round(width * scale), Math.round(height * scale));
    scene.antialiasing = true;
    scene.setGraphicSize(width, height);
    scene.updateHitbox();
    scene.scrollFactor.set();
    scene.environment.ambientLight = 0xFF999BA8;

    view = new FoxCamera(0, 0, 0, 0x00000000);
    view.fov = 32;
    view.near = 1;
    view.far = 60;
    scene.foxCameras.push(view);

    light = new FoxDirectionalLight(0, 0, 0, 0xFFFFFFFF, 0.62, true, 14);
    light.setAngle(-58, 28, 0);
    light.shadowBlur = 1.2;
    scene.add(light);

    controls = new FoxOrbitControls(view, 15.5, 0, -52);
    controls.target.setTo(0, 0.2, 0.5);
    controls.minPitch = -88;
    controls.maxPitch = -18;
    controls.minDistance = 8;
    controls.maxDistance = 22;
    if (viewCamera != null) controls.viewCamera = viewCamera;
    controls.snap();

    picker = new FoxPicker(scene, view);
    if (viewCamera != null) picker.viewCamera = viewCamera;

    outlineMaterial = FoxMaterial.createOutline(0xFF000000);
    fills = [FoxMaterial.createToon(WHITE_PIECE, 3, ['NO_SPECULAR']), FoxMaterial.createToon(BLACK_PIECE, 3, ['NO_SPECULAR'])];

    for (type in ChessBoard.PAWN...ChessBoard.KING + 1) buildShape(type, detail);
    buildBoard();

    tileMesh = keep(FoxMeshData.roundedBox(0.94, 0.02, 0.94, 0.009, 1).toMesh(null, false));
    dotMesh = keep(FoxMeshData.lathe([[0, 0], [0.16, 0], [0.16, 0.02], [0, 0.02]], 24).toMesh(null, false));
    ringMesh = keep(FoxMeshData.lathe([[0.4, 0], [0.47, 0], [0.47, 0.02], [0.4, 0.02], [0.4, 0]], 32).toMesh(null, false));

    add(scene);
    add(controls);
  }

  inline function get_busy():Bool
  {
    return animations.length > 0;
  }

  inline function get_shadows():Bool
  {
    return light.shadow;
  }

  inline function set_shadows(value:Bool):Bool
  {
    return light.shadow = value;
  }

  function keep(mesh:FoxMesh):FoxMesh
  {
    owned.push(mesh);
    return mesh;
  }

  function buildShape(type:Int, detail:Int):Void
  {
    final data:FoxMeshData = ChessPieces.build(type, detail);
    final outline:FoxMesh = keep(data.outline(OUTLINE).toMesh(outlineMaterial, false));
    final fill:FoxMesh = keep(data.toMesh(fills[0]));
    final details:Null<FoxMeshData> = ChessPieces.details(type);
    final ink:Null<FoxMesh> = details == null ? null : keep(details.toMesh(flat(0xFF000000), false));
    for (color in 0...2)
    {
      final body:FoxMesh = fill.copy();
      body.material = fills[color];
      final meshes:Array<FoxMesh> = [body, outline.copy()];
      if (ink != null) meshes.push(ink.copy());
      shapes.set(type | (color << 3), meshes);
    }
  }

  function flat(color:FlxColor):FoxMaterial
  {
    var material:Null<FoxMaterial> = markMaterials.get(color);
    if (material == null)
    {
      material = FoxMaterial.createMinimal(['SOLID']);
      material.setColor(color);
      markMaterials.set(color, material);
    }
    return material;
  }

  function buildBoard():Void
  {
    final colors:Array<FlxColor> = [DARK_SQUARE, LIGHT_SQUARE];
    for (shade in 0...2)
    {
      final data:FoxMeshData = new FoxMeshData();
      final tile:FoxMeshData = FoxMeshData.roundedBox(0.985, 0.16, 0.985, 0.03, 1).translate(0, -0.08, 0);
      for (square in 0...64)
      {
        if (ChessBoard.isLight(square) != (shade == 1)) continue;
        data.append(tile.copy().translate(squareX(square), 0, squareZ(square)));
      }
      final model:FoxModel = new FoxModel();
      model.castShadows = false;
      model.addMesh(keep(data.toMesh(FoxMaterial.createToon(colors[shade], 3, ['NO_SPECULAR']), false)));
      scene.add(model);
    }
    final frame:FoxMeshData = FoxMeshData.roundedBox(9.1, 0.5, 9.1, 0.18, 3).translate(0, -0.3, 0);
    final model:FoxModel = new FoxModel();
    model.castShadows = false;
    model.addMesh(keep(frame.toMesh(FoxMaterial.createToon(FRAME, 3, ['NO_SPECULAR']), false)));
    model.addMesh(keep(frame.outline(0.07).toMesh(outlineMaterial, false)));
    scene.add(model);
  }

  public function addLabels(font:String):Void
  {
    final text:flixel.text.FlxText = new flixel.text.FlxText(0, 0, 0, 'a', 32);
    text.font = font;
    text.color = 0xFF9FA3B9;
    for (i in 0...8)
    {
      for (row in [true, false])
      {
        text.text = row ? String.fromCharCode('1'.code + i) : String.fromCharCode('a'.code + i);
        text.drawFrame(true);
        final texture:foxlite.texture.FoxTexture = foxlite.texture.FoxTexture.fromBitmapData(text.pixels.clone(), true);
        final material:FoxMaterial = FoxMaterial.createMinimal(null, ['bitmap' => texture]);
        material.blendMode = foxlite.material.FoxBlendMode.MIX;
        material.depthWrite = false;
        final ratio:Float = text.pixels.width / text.pixels.height;
        final sheet:FoxMeshData = new FoxMeshData();
        for (corner in 0...4)
        {
          final u:Int = corner & 1;
          final v:Int = corner >> 1;
          sheet.vertex((u - 0.5) * 0.36 * ratio, 0, (v - 0.5) * 0.36, 0, 1, 0, u, v);
        }
        sheet.triangle(0, 2, 1);
        sheet.triangle(1, 2, 3);
        final mesh:FoxMesh = keep(sheet.toMesh(material, false));
        for (side in [1.0, -1.0])
        {
          final label:FoxModel = new FoxModel();
          label.castShadows = false;
          label.addMesh(mesh.copy());
          final along:Float = i - 3.5;
          if (row) label.setPosition(-4.27 * side, -0.03, -along);
          else
            label.setPosition(along, -0.03, 4.27 * side);
          label.setAngle(0, side > 0 ? 0 : 180, 0);
          scene.add(label);
        }
      }
    }
    text.destroy();
  }

  public static inline function squareX(square:Int):Float
  {
    return (square & 7) - 3.5;
  }

  public static inline function squareZ(square:Int):Float
  {
    return 3.5 - (square >> 3);
  }

  function spawn(piece:Int, square:Int):ChessPieceModel
  {
    final model:ChessPieceModel = new ChessPieceModel(piece);
    for (mesh in shapes.get(piece) ?? []) model.addMesh(mesh);
    model.setPosition(squareX(square), 0, squareZ(square));
    var yaw:Float = ChessBoard.colorOf(piece) == ChessBoard.WHITE ? 0 : 180;
    if (ChessBoard.typeOf(piece) == ChessBoard.KNIGHT) yaw += (square & 7) < 4 ? -38 : 38;
    model.setAngle(0, yaw, 0);
    scene.add(model);
    return model;
  }

  function discard(model:ChessPieceModel):Void
  {
    scene.remove(model);
    model.destroy();
  }

  function animate(seconds:Float, delay:Float, ease:Float->Float, apply:Float->Void, done:Void->Void):Void
  {
    animations.push({
      time: -delay,
      seconds: seconds,
      ease: ease,
      apply: apply,
      done: done
    });
  }

  public function finishAnimations():Void
  {
    while (animations.length > 0) finish(animations[0]);
  }

  function finish(animation:ChessAnimation):Void
  {
    animations.remove(animation);
    animation.apply(1);
    animation.done();
  }

  function updateAnimations(elapsed:Float):Void
  {
    for (animation in animations.copy())
    {
      animation.time += elapsed * animationSpeed;
      if (animation.time >= animation.seconds) finish(animation);
      else if (animation.time > 0) animation.apply(animation.ease(animation.time / animation.seconds));
    }
  }

  function glide(model:ChessPieceModel, square:Int, hop:Float, seconds:Float, ?done:Void->Void):Void
  {
    final fromX:Float = model.x;
    final fromY:Float = model.y;
    final fromZ:Float = model.z;
    final toX:Float = squareX(square);
    final toZ:Float = squareZ(square);
    animate(seconds, 0, FlxEase.sineInOut, t -> {
      model.setPosition(fromX + (toX - fromX) * t, fromY * (1 - t) + Math.sin(t * Math.PI) * hop, fromZ + (toZ - fromZ) * t);
    }, () -> {
      model.setPosition(toX, 0, toZ);
      if (done != null) done();
    });
  }

  function vanish(model:ChessPieceModel, delay:Float):Void
  {
    final x:Float = model.x;
    final z:Float = model.z;
    final spin:Float = Math.random() < 0.5 ? -1 : 1;
    animate(0.42, delay, FlxEase.quadOut, t -> {
      model.setPosition(x + spin * t * 0.5, Math.sin(t * Math.PI * 0.75) * 1.3, z);
      model.setAngle(0, spin * 200 * t, spin * 80 * t);
      final size:Float = Math.max(0.001, 1 - t * t * t);
      model.setScale(size, size, size);
    }, () -> discard(model));
  }

  function appear(model:ChessPieceModel, delay:Float):Void
  {
    model.setScale(0.001, 0.001, 0.001);
    animate(0.3, delay, FlxEase.backOut, t -> {
      final size:Float = Math.max(0.001, t);
      model.setScale(size, size, size);
    }, () -> model.setScale(1, 1, 1));
  }

  public function sync(board:ChessBoard, animated:Bool = false, ?move:ChessMove):Void
  {
    finishAnimations();
    held = -1;
    final wanted:Array<Int> = board.squares;
    final loose:Array<Int> = [];
    final missing:Array<Int> = [];
    for (square in 0...64)
    {
      final model:Null<ChessPieceModel> = models[square];
      final piece:Int = model == null ? ChessBoard.EMPTY : model.piece;
      if (piece == wanted[square]) continue;
      if (piece != ChessBoard.EMPTY) loose.push(square);
      if (wanted[square] != ChessBoard.EMPTY) missing.push(square);
    }
    final taken:Array<ChessPieceModel> = [];
    final plan:Array<{model:ChessPieceModel, square:Int, from:Int}> = [];
    final fresh:Array<Int> = [];
    for (square in missing)
    {
      var best:Int = -1;
      for (from in loose)
      {
        final model:Null<ChessPieceModel> = models[from];
        if (model == null || model.piece != wanted[square]) continue;
        if (best < 0 || gap(from, square) < gap(best, square)) best = from;
      }
      if (best < 0)
      {
        fresh.push(square);
        continue;
      }
      loose.remove(best);
      final model:Null<ChessPieceModel> = models[best];
      if (model != null) plan.push({model: model, square: square, from: best});
    }
    for (square in loose)
    {
      final model:Null<ChessPieceModel> = models[square];
      if (model != null) taken.push(model);
    }
    for (entry in plan) models[entry.from] = null;
    for (square in loose) models[square] = null;
    for (entry in plan) models[entry.square] = entry.model;

    final seconds:Float = 0.34;
    for (entry in plan)
    {
      if (!animated)
      {
        entry.model.setPosition(squareX(entry.square), 0, squareZ(entry.square));
        continue;
      }
      final knight:Bool = ChessBoard.typeOf(entry.model.piece) == ChessBoard.KNIGHT;
      final castled:Bool = move != null && move.isCastle && ChessBoard.typeOf(entry.model.piece) == ChessBoard.ROOK;
      glide(entry.model, entry.square, knight || castled ? 1.1 : 0.28, seconds + (knight ? 0.08 : 0));
    }
    for (model in taken)
    {
      if (!animated)
      {
        discard(model);
        continue;
      }
      final promoted:Bool = move != null && move.promotion != 0 && ChessBoard.typeOf(model.piece) == ChessBoard.PAWN && squareX(move.from) == model.x
        && squareZ(move.from) == model.z;
      if (promoted) glide(model, move.to, 0.28, seconds, () -> discard(model));
      else
        vanish(model, plan.length > 0 || (move != null && move.promotion != 0) ? seconds * 0.6 : 0);
    }
    for (square in fresh)
    {
      final model:ChessPieceModel = spawn(wanted[square], square);
      models[square] = model;
      if (animated) appear(model, move != null && move.promotion != 0 ? seconds : 0);
    }
  }

  static inline function gap(a:Int, b:Int):Int
  {
    final x:Int = (a & 7) - (b & 7);
    final y:Int = (a >> 3) - (b >> 3);
    return x * x + y * y;
  }

  public function lookFrom(color:Int, snap:Bool = false):Void
  {
    controls.turnTo(color == ChessBoard.WHITE ? 0 : 180, -52, homeDistance());
    controls.target.setTo(0, 0.2, color == ChessBoard.WHITE ? 0.5 : -0.5);
    light.setAngle(-58, color == ChessBoard.WHITE ? 28 : 208, 0);
    if (snap) controls.snap();
  }

  public function showOff():Void
  {
    controls.turnTo(controls.yaw, -46, homeDistance() * 1.18);
    controls.target.setTo(0, 0.1, 0);
  }

  public function homeDistance():Float
  {
    final aspect:Float = scene.__height <= 0 ? 1 : scene.__width / scene.__height;
    return aspect >= 1.2 ? 15.5 : 15.5 * 1.2 / aspect;
  }

  public function squareAt(gameX:Float, gameY:Float, pieces:Bool = true):Int
  {
    if (picker.rayAt(gameX, gameY, ray) == null) return -1;
    if (pieces)
    {
      var best:Int = -1;
      var near:Float = Math.POSITIVE_INFINITY;
      for (square in 0...64)
      {
        final model:Null<ChessPieceModel> = models[square];
        if (model == null) continue;
        final distance:Float = model.raycastMeshes(ray, -1);
        if (distance < 0 || distance >= near) continue;
        near = distance;
        best = square;
      }
      if (best >= 0) return best;
    }
    final distance:Float = ray.intersectPlane(floor, up);
    if (distance < 0) return -1;
    final hit:Vector3D = ray.at(distance);
    final file:Int = Math.floor(hit.x + 4);
    final rank:Int = Math.floor(4 - hit.z);
    return file < 0 || rank < 0 || file > 7 || rank > 7 ? -1 : rank * 8 + file;
  }

  public function screenOf(square:Int, height:Float = 0):FlxPoint
  {
    final result:FlxPoint = view.getFlixelScreenPoint(new Vector3D(squareX(square), height, squareZ(square)), scene.width, scene.height);
    return result.add(scene.x, scene.y);
  }

  public function drag(square:Int, gameX:Float, gameY:Float):Void
  {
    final model:Null<ChessPieceModel> = square < 0 ? null : models[square];
    if (model == null || busy) return;
    if (held != square) release();
    held = square;
    if (picker.rayAt(gameX, gameY, ray) == null) return;
    floor.y = 0.45;
    final distance:Float = ray.intersectPlane(floor, up);
    floor.y = 0;
    if (distance < 0) return;
    final hit:Vector3D = ray.at(distance);
    model.setPosition(Math.max(-4.4, Math.min(4.4, hit.x)), 0.45, Math.max(-4.4, Math.min(4.4, hit.z)));
  }

  public function release():Void
  {
    if (held < 0) return;
    final model:Null<ChessPieceModel> = models[held];
    if (model != null) model.setPosition(squareX(held), model.y, squareZ(held));
    held = -1;
  }

  public function select(square:Int, ?moves:Array<Int>):Void
  {
    selected = square;
    targets = moves ?? [];
    refreshMarks();
  }

  public function showLast(from:Int, to:Int):Void
  {
    lastFrom = from;
    lastTo = to;
    refreshMarks();
  }

  public function showCheck(square:Int):Void
  {
    if (checked == square) return;
    checked = square;
    refreshMarks();
  }

  public function showCursor(square:Int):Void
  {
    if (cursor == square) return;
    cursor = square;
    refreshMarks();
  }

  function mark(pool:Array<FoxModel>, index:Int, mesh:FoxMesh, square:Int, color:FlxColor, height:Float):Int
  {
    var model:Null<FoxModel> = pool[index];
    if (model == null)
    {
      final created:FoxModel = new FoxModel();
      created.castShadows = false;
      created.addMesh(mesh.copy());
      scene.add(created);
      pool.push(created);
      model = created;
    }
    model.meshes[0].material = flat(color);
    model.setPosition(squareX(square), height, squareZ(square));
    model.visible = true;
    return index + 1;
  }

  function refreshMarks():Void
  {
    var tiles:Int = 0;
    var dots:Int = 0;
    var rings:Int = 0;
    for (square in [lastFrom, lastTo]) if (square >= 0 && square != selected && square != checked) tiles = mark(tileMarks, tiles, tileMesh, square, LAST, 0);
    if (checked >= 0 && checked != selected) tiles = mark(tileMarks, tiles, tileMesh, checked, DANGER, 0);
    if (selected >= 0) tiles = mark(tileMarks, tiles, tileMesh, selected, SELECT, 0);
    for (square in targets)
    {
      if (models[square] == null) dots = mark(dotMarks, dots, dotMesh, square, SELECT, 0.01);
      else
        rings = mark(ringMarks, rings, ringMesh, square, DANGER, 0.012);
    }
    if (cursor >= 0) rings = mark(ringMarks, rings, ringMesh, cursor, 0xFFFFFFFF, 0.02);
    for (i in tiles...tileMarks.length) tileMarks[i].visible = false;
    for (i in dots...dotMarks.length) dotMarks[i].visible = false;
    for (i in rings...ringMarks.length) ringMarks[i].visible = false;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    time += elapsed;
    updateAnimations(elapsed);
    if (busy) return;
    final ease:Float = 1 - Math.exp(-elapsed * 16);
    for (square in 0...64)
    {
      final model:Null<ChessPieceModel> = models[square];
      if (model == null || square == held) continue;
      final goal:Float = square == selected ? LIFT + Math.sin(time * 4) * 0.03 : 0;
      if (model.y == goal) continue;
      final next:Float = model.y + (goal - model.y) * ease;
      model.setPosition(squareX(square), Math.abs(next - goal) < 0.002 ? goal : next, squareZ(square));
    }
  }

  override public function destroy():Void
  {
    animations.resize(0);
    picker.destroy();
    super.destroy();
    for (mesh in owned) mesh.destroy();
    owned.resize(0);
    point.put();
  }
}

typedef ChessAnimation =
{
  var time:Float;
  var seconds:Float;
  var ease:Float->Float;
  var apply:Float->Void;
  var done:Void->Void;
}

class ChessPieceModel extends FoxModel
{
  public final piece:Int;

  public function new(piece:Int)
  {
    super();
    this.piece = piece;
  }
}
#end
