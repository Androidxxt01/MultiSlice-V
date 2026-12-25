package funkin.chess;

enum abstract ChessLevel(Int) from Int to Int
{
  var EASY = 0;
  var NORMAL = 1;
  var HARD = 2;
}

class ChessAI
{
  static inline final MATE:Int = 30000;

  static inline final INFINITE:Int = 32000;

  static inline final TABLE_BITS:Int = 17;

  static inline final MAX_PLY:Int = 48;

  static final VALUES:Array<Int> = [0, 100, 320, 330, 500, 900, 0];

  static final PAWNS:Array<Int> = [
      0,   0,   0,   0,   0,   0,   0,   0,
      5,  10,  10, -20, -20,  10,  10,   5,
      5,  -5, -10,   0,   0, -10,  -5,   5,
      0,   0,   0,  20,  20,   0,   0,   0,
      5,   5,  10,  25,  25,  10,   5,   5,
     10,  10,  20,  30,  30,  20,  10,  10,
     50,  50,  50,  50,  50,  50,  50,  50,
      0,   0,   0,   0,   0,   0,   0,   0
  ];

  static final KNIGHTS:Array<Int> = [
    -50, -40, -30, -30, -30, -30, -40, -50,
    -40, -20,   0,   5,   5,   0, -20, -40,
    -30,   5,  10,  15,  15,  10,   5, -30,
    -30,   0,  15,  20,  20,  15,   0, -30,
    -30,   5,  15,  20,  20,  15,   5, -30,
    -30,   0,  10,  15,  15,  10,   0, -30,
    -40, -20,   0,   0,   0,   0, -20, -40,
    -50, -40, -30, -30, -30, -30, -40, -50
  ];

  static final BISHOPS:Array<Int> = [
    -20, -10, -10, -10, -10, -10, -10, -20,
    -10,   5,   0,   0,   0,   0,   5, -10,
    -10,  10,  10,  10,  10,  10,  10, -10,
    -10,   0,  10,  10,  10,  10,   0, -10,
    -10,   5,   5,  10,  10,   5,   5, -10,
    -10,   0,   5,  10,  10,   5,   0, -10,
    -10,   0,   0,   0,   0,   0,   0, -10,
    -20, -10, -10, -10, -10, -10, -10, -20
  ];

  static final ROOKS:Array<Int> = [
      0,   0,   0,   5,   5,   0,   0,   0,
     -5,   0,   0,   0,   0,   0,   0,  -5,
     -5,   0,   0,   0,   0,   0,   0,  -5,
     -5,   0,   0,   0,   0,   0,   0,  -5,
     -5,   0,   0,   0,   0,   0,   0,  -5,
     -5,   0,   0,   0,   0,   0,   0,  -5,
      5,  10,  10,  10,  10,  10,  10,   5,
      0,   0,   0,   0,   0,   0,   0,   0
  ];

  static final QUEENS:Array<Int> = [
    -20, -10, -10,  -5,  -5, -10, -10, -20,
    -10,   0,   5,   0,   0,   0,   0, -10,
    -10,   5,   5,   5,   5,   5,   0, -10,
      0,   0,   5,   5,   5,   5,   0,  -5,
     -5,   0,   5,   5,   5,   5,   0,  -5,
    -10,   0,   5,   5,   5,   5,   0, -10,
    -10,   0,   0,   0,   0,   0,   0, -10,
    -20, -10, -10,  -5,  -5, -10, -10, -20
  ];

  static final KING_MIDDLE:Array<Int> = [
     20,  30,  10,   0,   0,  10,  30,  20,
     20,  20,   0,   0,   0,   0,  20,  20,
    -10, -20, -20, -20, -20, -20, -20, -10,
    -20, -30, -30, -40, -40, -30, -30, -20,
    -30, -40, -40, -50, -50, -40, -40, -30,
    -30, -40, -40, -50, -50, -40, -40, -30,
    -30, -40, -40, -50, -50, -40, -40, -30,
    -30, -40, -40, -50, -50, -40, -40, -30
  ];

  static final KING_END:Array<Int> = [
    -50, -30, -30, -30, -30, -30, -30, -50,
    -30, -30,   0,   0,   0,   0, -30, -30,
    -30, -10,  20,  30,  30,  20, -10, -30,
    -30, -10,  30,  40,  40,  30, -10, -30,
    -30, -10,  30,  40,  40,  30, -10, -30,
    -30, -10,  20,  30,  30,  20, -10, -30,
    -30, -20, -10,   0,   0, -10, -20, -30,
    -50, -40, -30, -20, -20, -30, -40, -50
  ];

  static final TABLES:Array<Array<Int>> = [[], PAWNS, KNIGHTS, BISHOPS, ROOKS, QUEENS, KING_MIDDLE];

  public var level(default, null):ChessLevel;

  public var nodes(default, null):Int = 0;

  public var depthReached(default, null):Int = 0;

  public var score(default, null):Int = 0;

  public var cancelled:Bool = false;

  final board:ChessBoard;

  final tableKeyA:Array<Int> = [];

  final tableKeyB:Array<Int> = [];

  final tableMove:Array<Int> = [];

  final tableData:Array<Int> = [];

  final killers:Array<Int> = [for (_ in 0...MAX_PLY * 2) 0];

  final history:Array<Int> = [for (_ in 0...16 * 64) 0];

  final moveLists:Array<Array<ChessMove>> = [for (_ in 0...MAX_PLY + 1) []];

  final scoreLists:Array<Array<Int>> = [for (_ in 0...MAX_PLY + 1) []];

  var stopAt:Float = 0;

  var stopped:Bool = false;

  public function new(board:ChessBoard, level:ChessLevel)
  {
    this.board = board.copy();
    this.level = level;
    final size:Int = 1 << TABLE_BITS;
    tableKeyA.resize(size);
    tableKeyB.resize(size);
    tableMove.resize(size);
    tableData.resize(size);
    for (i in 0...size)
    {
      tableKeyA[i] = 0;
      tableKeyB[i] = 0;
      tableMove[i] = 0;
      tableData[i] = 0;
    }
  }

  public function think(?seconds:Float):ChessMove
  {
    final moves:Array<ChessMove> = board.legalMoves();
    if (moves.length == 0) return ChessMove.NONE;
    final limit:Float = seconds ?? (level == HARD ? 2.0 : 1.0);
    final maxDepth:Int = switch (level)
    {
      case EASY: 1;
      case NORMAL: 3;
      default: MAX_PLY - 8;
    };
    stopAt = haxe.Timer.stamp() + limit;
    stopped = false;
    nodes = 0;

    if (level == EASY && Math.random() < 0.22) return moves[Std.random(moves.length)];

    final noise:Int = switch (level)
    {
      case EASY: 90;
      case NORMAL: 24;
      default: board.ply + board.fullmoves < 6 ? 12 : 0;
    };
    final offsets:Array<Int> = [for (_ in moves) noise > 0 ? Std.random(noise) : 0];
    var best:ChessMove = moves[0];
    var order:Array<Int> = [for (i in 0...moves.length) i];

    for (depth in 1...maxDepth + 1)
    {
      var bestScore:Int = -INFINITE;
      var bestIndex:Int = order[0];
      final results:Array<Int> = [for (_ in moves) -INFINITE];
      for (index in order)
      {
        board.make(moves[index]);
        final window:Int = noise > 0 ? -INFINITE : bestScore;
        var value:Int = -search(depth - 1, -INFINITE, -window, 1, true);
        board.unmake();
        if (stopped) break;
        if (Math.abs(value) < MATE - 200) value += offsets[index];
        results[index] = value;
        if (value > bestScore)
        {
          bestScore = value;
          bestIndex = index;
        }
      }
      if (stopped && bestScore == -INFINITE) break;
      best = moves[bestIndex];
      score = bestScore;
      if (stopped) break;
      depthReached = depth;
      order.sort((a, b) -> a == bestIndex ? -1 : (b == bestIndex ? 1 : results[b] - results[a]));
      if (Math.abs(bestScore) > MATE - 100 || moves.length == 1) break;
      if (haxe.Timer.stamp() > stopAt - limit * 0.45) break;
    }
    return best;
  }

  inline function checkTime():Void
  {
    if (nodes & 1023 == 0 && (cancelled || haxe.Timer.stamp() > stopAt)) stopped = true;
  }

  function search(depth:Int, alpha:Int, beta:Int, ply:Int, allowNull:Bool):Int
  {
    nodes++;
    checkTime();
    if (stopped) return 0;
    if (board.halfmoves >= 100 || board.repetitions() >= 2 || board.insufficientMaterial()) return 0;
    final checked:Bool = board.inCheck();
    if (checked && ply < MAX_PLY - 8) depth++;
    if (depth <= 0 || ply >= MAX_PLY - 1) return quiesce(alpha, beta, ply);

    final slot:Int = board.hashA & ((1 << TABLE_BITS) - 1);
    var tableBest:Int = 0;
    if (tableKeyA[slot] == board.hashA && tableKeyB[slot] == board.hashB)
    {
      tableBest = tableMove[slot];
      final data:Int = tableData[slot];
      if ((data & 63) >= depth)
      {
        var value:Int = (data >> 8) - 40000;
        if (value > MATE - 200) value -= ply;
        else if (value < -MATE + 200) value += ply;
        final bound:Int = (data >> 6) & 3;
        if (bound == 1) return value;
        if (bound == 2 && value >= beta) return value;
        if (bound == 3 && value <= alpha) return value;
      }
    }

    if (allowNull && !checked && depth >= 3 && beta < MATE - 200 && hasPieces(board.turn) && evaluate() >= beta)
    {
      board.makeNull();
      final value:Int = -search(depth - 3, -beta, -beta + 1, ply + 1, false);
      board.unmakeNull();
      if (stopped) return 0;
      if (value >= beta) return beta;
    }

    final moves:Array<ChessMove> = moveLists[ply];
    final scores:Array<Int> = scoreLists[ply];
    moves.resize(0);
    board.pseudoMoves(moves);
    rate(moves, scores, tableBest, ply);

    final startAlpha:Int = alpha;
    var best:Int = -INFINITE;
    var bestMove:Int = 0;
    var legal:Int = 0;
    for (i in 0...moves.length)
    {
      pick(moves, scores, i);
      final move:ChessMove = moves[i];
      board.make(move);
      if (board.leftKingInCheck())
      {
        board.unmake();
        continue;
      }
      legal++;
      var value:Int;
      if (legal == 1) value = -search(depth - 1, -beta, -alpha, ply + 1, true);
      else
      {
        final reduction:Int = depth >= 3 && legal > 4 && !checked && !move.isCapture && move.promotion == 0 ? 1 : 0;
        value = -search(depth - 1 - reduction, -alpha - 1, -alpha, ply + 1, true);
        if (value > alpha && (reduction > 0 || value < beta)) value = -search(depth - 1, -beta, -alpha, ply + 1, true);
      }
      board.unmake();
      if (stopped) return 0;
      if (value > best)
      {
        best = value;
        bestMove = move;
      }
      if (value > alpha) alpha = value;
      if (alpha >= beta)
      {
        if (!move.isCapture)
        {
          if (killers[ply * 2] != move)
          {
            killers[ply * 2 + 1] = killers[ply * 2];
            killers[ply * 2] = move;
          }
          history[board.squares[move.from] * 64 + move.to] += depth * depth;
        }
        break;
      }
    }
    if (legal == 0) return checked ? -MATE + ply : 0;

    var stored:Int = best;
    if (stored > MATE - 200) stored += ply;
    else if (stored < -MATE + 200) stored -= ply;
    final bound:Int = best >= beta ? 2 : (best > startAlpha ? 1 : 3);
    tableKeyA[slot] = board.hashA;
    tableKeyB[slot] = board.hashB;
    tableMove[slot] = bestMove;
    tableData[slot] = (depth > 63 ? 63 : depth) | (bound << 6) | ((stored + 40000) << 8);
    return best;
  }

  function quiesce(alpha:Int, beta:Int, ply:Int):Int
  {
    nodes++;
    checkTime();
    if (stopped) return 0;
    final still:Int = evaluate();
    if (still >= beta || ply >= MAX_PLY) return still;
    if (still > alpha) alpha = still;
    var best:Int = still;
    final moves:Array<ChessMove> = moveLists[ply];
    final scores:Array<Int> = scoreLists[ply];
    moves.resize(0);
    board.pseudoMoves(moves, true);
    rate(moves, scores, 0, ply);
    for (i in 0...moves.length)
    {
      pick(moves, scores, i);
      final move:ChessMove = moves[i];
      if (still + VALUES[board.squares[move.to] & 7] + 200 + (move.promotion != 0 ? 800 : 0) < alpha && !move.isEnPassant) continue;
      board.make(move);
      if (board.leftKingInCheck())
      {
        board.unmake();
        continue;
      }
      final value:Int = -quiesce(-beta, -alpha, ply + 1);
      board.unmake();
      if (stopped) return 0;
      if (value > best) best = value;
      if (value > alpha) alpha = value;
      if (alpha >= beta) break;
    }
    return best;
  }

  function rate(moves:Array<ChessMove>, scores:Array<Int>, first:Int, ply:Int):Void
  {
    scores.resize(moves.length);
    for (i in 0...moves.length)
    {
      final move:ChessMove = moves[i];
      final code:Int = move;
      if (code == first) scores[i] = 1000000000;
      else if (move.isCapture) scores[i] = 500000000 + (move.isEnPassant ? 100 : VALUES[board.squares[move.to] & 7]) * 16 - VALUES[board.squares[move.from] & 7];
      else if (move.promotion != 0) scores[i] = 400000000 + move.promotion;
      else if (code == killers[ply * 2]) scores[i] = 300000001;
      else if (code == killers[ply * 2 + 1]) scores[i] = 300000000;
      else
        scores[i] = history[board.squares[move.from] * 64 + move.to];
    }
  }

  inline function pick(moves:Array<ChessMove>, scores:Array<Int>, start:Int):Void
  {
    var best:Int = start;
    for (i in start + 1...moves.length)
      if (scores[i] > scores[best]) best = i;
    if (best != start)
    {
      final move:ChessMove = moves[best];
      moves[best] = moves[start];
      moves[start] = move;
      final value:Int = scores[best];
      scores[best] = scores[start];
      scores[start] = value;
    }
  }

  function hasPieces(color:Int):Bool
  {
    for (piece in board.squares)
      if (piece != 0 && piece & 8 == color && (piece & 7) > ChessBoard.PAWN && (piece & 7) < ChessBoard.KING) return true;
    return false;
  }

  public function evaluate():Int
  {
    var middle:Int = 0;
    var phase:Int = 0;
    var whiteBishops:Int = 0;
    var blackBishops:Int = 0;
    var whiteKing:Int = 0;
    var blackKing:Int = 0;
    var whitePawns:Int = 0;
    var blackPawns:Int = 0;
    var structure:Int = 0;
    final squares:Array<Int> = board.squares;
    for (square in 0...64)
    {
      final piece:Int = squares[square];
      if (piece == 0) continue;
      final type:Int = piece & 7;
      final white:Bool = piece & 8 == 0;
      if (type == ChessBoard.KING)
      {
        if (white) whiteKing = square;
        else
          blackKing = square;
        continue;
      }
      final value:Int = VALUES[type] + TABLES[type][white ? square : square ^ 56];
      middle += white ? value : -value;
      switch (type)
      {
        case ChessBoard.PAWN:
          final bit:Int = 1 << ((square & 7) * 4);
          if (white) whitePawns += bit;
          else
            blackPawns += bit;
        case ChessBoard.BISHOP:
          if (white) whiteBishops++;
          else
            blackBishops++;
          phase++;
        case ChessBoard.KNIGHT:
          phase++;
        case ChessBoard.ROOK:
          phase += 2;
        case ChessBoard.QUEEN:
          phase += 4;
        default:
      }
    }
    if (whiteBishops > 1) middle += 30;
    if (blackBishops > 1) middle -= 30;
    for (file in 0...8)
    {
      final white:Int = (whitePawns >> (file * 4)) & 15;
      final black:Int = (blackPawns >> (file * 4)) & 15;
      final whiteSides:Int = (file > 0 ? (whitePawns >> (file * 4 - 4)) & 15 : 0) + (file < 7 ? (whitePawns >> (file * 4 + 4)) & 15 : 0);
      final blackSides:Int = (file > 0 ? (blackPawns >> (file * 4 - 4)) & 15 : 0) + (file < 7 ? (blackPawns >> (file * 4 + 4)) & 15 : 0);
      if (white > 1) structure -= 12 * (white - 1);
      if (black > 1) structure += 12 * (black - 1);
      if (white > 0 && whiteSides == 0) structure -= 12;
      if (black > 0 && blackSides == 0) structure += 12;
      if (white > 0 && black == 0 && blackSides == 0) structure += 18;
      if (black > 0 && white == 0 && whiteSides == 0) structure -= 18;
    }
    if (phase > 24) phase = 24;
    final kingMiddle:Int = KING_MIDDLE[whiteKing] - KING_MIDDLE[blackKing ^ 56];
    final kingEnd:Int = KING_END[whiteKing] - KING_END[blackKing ^ 56];
    final total:Int = middle + structure + Std.int((kingMiddle * phase + kingEnd * (24 - phase)) / 24);
    return (board.turn == ChessBoard.WHITE ? total : -total) + 8;
  }
}
