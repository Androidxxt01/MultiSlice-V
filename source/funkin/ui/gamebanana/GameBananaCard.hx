package funkin.ui.gamebanana;

#if (FEATURE_ONE_CLICK_INSTALL && sys)
import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.ui.FlxPanel;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;
import funkin.modding.install.ModInstallQueue;
import funkin.ui.gamebanana.GameBananaAPI.GameBananaMod;

class GameBananaCard extends FlxSpriteGroup
{
  static final INSET:Int = 7;

  static final CAPTION:Int = 66;

  public static function heightFor(width:Float):Float
  {
    return Math.ffloor((width - INSET * 2) * 9 / 16) + INSET + CAPTION;
  }

  public var mod(default, null):Null<GameBananaMod> = null;

  public var index:Int = -1;

  public var chosen:Bool = false;

  public var homeX:Float = 0;

  public var homeY:Float = 0;

  final cardWidth:Float;

  final cardHeight:Float;

  final thumbWidth:Int;

  final thumbHeight:Int;

  final thumbs:GameBananaThumbs;

  final panel:FlxPanel;

  final back:FlxPanel;

  final thumbnail:FlxSprite;

  final title:FlxText;

  final author:FlxText;

  final likeIcon:FlxSprite;

  final likes:FlxText;

  final viewIcon:FlxSprite;

  final views:FlxText;

  final heart:FlxSprite;

  final mature:FlxSprite;

  final badge:FlxPanel;

  final badgeText:FlxText;

  final barBack:FlxPanel;

  final bar:FlxPanel;

  var loadingBars:Array<FlxPanel> = [];

  var lift:Float = 0;

  var appear:Float = 1;

  var appearDelay:Float = 0;

  var pulse:Float = 0;

  var shownProgress:Float = 0;

  var flash:Float = 0;

  var flashTintColor:FlxColor = GameBananaTheme.GREEN;

  public function new(width:Float, height:Float, thumbs:GameBananaThumbs)
  {
    super();
    cardWidth = width;
    cardHeight = height;
    this.thumbs = thumbs;
    thumbWidth = Std.int(width - INSET * 2);
    thumbHeight = Std.int(height - INSET - CAPTION);

    panel = new FlxPanel(0, 0, width, height, 12, GameBananaTheme.PANEL);
    panel.setBorder(3, FlxColor.TRANSPARENT);
    panel.setShadow(12, 0x70000000, 0, 4);
    add(panel);
    back = new FlxPanel(INSET, INSET, thumbWidth, thumbHeight, 4, 0xFF0C0F17);
    add(back);
    thumbnail = new FlxSprite(INSET, INSET);
    add(thumbnail);

    final line:Float = INSET + thumbHeight + 6;
    title = GameBananaTheme.text(INSET + 3, line, thumbWidth - 6, 15, GameBananaTheme.TEXT, true);
    title.wordWrap = false;
    add(title);
    author = GameBananaTheme.text(INSET + 3, line + 20, thumbWidth - 6, 12, GameBananaTheme.MUTED);
    author.wordWrap = false;
    add(author);
    likeIcon = GameBananaTheme.icon('like', INSET + 3, line + 37, 14, GameBananaTheme.YELLOW);
    add(likeIcon);
    likes = GameBananaTheme.text(INSET + 21, line + 36, 0, 12, GameBananaTheme.TEXT);
    add(likes);
    viewIcon = GameBananaTheme.icon('eye', 0, line + 37, 14, GameBananaTheme.MUTED);
    add(viewIcon);
    views = GameBananaTheme.text(0, line + 36, 0, 12, GameBananaTheme.MUTED);
    add(views);

    heart = GameBananaTheme.icon('heart-full', INSET + thumbWidth - 24, INSET + thumbHeight - 24, 18, 0xFFFF7FB0);
    add(heart);
    mature = new FlxSprite(INSET + thumbWidth - 28, INSET + 4).loadGraphic(GameBananaTheme.image('mature'));
    mature.setGraphicSize(24, 24);
    mature.updateHitbox();
    add(mature);

    badge = new FlxPanel(INSET + 5, INSET + 5, 60, 20, 10, 0xE0101420);
    add(badge);
    badgeText = GameBananaTheme.text(INSET + 14, INSET + 7, 0, 11, GameBananaTheme.TEXT, true);
    add(badgeText);
    barBack = new FlxPanel(INSET + 6, INSET + thumbHeight - 12, thumbWidth - 12, 6, 3, 0xD0000000);
    add(barBack);
    bar = new FlxPanel(INSET + 6, INSET + thumbHeight - 12, thumbWidth - 12, 6, 3, GameBananaTheme.BLUE);
    add(bar);

    for (part in [{y: line + 3, w: 0.8, h: 12.0}, {y: line + 22, w: 0.5, h: 10.0}, {y: line + 39, w: 0.35, h: 10.0}])
    {
      final placeholder:FlxPanel = new FlxPanel(INSET + 3, part.y, (thumbWidth - 6) * part.w, part.h, 5, GameBananaTheme.RAISED);
      loadingBars.push(placeholder);
      add(placeholder);
    }
    scrollFactor.set(1, 1);
    for (member in members)
      member.scrollFactor.set(1, 1);
  }

  public function bind(mod:Null<GameBananaMod>, index:Int):Void
  {
    this.mod = mod;
    this.index = index;
    chosen = false;
    flash = 0;
    lift = 0;
    appear = 1;
    pulse = index * 0.35;
    final ready:Bool = mod != null;
    for (part in ([title, author, likes, views, likeIcon, viewIcon] : Array<FlxSprite>))
      part.visible = ready;
    for (placeholder in loadingBars)
      placeholder.visible = !ready;
    heart.visible = mature.visible = badge.visible = badgeText.visible = bar.visible = barBack.visible = false;
    thumbnail.visible = false;
    if (mod == null) return;

    title.text = mod.name;
    title.ellipsis(thumbWidth - 10);
    author.text = 'by ${mod.author}';
    author.ellipsis(thumbWidth - 10);
    likes.text = GameBananaAPI.formatCount(mod.likes);
    viewIcon.x = likes.x + likes.width + 10;
    views.text = GameBananaAPI.formatCount(mod.views);
    views.x = viewIcon.x + 18;
    final hasViews:Bool = mod.views > 0;
    viewIcon.visible = views.visible = hasViews;
    mature.visible = mod.mature;
    refreshStatus();

    final url:Null<String> = mod.thumbnail;
    if (url == null)
    {
      showPicture(null, true);
      return;
    }
    final known:Null<FlxGraphic> = thumbs.ready(url);
    if (known != null)
    {
      showPicture(known, true);
      return;
    }
    thumbs.load(url, graphic ->
    {
      if (!destroyed && this.mod == mod) showPicture(graphic, false);
    });
  }

  function showPicture(graphic:Null<FlxGraphic>, instant:Bool):Void
  {
    if (graphic == null) thumbnail.loadGraphic(GameBananaTheme.image('no-preview'));
    else
      thumbnail.loadGraphic(graphic);
    FlxSpriteUtil.coverIn(thumbnail, x + INSET, y + INSET, thumbWidth, thumbHeight);
    thumbnail.antialiasing = true;
    thumbnail.visible = true;
    thumbnail.scrollFactor.set(1, 1);
    thumbnail.alpha = instant ? alpha : 0;
  }

  public function enter(delay:Float):Void
  {
    appear = 0;
    appearDelay = delay;
    alpha = 0;
  }

  public function celebrate(color:FlxColor):Void
  {
    flash = 1;
    flashTintColor = color;
  }

  public function refreshStatus():Void
  {
    final mod:Null<GameBananaMod> = this.mod;
    if (mod == null) return;
    final task:Null<ModInstallTask> = ModInstallQueue.forGameBanana(mod.id);
    var text:String = '';
    var color:FlxColor = GameBananaTheme.TEXT;
    var progress:Float = -1;
    if (task != null && !task.finished)
    {
      text = switch (task.stage)
      {
        case Waiting: 'QUEUED';
        case LookingUp: 'STARTING';
        case Installing: 'INSTALLING';
        default: '${Math.round(task.progress * 100)}%';
      };
      color = GameBananaTheme.BLUE;
      progress = task.progress;
    }
    else if (task != null && task.stage == Failed)
    {
      text = 'FAILED';
      color = GameBananaTheme.RED;
    }
    else if (GameBananaLibrary.hasUpdate(mod))
    {
      text = 'UPDATE';
      color = GameBananaTheme.YELLOW;
    }
    else if (GameBananaLibrary.isInstalled(mod.id) || GameBananaLibrary.linkedFolders(mod.id).length > 0)
    {
      text = 'INSTALLED';
      color = GameBananaTheme.GREEN;
    }
    heart.visible = GameBananaLibrary.isFavorite(mod.id);
    badge.visible = badgeText.visible = text.length > 0;
    if (badgeText.text != text) badgeText.text = text;
    badgeText.color = color;
    badge.resize(badgeText.width + 18, 20);
    if (progress < 0 || !bar.visible) shownProgress = Math.max(0, progress);
    bar.visible = barBack.visible = progress >= 0;
  }

  public function place(x:Float, y:Float):Void
  {
    homeX = x;
    homeY = y;
    setPosition(x, y - lift);
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    final blend:Float = 1 - Math.exp(-14 * elapsed);
    lift += ((chosen ? 5 : 0) - lift) * blend;
    setPosition(homeX, homeY - lift + (1 - appear) * 18);
    if (appear < 1)
    {
      if (appearDelay > 0) appearDelay -= elapsed;
      else
        appear = Math.min(1, appear + elapsed * 4.5);
      alpha = appear;
    }
    final current:Null<GameBananaMod> = mod;
    if (current == null)
    {
      pulse += elapsed * 3.2;
      final glow:Float = (0.55 + Math.sin(pulse) * 0.25) * alpha;
      for (placeholder in loadingBars)
        placeholder.alpha = glow;
      return;
    }
    if (thumbnail.alpha < alpha) thumbnail.alpha = Math.min(alpha, thumbnail.alpha + elapsed * 6);
    if (bar.visible)
    {
      final task:Null<ModInstallTask> = ModInstallQueue.forGameBanana(current.id);
      final target:Float = task == null ? 0 : task.progress;
      shownProgress += (target - shownProgress) * (1 - Math.exp(-8 * elapsed));
      bar.fillAmount = shownProgress;
    }
    if (flash > 0)
    {
      flash = Math.max(0, flash - elapsed * 1.4);
      panel.borderColor = FlxColor.interpolate(chosen ? GameBananaTheme.YELLOW : FlxColor.TRANSPARENT, flashTintColor, flash);
    }
    else
      panel.borderColor = chosen ? GameBananaTheme.YELLOW : FlxColor.TRANSPARENT;
  }

  override function get_width():Float
  {
    return cardWidth;
  }

  override function get_height():Float
  {
    return cardHeight;
  }
}
#end
