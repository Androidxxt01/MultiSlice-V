package funkin.modding.psych;

import flixel.FlxSprite;
import funkin.modding.codename.CodenameAlphabet;

/**
 * The `AttachedSprite` class of Psych Engine: a sprite that follows another one.
 */
class PsychAttachedSprite extends FlxSprite
{
  public var sprTracker:Null<FlxSprite> = null;

  public var xAdd:Float = 0;

  public var yAdd:Float = 0;

  public var angleAdd:Float = 0;

  public var alphaMult:Float = 1;

  public var copyAngle:Bool = true;

  public var copyAlpha:Bool = true;

  public var copyVisible:Bool = false;

  public function new(?file:String, ?anim:String, ?parentFolder:String, loop:Bool = false)
  {
    super();
    if (anim != null && file != null)
    {
      frames = funkin.Paths.getSparrowAtlas(file);
      animation.addByPrefix('idle', anim, 24, loop);
      animation.play('idle');
    }
    else if (file != null) loadGraphic(funkin.Paths.image(file));
    antialiasing = funkin.Preferences.antialiasing;
    scrollFactor.set();
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (sprTracker == null) return;
    setPosition(sprTracker.x + xAdd, sprTracker.y + yAdd);
    scrollFactor.set(sprTracker.scrollFactor.x, sprTracker.scrollFactor.y);
    if (copyAngle) angle = sprTracker.angle + angleAdd;
    if (copyAlpha) alpha = sprTracker.alpha * alphaMult;
    if (copyVisible) visible = sprTracker.visible;
  }
}

/**
 * The `AttachedText` class of Psych Engine: alphabet letters that follow a sprite.
 */
class PsychAttachedText extends CodenameAlphabet
{
  public var offsetX:Float;

  public var offsetY:Float;

  public var sprTracker:Null<FlxSprite> = null;

  public var copyVisible:Bool = true;

  public var copyAlpha:Bool = false;

  public function new(text:String = '', offsetX:Float = 0, offsetY:Float = 0, bold:Bool = false, scale:Float = 1)
  {
    super(0, 0, text, bold);
    this.scale.set(scale, scale);
    updateHitbox();
    this.offsetX = offsetX;
    this.offsetY = offsetY;
  }

  override public function update(elapsed:Float):Void
  {
    if (sprTracker != null)
    {
      setPosition(sprTracker.x + offsetX, sprTracker.y + offsetY);
      if (copyVisible) visible = sprTracker.visible;
      if (copyAlpha) alpha = sprTracker.alpha;
    }
    super.update(elapsed);
  }
}
