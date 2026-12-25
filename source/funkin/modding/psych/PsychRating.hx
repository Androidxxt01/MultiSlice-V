package funkin.modding.psych;

/**
 * The `Rating` class of Psych Engine.
 */
@:keep
class PsychRating
{
  public var name:String;

  public var image:String;

  public var hitWindow:Float;

  public var ratingMod:Float = 1;

  public var score:Int = 350;

  public var noteSplash:Bool = true;

  public var hits:Int = 0;

  public function new(name:String)
  {
    this.name = name;
    image = name;
    hitWindow = switch (name)
    {
      case 'sick': 45;
      case 'good': 90;
      case 'bad': 135;
      default: 0;
    };
  }

  public static function loadDefault():Array<PsychRating>
  {
    return [make('sick', 350, 1, true), make('good', 200, 0.67), make('bad', 100, 0.34), make('shit', 50, 0)];
  }

  static function make(name:String, score:Int, mod:Float, splash:Bool = false):PsychRating
  {
    final rating:PsychRating = new PsychRating(name);
    rating.score = score;
    rating.ratingMod = mod;
    rating.noteSplash = splash;
    return rating;
  }
}
