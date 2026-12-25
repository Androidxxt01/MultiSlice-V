package funkin.ui.gamebanana;

#if (FEATURE_ONE_CLICK_INSTALL && sys)
import flixel.FlxG;
import flixel.graphics.FlxGraphic;
import openfl.display.BitmapData;

class GameBananaThumbs
{
  static final MAX_PICTURES:Int = 96;

  static final KEY:String = 'gamebanana:';

  final graphics:Map<String, FlxGraphic> = [];

  final order:Array<String> = [];

  final waiting:Map<String, Array<FlxGraphic->Void>> = [];

  var closed:Bool = false;

  public function new() {}

  public function ready(url:String):Null<FlxGraphic>
  {
    final graphic:Null<FlxGraphic> = graphics.get(url);
    if (graphic == null) return null;
    if (graphic.isDestroyed || graphic.bitmap == null)
    {
      graphics.remove(url);
      order.remove(url);
      return null;
    }
    order.remove(url);
    order.push(url);
    return graphic;
  }

  public function load(url:String, onReady:FlxGraphic->Void):Void
  {
    final known:Null<FlxGraphic> = ready(url);
    if (known != null)
    {
      onReady(known);
      return;
    }
    final others:Null<Array<FlxGraphic->Void>> = waiting.get(url);
    if (others != null)
    {
      others.push(onReady);
      return;
    }
    waiting.set(url, [onReady]);
    GameBananaAPI.image(url, bytes ->
    {
      if (closed) return;
      BitmapData.loadFromBytes(bytes).onComplete(bitmap -> finish(url, bitmap)).onError(_ -> finish(url, null));
    }, _ -> waiting.remove(url));
  }

  function finish(url:String, bitmap:Null<BitmapData>):Void
  {
    final callbacks:Null<Array<FlxGraphic->Void>> = waiting.get(url);
    waiting.remove(url);
    if (closed || bitmap == null || bitmap.width == 0)
    {
      if (bitmap != null) bitmap.dispose();
      return;
    }
    var graphic:Null<FlxGraphic> = ready(url);
    if (graphic == null)
    {
      graphic = FlxGraphic.fromBitmapData(bitmap, false, KEY + url);
      graphic.persist = true;
      graphics.set(url, graphic);
      order.push(url);
      trim();
    }
    if (callbacks == null) return;
    for (callback in callbacks)
      callback(graphic);
  }

  function trim():Void
  {
    var index:Int = 0;
    while (order.length > MAX_PICTURES && index < order.length)
    {
      final url:String = order[index];
      final graphic:Null<FlxGraphic> = graphics.get(url);
      if (graphic != null && !graphic.isDestroyed && graphic.useCount > 0)
      {
        index++;
        continue;
      }
      order.splice(index, 1);
      drop(url);
    }
  }

  function drop(url:String):Void
  {
    final graphic:Null<FlxGraphic> = graphics.get(url);
    graphics.remove(url);
    if (graphic == null || graphic.isDestroyed) return;
    graphic.persist = false;
    FlxG.bitmap.remove(graphic);
  }

  public function forgetWaiting():Void
  {
    waiting.clear();
  }

  public function destroy():Void
  {
    closed = true;
    waiting.clear();
    for (url in order.copy())
      drop(url);
    order.resize(0);
  }
}
#end
