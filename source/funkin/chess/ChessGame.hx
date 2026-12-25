package funkin.chess;

enum abstract ChessResult(String) from String to String
{
  var PLAYING = 'playing';
  var CHECKMATE = 'checkmate';
  var STALEMATE = 'stalemate';
  var REPETITION = 'repetition';
  var FIFTY_MOVES = 'fifty';
  var MATERIAL = 'material';
  var RESIGNED = 'resigned';
  var TIMEOUT = 'timeout';
  var AGREED = 'agreed';
  var LEFT = 'left';
}

typedef ChessRecord =
{
  var move:ChessMove;
  var san:String;
  var piece:Int;
  var captured:Int;
}

class ChessGame
{
  public final board:ChessBoard;

  public final records:Array<ChessRecord> = [];

  public var result(default, null):ChessResult = PLAYING;

  public var winner(default, null):Int = -1;

  public var clockSeconds(default, null):Float = 0;

  public final clocks:Array<Float> = [0, 0];

  public var over(get, never):Bool;

  inline function get_over():Bool
  {
    return result != PLAYING;
  }

  public var hasClock(get, never):Bool;

  inline function get_hasClock():Bool
  {
    return clockSeconds > 0;
  }

  final startFen:String;

  public function new(clockSeconds:Float = 0, ?fen:String)
  {
    startFen = fen ?? ChessBoard.START;
    board = new ChessBoard(startFen);
    this.clockSeconds = clockSeconds;
    clocks[0] = clocks[1] = clockSeconds;
    updateResult();
  }

  public function play(move:ChessMove):Null<ChessRecord>
  {
    if (over || !board.legalMoves().contains(move)) return null;
    final piece:Int = board.squares[move.from];
    final captured:Int = move.isEnPassant ? ChessBoard.PAWN | (board.turn ^ 8) : board.squares[move.to];
    final record:ChessRecord = {
      move: move,
      san: board.toSan(move),
      piece: piece,
      captured: captured
    };
    board.make(move);
    records.push(record);
    updateResult();
    return record;
  }

  public function playUci(uci:String):Null<ChessRecord>
  {
    final move:ChessMove = board.findMove(uci);
    return move == ChessMove.NONE ? null : play(move);
  }

  public function undo():Null<ChessRecord>
  {
    final record:Null<ChessRecord> = records.pop();
    if (record == null) return null;
    board.unmake();
    result = PLAYING;
    winner = -1;
    return record;
  }

  function updateResult():Void
  {
    if (!board.hasLegalMove())
    {
      if (board.inCheck()) end(CHECKMATE, board.turn ^ 8);
      else
        end(STALEMATE, -1);
    }
    else if (board.insufficientMaterial()) end(MATERIAL, -1);
    else if (board.repetitions() >= 3) end(REPETITION, -1);
    else if (board.halfmoves >= 100) end(FIFTY_MOVES, -1);
  }

  public function end(reason:ChessResult, winner:Int):Void
  {
    if (over) return;
    result = reason;
    this.winner = winner;
  }

  public function tick(elapsed:Float):Bool
  {
    if (over || !hasClock || records.length < 1) return false;
    final side:Int = board.turn >> 3;
    clocks[side] = Math.max(0, clocks[side] - elapsed);
    return clocks[side] <= 0;
  }

  public function flag(color:Int):Void
  {
    end(TIMEOUT, canMate(color ^ 8) ? color ^ 8 : -1);
  }

  function canMate(color:Int):Bool
  {
    var minor:Int = 0;
    for (piece in board.squares)
    {
      if (piece == 0 || piece & 8 != color) continue;
      switch (piece & 7)
      {
        case ChessBoard.PAWN | ChessBoard.ROOK | ChessBoard.QUEEN:
          return true;
        case ChessBoard.KNIGHT | ChessBoard.BISHOP:
          minor++;
        default:
      }
    }
    return minor > 1;
  }

  public function uciList():Array<String>
  {
    return [for (record in records) record.move.toUci()];
  }

  public function capturedBy(color:Int):Array<Int>
  {
    final list:Array<Int> = [
      for (record in records)
        if (record.captured != 0 && record.captured & 8 != color) record.captured & 7
    ];
    list.sort((a, b) -> b - a);
    return list;
  }

  public function materialLead():Int
  {
    final values:Array<Int> = [0, 1, 3, 3, 5, 9, 0];
    var total:Int = 0;
    for (piece in board.squares) total += piece & 8 == 0 ? values[piece & 7] : -values[piece & 7];
    return total;
  }

  public function toPgn():String
  {
    final text:StringBuf = new StringBuf();
    for (i in 0...records.length)
    {
      if (i % 2 == 0) text.add('${Std.int(i / 2) + 1}. ');
      text.add('${records[i].san} ');
    }
    text.add(!over ? '*' : (winner < 0 ? '1/2-1/2' : (winner == ChessBoard.WHITE ? '1-0' : '0-1')));
    return text.toString();
  }
}
