package funkin.chess;

abstract ChessMove(Int) from Int to Int
{
  public static inline final NONE:ChessMove = 0;

  public static inline final FLAG_CAPTURE:Int = 1;

  public static inline final FLAG_EN_PASSANT:Int = 2;

  public static inline final FLAG_CASTLE:Int = 4;

  public static inline final FLAG_DOUBLE:Int = 8;

  static final PROMOTION_LETTERS:String = '..nbrq.';

  public var from(get, never):Int;

  public var to(get, never):Int;

  public var promotion(get, never):Int;

  public var flags(get, never):Int;

  public var isCapture(get, never):Bool;

  public var isCastle(get, never):Bool;

  public var isEnPassant(get, never):Bool;

  public inline function new(from:Int, to:Int, promotion:Int = 0, flags:Int = 0)
  {
    this = from | (to << 6) | (promotion << 12) | (flags << 15);
  }

  inline function get_from():Int
  {
    return this & 63;
  }

  inline function get_to():Int
  {
    return (this >> 6) & 63;
  }

  inline function get_promotion():Int
  {
    return (this >> 12) & 7;
  }

  inline function get_flags():Int
  {
    return (this >> 15) & 15;
  }

  inline function get_isCapture():Bool
  {
    return (this >> 15) & FLAG_CAPTURE != 0;
  }

  inline function get_isCastle():Bool
  {
    return (this >> 15) & FLAG_CASTLE != 0;
  }

  inline function get_isEnPassant():Bool
  {
    return (this >> 15) & FLAG_EN_PASSANT != 0;
  }

  public function toUci():String
  {
    if (this == 0) return '0000';
    final letter:String = promotion == 0 ? '' : PROMOTION_LETTERS.charAt(promotion);
    return ChessBoard.squareName(from) + ChessBoard.squareName(to) + letter;
  }
}
