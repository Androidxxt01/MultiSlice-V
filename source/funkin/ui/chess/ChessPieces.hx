package funkin.ui.chess;

import flixel.util.FlxColor;
import funkin.chess.ChessBoard;

class ChessPieces
{
  public static final HEIGHTS:Array<Float> = [0, 0.96, 1.22, 1.32, 1.02, 1.5, 1.66];

  public static function base(neckRadius:Float, neckHeight:Float, width:Float = 0.35):Array<Array<Float>>
  {
    final points:Array<Array<Float>> = [[0, 0], [width - 0.03, 0], [width, 0.04], [width, 0.13]];
    for (point in curve([width, 0.13], [width - 0.02, 0.24], [neckRadius + 0.1, 0.27], 4)) points.push(point);
    for (point in curve([neckRadius + 0.1, 0.27], [neckRadius, 0.32], [neckRadius, neckHeight], 5)) points.push(point);
    return points;
  }

  public static function curve(from:Array<Float>, control:Array<Float>, to:Array<Float>, steps:Int):Array<Array<Float>>
  {
    return [
      for (i in 1...steps + 1)
      {
        final t:Float = i / steps;
        final a:Float = (1 - t) * (1 - t);
        final b:Float = 2 * (1 - t) * t;
        final c:Float = t * t;
        [from[0] * a + control[0] * b + to[0] * c, from[1] * a + control[1] * b + to[1] * c];
      }
    ];
  }

  static function ball(points:Array<Array<Float>>, y:Float, radius:Float, fromRadius:Float, steps:Int = 9):Void
  {
    final start:Float = -Math.acos(Math.min(1, fromRadius / radius));
    for (i in 0...steps + 1)
    {
      final angle:Float = start + (Math.PI / 2 - start) * i / steps;
      points.push([i == steps ? 0 : radius * Math.cos(angle), y + radius * Math.sin(angle)]);
    }
  }

  static function collar(points:Array<Array<Float>>, y:Float, radius:Float, after:Float):Void
  {
    points.push([radius - 0.03, y]);
    points.push([radius, y + 0.03]);
    points.push([radius, y + 0.07]);
    points.push([radius - 0.03, y + 0.1]);
    points.push([after, y + 0.11]);
  }

  public static function profile(type:Int):Array<Array<Float>>
  {
    switch (type)
    {
      case ChessBoard.PAWN:
        final points:Array<Array<Float>> = base(0.13, 0.5, 0.32);
        collar(points, 0.5, 0.21, 0.14);
        ball(points, 0.76, 0.2, 0.13);
        return points;

      case ChessBoard.ROOK:
        final points:Array<Array<Float>> = base(0.2, 0.62, 0.36);
        for (point in curve([0.2, 0.62], [0.21, 0.7], [0.27, 0.74], 3)) points.push(point);
        points.push([0.29, 0.77]);
        points.push([0.29, 0.88]);
        points.push([0.19, 0.88]);
        points.push([0.17, 0.84]);
        points.push([0, 0.84]);
        return points;

      case ChessBoard.BISHOP:
        final points:Array<Array<Float>> = base(0.13, 0.62, 0.35);
        collar(points, 0.62, 0.23, 0.13);
        for (point in curve([0.13, 0.73], [0.24, 0.82], [0.2, 0.97], 5)) points.push(point);
        for (point in curve([0.2, 0.97], [0.15, 1.12], [0.05, 1.19], 5)) points.push(point);
        ball(points, 1.25, 0.07, 0.05, 6);
        return points;

      case ChessBoard.QUEEN:
        final points:Array<Array<Float>> = base(0.14, 0.72, 0.37);
        collar(points, 0.72, 0.25, 0.15);
        for (point in curve([0.15, 0.83], [0.16, 1.05], [0.27, 1.22], 6)) points.push(point);
        points.push([0.25, 1.26]);
        points.push([0.19, 1.24]);
        for (point in curve([0.19, 1.24], [0.16, 1.34], [0.06, 1.37], 4)) points.push(point);
        ball(points, 1.43, 0.08, 0.06, 6);
        return points;

      case ChessBoard.KING:
        final points:Array<Array<Float>> = base(0.15, 0.78, 0.37);
        collar(points, 0.78, 0.26, 0.17);
        for (point in curve([0.17, 0.89], [0.17, 1.08], [0.25, 1.24], 5)) points.push(point);
        points.push([0.24, 1.28]);
        for (point in curve([0.24, 1.28], [0.16, 1.36], [0, 1.37], 5)) points.push(point);
        return points;

      default:
        final points:Array<Array<Float>> = base(0.24, 0.34, 0.36);
        points.push([0.22, 0.37]);
        points.push([0, 0.37]);
        return points;
    }
  }

  public static function horse():Array<Array<Float>>
  {
    return [
      [0.17, 0.3], [0.21, 0.42], [0.17, 0.55], [0.1, 0.65], [0.17, 0.69], [0.27, 0.64], [0.36, 0.67], [0.39, 0.76], [0.33, 0.86], [0.2, 0.97], [0.13, 1.07],
      [0.11, 1.24], [0.0, 1.12], [-0.13, 1.03], [-0.23, 0.86], [-0.26, 0.64], [-0.22, 0.45], [-0.2, 0.3]
    ];
  }

  static final HORSE_CORNERS:Array<Int> = [0, 11, 17];

  static function cross():Array<Array<Float>>
  {
    return [
      [-0.045, 1.33], [0.045, 1.33], [0.04, 1.45], [0.13, 1.44], [0.13, 1.54], [0.04, 1.53], [0.05, 1.66], [-0.05, 1.66], [-0.04, 1.53], [-0.13, 1.54],
      [-0.13, 1.44], [-0.04, 1.45]
    ];
  }

  static final CROWN_POINTS:Int = 8;

  static final BATTLEMENTS:Int = 5;

  public static function silhouette(type:Int):Array<Array<Array<Float>>>
  {
    final parts:Array<Array<Array<Float>>> = [];
    final right:Array<Array<Float>> = profile(type);
    final outline:Array<Array<Float>> = right.copy();
    var i:Int = right.length - 1;
    while (i >= 0)
    {
      if (right[i][0] > 0) outline.push([-right[i][0], right[i][1]]);
      i--;
    }
    parts.push(outline);
    switch (type)
    {
      case ChessBoard.KNIGHT:
        parts.push(smooth(horse(), HORSE_CORNERS));

      case ChessBoard.KING:
        parts.push(cross());

      case ChessBoard.ROOK:
        for (x in [-0.29, -0.07, 0.15]) parts.push([[x, 0.8], [x + 0.14, 0.8], [x + 0.14, 1.02], [x, 1.02]]);

      case ChessBoard.QUEEN:
        for (x in [-0.26, -0.1, 0.1, 0.26])
          parts.push([for (step in 0...12) [x + 0.055 * Math.cos(step / 6 * Math.PI), 1.29 + 0.055 * Math.sin(step / 6 * Math.PI)]]);

      default:
    }
    return parts;
  }

  static function smooth(points:Array<Array<Float>>, corners:Array<Int>):Array<Array<Float>>
  {
    final result:Array<Array<Float>> = [];
    for (i in 0...points.length)
    {
      if (corners.indexOf(i) >= 0)
      {
        result.push(points[i]);
        continue;
      }
      final before:Array<Float> = points[(i + points.length - 1) % points.length];
      final after:Array<Float> = points[(i + 1) % points.length];
      final here:Array<Float> = points[i];
      result.push([here[0] * 0.7 + before[0] * 0.3, here[1] * 0.7 + before[1] * 0.3]);
      result.push([here[0] * 0.7 + after[0] * 0.3, here[1] * 0.7 + after[1] * 0.3]);
    }
    return result;
  }

  public static function drawIcon(type:Int, size:Int, fill:FlxColor, line:FlxColor, thickness:Float = 3):openfl.display.BitmapData
  {
    final shape:openfl.display.Shape = new openfl.display.Shape();
    final scale:Float = (size - thickness * 2 - 2) / 1.7;
    final parts:Array<Array<Array<Float>>> = silhouette(type);
    inline function draw(part:Array<Array<Float>>):Void
    {
      final last:Array<Float> = part[part.length - 1];
      shape.graphics.moveTo(size / 2 + last[0] * scale, size - thickness - 1 - last[1] * scale);
      for (point in part) shape.graphics.lineTo(size / 2 + point[0] * scale, size - thickness - 1 - point[1] * scale);
    }
    for (part in parts)
    {
      shape.graphics.lineStyle(thickness * 2, line.rgb, line.alphaFloat, false, null, ROUND, ROUND);
      shape.graphics.beginFill(line.rgb, line.alphaFloat);
      draw(part);
      shape.graphics.endFill();
    }
    shape.graphics.lineStyle();
    for (part in parts)
    {
      shape.graphics.beginFill(fill.rgb, fill.alphaFloat);
      draw(part);
      shape.graphics.endFill();
    }
    final bitmap:openfl.display.BitmapData = new openfl.display.BitmapData(size, size, true, 0);
    bitmap.draw(shape, null, null, null, null, true);
    return bitmap;
  }

  #if FEATURE_FOXLITE
  public static function build(type:Int, segments:Int = 28):foxlite.mesh.FoxMeshData
  {
    final data:foxlite.mesh.FoxMeshData = foxlite.mesh.FoxMeshData.lathe(profile(type), segments, 50);
    switch (type)
    {
      case ChessBoard.KNIGHT:
        final outline:Array<Array<Float>> = foxlite.mesh.FoxMeshData.smoothOutline(horse(), 2, HORSE_CORNERS);
        data.append(foxlite.mesh.FoxMeshData.extrude(outline, 0.3, 0.09, 3, 50).rotate(0, 90, 0));

      case ChessBoard.KING:
        data.append(foxlite.mesh.FoxMeshData.extrude(cross(), 0.1, 0.02, 1, 40));

      case ChessBoard.ROOK:
        for (i in 0...BATTLEMENTS) data.append(battlement(i / BATTLEMENTS * Math.PI * 2, Math.PI * 2 / BATTLEMENTS * 0.6));

      case ChessBoard.QUEEN:
        for (i in 0...CROWN_POINTS)
        {
          final angle:Float = i / CROWN_POINTS * Math.PI * 2;
          data.append(foxlite.mesh.FoxMeshData.sphere(0.055, 10, 6).translate(Math.sin(angle) * 0.25, 1.28, Math.cos(angle) * 0.25));
        }

      default:
    }
    return data;
  }

  static function battlement(start:Float, sweep:Float):foxlite.mesh.FoxMeshData
  {
    final points:Array<Array<Float>> = [];
    final steps:Int = 4;
    for (i in 0...steps + 1)
    {
      final angle:Float = start + sweep * i / steps;
      points.push([Math.cos(angle) * 0.29, Math.sin(angle) * 0.29]);
    }
    for (i in 0...steps + 1)
    {
      final angle:Float = start + sweep * (steps - i) / steps;
      points.push([Math.cos(angle) * 0.18, Math.sin(angle) * 0.18]);
    }
    return foxlite.mesh.FoxMeshData.extrude(points, 0.18, 0.015, 1, 40).rotate(-90, 0, 0).translate(0, 0.93, 0);
  }

  public static function details(type:Int):Null<foxlite.mesh.FoxMeshData>
  {
    switch (type)
    {
      case ChessBoard.KNIGHT:
        final data:foxlite.mesh.FoxMeshData = new foxlite.mesh.FoxMeshData();
        for (side in [-1.0, 1.0]) data.append(foxlite.mesh.FoxMeshData.sphere(0.035, 10, 6).scale(0.5, 1.3, 1).translate(side * 0.145, 0.9, -0.13));
        return data;

      case ChessBoard.BISHOP:
        final data:foxlite.mesh.FoxMeshData = foxlite.mesh.FoxMeshData.lathe([[0, -0.012], [0.125, -0.012], [0.125, 0.012], [0, 0.012]], 16).rotate(38, 0, 0)
          .translate(0, 1.0, -0.115);
        return data.append(data.copy().rotate(0, 180, 0));

      default:
        return null;
    }
  }
  #end
}
