package funkin.ui.debug;

import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxFrame;
import flixel.graphics.frames.FlxImageFrame;
import flixel.math.FlxMatrix;
import flixel.math.FlxRect;
import flixel.util.FlxColor;
import openfl.display.BitmapData;
import openfl.display.Shape;
import openfl.geom.ColorTransform;

enum abstract EditorIcon(Int) to Int
{
  var SUN;
  var BULB;
  var SPOT;
  var CAMERA;
  var EMPTY;
  var KEY;
}

/**
 * Draws lines, shapes and icons over an editor view, drawn by the GPU in one batch.
 * Everything drawn stays until `begin` is called, which is meant to happen once per frame.
 */
class EditorCanvas extends FlxObject
{
  static inline final CELL:Int = 64;
  static inline final ICONS:Int = 6;
  static inline final SHAPES:Int = 4;
  static inline final FIELDS:Int = 8;
  static inline final GRAPHIC_KEY:String = 'multislice-editor-canvas';

  static inline final LINE:Int = 0;
  static inline final SOLID:Int = 1;
  static inline final DISC:Int = 2;
  static inline final TRIANGLE:Int = 3;

  final frames:Array<FlxFrame> = [];
  final graphic:FlxGraphic;
  final commands:Array<Float> = [];
  final matrix:FlxMatrix = new FlxMatrix();
  final colors:Map<Int, ColorTransform> = [];

  var count:Int = 0;

  public function new()
  {
    super();
    scrollFactor.set();
    graphic = FlxG.bitmap.get(GRAPHIC_KEY) ?? FlxGraphic.fromBitmapData(paint(), false, GRAPHIC_KEY);
    graphic.persist = true;
    for (index in 0...SHAPES + ICONS)
    {
      final inset:Int = index == SOLID ? 8 : 0;
      final area:FlxRect = FlxRect.get(index * CELL + inset, inset, CELL - inset * 2, CELL - inset * 2);
      frames.push(FlxImageFrame.fromGraphic(graphic, area).frame);
    }
  }

  static function paint():BitmapData
  {
    final result:BitmapData = new BitmapData(CELL * (SHAPES + ICONS), CELL, true, 0);
    final area = new openfl.geom.Rectangle(0, 0, CELL, 1);
    for (y in 0...CELL)
    {
      final edge:Float = Math.min(y + 0.5, CELL - y - 0.5) / (CELL / 7);
      final alpha:Int = Std.int(255 * Math.max(0, Math.min(1, edge)));
      area.y = y;
      result.fillRect(area, (alpha << 24) | 0xFFFFFF);
    }
    final shape:Shape = new Shape();
    final g = shape.graphics;
    g.beginFill(0xFFFFFF);
    g.drawRect(SOLID * CELL + 4, 4, CELL - 8, CELL - 8);
    g.drawCircle(DISC * CELL + CELL / 2, CELL / 2, CELL / 2 - 2);
    final x:Float = TRIANGLE * CELL;
    g.moveTo(x + 2, 4);
    g.lineTo(x + CELL - 2, CELL / 2);
    g.lineTo(x + 2, CELL - 4);
    g.lineTo(x + 2, 4);
    g.endFill();
    for (icon in 0...ICONS) paintIcon(g, icon, (SHAPES + icon) * CELL);
    result.draw(shape, null, null, null, null, true);
    return result;
  }

  static function paintIcon(g:openfl.display.Graphics, icon:Int, x:Float):Void
  {
    final cx:Float = x + CELL / 2;
    final cy:Float = CELL / 2;
    switch (icon)
    {
      case 0:
        g.beginFill(0xFFFFFF);
        g.drawCircle(cx, cy, 11);
        g.endFill();
        g.lineStyle(5, 0xFFFFFF);
        for (ray in 0...8)
        {
          final angle:Float = ray * Math.PI / 4;
          g.moveTo(cx + Math.cos(angle) * 18, cy + Math.sin(angle) * 18);
          g.lineTo(cx + Math.cos(angle) * 26, cy + Math.sin(angle) * 26);
        }
        g.lineStyle();
      case 1:
        g.lineStyle(5, 0xFFFFFF);
        g.drawCircle(cx, cy - 6, 15);
        g.lineStyle();
        g.beginFill(0xFFFFFF);
        g.drawRect(cx - 8, cy + 12, 16, 5);
        g.drawRect(cx - 5, cy + 19, 10, 5);
        g.endFill();
      case 2:
        g.beginFill(0xFFFFFF);
        g.moveTo(cx - 8, cy - 24);
        g.lineTo(cx + 8, cy - 24);
        g.lineTo(cx + 14, cy - 6);
        g.lineTo(cx - 14, cy - 6);
        g.lineTo(cx - 8, cy - 24);
        g.endFill();
        g.lineStyle(4, 0xFFFFFF);
        g.moveTo(cx - 14, cy);
        g.lineTo(cx - 24, cy + 24);
        g.moveTo(cx, cy);
        g.lineTo(cx, cy + 24);
        g.moveTo(cx + 14, cy);
        g.lineTo(cx + 24, cy + 24);
        g.lineStyle();
      case 3:
        g.beginFill(0xFFFFFF);
        g.drawRoundRect(cx - 25, cy - 14, 34, 28, 8);
        g.moveTo(cx + 12, cy - 3);
        g.lineTo(cx + 26, cy - 13);
        g.lineTo(cx + 26, cy + 13);
        g.lineTo(cx + 12, cy + 3);
        g.lineTo(cx + 12, cy - 3);
        g.endFill();
      case 4:
        g.lineStyle(5, 0xFFFFFF);
        for (turn in 0...3)
        {
          final angle:Float = turn * Math.PI / 3 + Math.PI / 2;
          g.moveTo(cx - Math.cos(angle) * 22, cy - Math.sin(angle) * 22);
          g.lineTo(cx + Math.cos(angle) * 22, cy + Math.sin(angle) * 22);
        }
        g.lineStyle();
      default:
        g.beginFill(0xFFFFFF);
        g.moveTo(cx, cy - 22);
        g.lineTo(cx + 22, cy);
        g.lineTo(cx, cy + 22);
        g.lineTo(cx - 22, cy);
        g.lineTo(cx, cy - 22);
        g.endFill();
    }
  }

  /**
   * Forgets what was drawn before.
   */
  public function begin():Void
  {
    count = 0;
  }

  public function line(x1:Float, y1:Float, x2:Float, y2:Float, thickness:Float, color:FlxColor):Void
  {
    final dx:Float = x2 - x1;
    final dy:Float = y2 - y1;
    final length:Float = Math.sqrt(dx * dx + dy * dy);
    if (length < 0.01 || !Math.isFinite(length)) return;
    final height:Float = thickness + 1.5;
    final cos:Float = dx / length;
    final sin:Float = dy / length;
    final scaleY:Float = height / CELL;
    push(LINE, dx / CELL, dy / CELL, -sin * scaleY, cos * scaleY, x1 + sin * height / 2, y1 - cos * height / 2, color);
  }

  public function dashed(x1:Float, y1:Float, x2:Float, y2:Float, thickness:Float, color:FlxColor, dash:Float = 6):Void
  {
    final dx:Float = x2 - x1;
    final dy:Float = y2 - y1;
    final length:Float = Math.sqrt(dx * dx + dy * dy);
    if (length < 0.01 || !Math.isFinite(length)) return;
    final pieces:Int = Std.int(Math.min(80, Math.ceil(length / (dash * 2))));
    for (piece in 0...pieces)
    {
      final from:Float = piece / pieces;
      final to:Float = (piece + 0.5) / pieces;
      line(x1 + dx * from, y1 + dy * from, x1 + dx * to, y1 + dy * to, thickness, color);
    }
  }

  public function rect(x:Float, y:Float, width:Float, height:Float, color:FlxColor):Void
  {
    quad(x, y, x + width, y, x, y + height, color);
  }

  public function frame(x:Float, y:Float, width:Float, height:Float, thickness:Float, color:FlxColor):Void
  {
    line(x, y, x + width, y, thickness, color);
    line(x + width, y, x + width, y + height, thickness, color);
    line(x + width, y + height, x, y + height, thickness, color);
    line(x, y + height, x, y, thickness, color);
  }

  /**
   * Fills the parallelogram of a corner and the two next to it.
   */
  public function quad(x:Float, y:Float, x1:Float, y1:Float, x2:Float, y2:Float, color:FlxColor):Void
  {
    final size:Float = CELL - 16;
    push(SOLID, (x1 - x) / size, (y1 - y) / size, (x2 - x) / size, (y2 - y) / size, x, y, color);
  }

  public function disc(x:Float, y:Float, radius:Float, color:FlxColor):Void
  {
    final scale:Float = radius * 2 / (CELL - 4);
    push(DISC, scale, 0, 0, scale, x - CELL * scale / 2, y - CELL * scale / 2, color);
  }

  public function circle(x:Float, y:Float, radius:Float, thickness:Float, color:FlxColor, segments:Int = 40):Void
  {
    var lastX:Float = x + radius;
    var lastY:Float = y;
    for (index in 1...segments + 1)
    {
      final angle:Float = index / segments * Math.PI * 2;
      final nextX:Float = x + Math.cos(angle) * radius;
      final nextY:Float = y + Math.sin(angle) * radius;
      line(lastX, lastY, nextX, nextY, thickness, color);
      lastX = nextX;
      lastY = nextY;
    }
  }

  /**
   * An arrow head whose tip is at a point.
   */
  public function arrow(tipX:Float, tipY:Float, angle:Float, size:Float, color:FlxColor):Void
  {
    final cos:Float = Math.cos(angle) * size / CELL;
    final sin:Float = Math.sin(angle) * size / CELL;
    push(TRIANGLE, cos, sin, -sin, cos, tipX - cos * CELL + sin * CELL / 2, tipY - sin * CELL - cos * CELL / 2, color);
  }

  public function icon(icon:EditorIcon, x:Float, y:Float, size:Float, color:FlxColor):Void
  {
    final scale:Float = size / CELL;
    push(SHAPES + (icon : Int), scale, 0, 0, scale, x - size / 2, y - size / 2, color);
  }

  function push(kind:Int, a:Float, b:Float, c:Float, d:Float, tx:Float, ty:Float, color:FlxColor):Void
  {
    if (!Math.isFinite(a + b + c + d + tx + ty)) return;
    final at:Int = count * FIELDS;
    commands[at] = kind;
    commands[at + 1] = a;
    commands[at + 2] = b;
    commands[at + 3] = c;
    commands[at + 4] = d;
    commands[at + 5] = tx;
    commands[at + 6] = ty;
    commands[at + 7] = (color : Int);
    count++;
  }

  function transformOf(color:Int):ColorTransform
  {
    var result:Null<ColorTransform> = colors.get(color);
    if (result == null)
    {
      final value:FlxColor = color;
      result = new ColorTransform(value.redFloat, value.greenFloat, value.blueFloat, value.alphaFloat);
      colors.set(color, result);
    }
    return result;
  }

  override public function draw():Void
  {
    if (count == 0) return;
    for (camera in getCamerasLegacy())
    {
      if (!camera.visible || !camera.exists) continue;
      for (index in 0...count)
      {
        final at:Int = index * FIELDS;
        matrix.setTo(commands[at + 1], commands[at + 2], commands[at + 3], commands[at + 4], commands[at + 5] + x, commands[at + 6] + y);
        camera.drawPixels(frames[Std.int(commands[at])], null, matrix, transformOf(Std.int(commands[at + 7])), null, true);
      }
    }
  }

  override public function destroy():Void
  {
    super.destroy();
    count = 0;
    colors.clear();
  }
}
