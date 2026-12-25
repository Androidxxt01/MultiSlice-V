package funkin.ui.gamebanana;

#if (FEATURE_ONE_CLICK_INSTALL && sys)
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;

typedef GameBananaGalleryItem =
{
  image:String,
  caption:String,
  url:Null<String>
}

class GameBananaGallery extends FlxSpriteGroup
{
  public var index(default, null):Int = 0;

  final items:Array<GameBananaGalleryItem>;

  final thumbs:GameBananaThumbs;

  final picture:FlxSprite;

  final caption:FlxText;

  final previous:GameBananaButton;

  final next:GameBananaButton;

  final close:GameBananaButton;

  final watch:GameBananaButton;

  final onClose:Void->Void;

  public function new(items:Array<GameBananaGalleryItem>, start:Int, thumbs:GameBananaThumbs, onClose:Void->Void)
  {
    super();
    this.items = items;
    this.thumbs = thumbs;
    this.onClose = onClose;
    final shade:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
    shade.setGraphicSize(FlxG.width, FlxG.height);
    shade.updateHitbox();
    shade.alpha = 0.93;
    add(shade);
    picture = new FlxSprite();
    picture.visible = false;
    add(picture);
    caption = GameBananaTheme.text(120, FlxG.height - 74, FlxG.width - 240, 17, GameBananaTheme.TEXT, false, CENTER);
    add(caption);
    previous = new GameBananaButton('previous', 24, FlxG.height / 2 - 32, 64, 64, '', 'left');
    previous.onPress = () -> change(-1);
    next = new GameBananaButton('next', FlxG.width - 88, FlxG.height / 2 - 32, 64, 64, '', 'right');
    next.onPress = () -> change(1);
    close = new GameBananaButton('close', FlxG.width - 80, 24, 56, 56, '', 'close');
    close.onPress = onClose;
    watch = new GameBananaButton('watch', FlxG.width / 2 - 120, FlxG.height - 136, 240, 52, 'Watch', 'play');
    watch.strong = true;
    watch.onPress = openLink;
    for (button in [previous, next, close, watch])
      add(button);
    scrollFactor.set();
    index = start;
    show();
  }

  function openLink():Void
  {
    final url:Null<String> = items[index].url;
    if (url != null) funkin.util.system.WindowUtil.openURL(url);
  }

  public function change(amount:Int):Void
  {
    if (items.length < 2) return;
    index = ((index + amount) % items.length + items.length) % items.length;
    GameBananaTheme.playMove();
    show();
  }

  public function accept():Void
  {
    if (items[index].url != null) openLink();
    else
      onClose();
  }

  function show():Void
  {
    final item:GameBananaGalleryItem = items[index];
    final current:Int = index;
    previous.visible = next.visible = items.length > 1;
    watch.visible = item.url != null;
    caption.text = '${item.caption.length > 0 ? item.caption + '\n' : ''}${items.length > 1 ? '${index + 1} / ${items.length}' : ''}';
    caption.y = FlxG.height - caption.height - 14;
    thumbs.load(item.image, graphic ->
    {
      if (destroyed || index != current) return;
      picture.loadGraphic(graphic);
      FlxSpriteUtil.containIn(picture, 110, 30, FlxG.width - 220, FlxG.height - (item.url != null ? 190 : 120));
      picture.antialiasing = true;
      picture.scrollFactor.set();
      picture.visible = true;
      picture.alpha = 0.2;
      FlxTween.glide(picture, {alpha: 1}, 0.18);
    });
  }

  public function hover(x:Float, y:Float):Void
  {
    for (button in [previous, next, close, watch])
      button.focused = button.contains(x, y);
  }

  public function tap(x:Float, y:Float):Void
  {
    for (button in [close, previous, next, watch])
    {
      if (!button.contains(x, y)) continue;
      button.press();
      return;
    }
    if (picture.visible && x >= picture.x && y >= picture.y && x <= picture.x + picture.width && y <= picture.y + picture.height)
    {
      if (items[index].url != null) openLink();
      return;
    }
    onClose();
  }
}
#end
