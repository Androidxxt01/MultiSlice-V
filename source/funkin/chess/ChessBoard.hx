package funkin.chess;

class ChessBoard
{
  public static inline final EMPTY:Int = 0;

  public static inline final PAWN:Int = 1;

  public static inline final KNIGHT:Int = 2;

  public static inline final BISHOP:Int = 3;

  public static inline final ROOK:Int = 4;

  public static inline final QUEEN:Int = 5;

  public static inline final KING:Int = 6;

  public static inline final WHITE:Int = 0;

  public static inline final BLACK:Int = 8;

  public static final START:String = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

  static final LETTERS:String = '.pnbrqk';

  static final KNIGHT_TARGETS:Array<Array<Int>> = steps([[1, 2], [2, 1], [2, -1], [1, -2], [-1, -2], [-2, -1], [-2, 1], [-1, 2]]);

  static final KING_TARGETS:Array<Array<Int>> = steps([[1, 0], [1, 1], [0, 1], [-1, 1], [-1, 0], [-1, -1], [0, -1], [1, -1]]);

  static final RAYS:Array<Array<Array<Int>>> = rays([[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, 1], [1, -1], [-1, -1]]);

  static final CASTLE_MASK:Array<Int> = castleMask();

  static final ZOBRIST_A:Array<Int> = randomTable(0x2545F491, 1040);

  static final ZOBRIST_B:Array<Int> = randomTable(0x6C8E9CF5, 1040);

  public final squares:Array<Int> = [for (_ in 0...64) EMPTY];

  public var turn(default, null):Int = WHITE;

  public var castling(default, null):Int = 0;

  public var enPassant(default, null):Int = -1;

  public var halfmoves(default, null):Int = 0;

  public var fullmoves(default, null):Int = 1;

  public var hashA(default, null):Int = 0;

  public var hashB(default, null):Int = 0;

  final kings:Array<Int> = [-1, -1];

  final undoMove:Array<ChessMove> = [];

  final undoCaptured:Array<Int> = [];

  final undoState:Array<Int> = [];

  final undoHashA:Array<Int> = [];

  final undoHashB:Array<Int> = [];

  public var ply(get, never):Int;

  inline function get_ply():Int
  {
    return undoMove.length;
  }

  public function new(?fen:String)
  {
    load(fen ?? START);
  }

  public static inline function typeOf(piece:Int):Int
  {
    return piece & 7;
  }

  public static inline function colorOf(piece:Int):Int
  {
    return piece & 8;
  }

  public static inline function fileOf(square:Int):Int
  {
    return square & 7;
  }

  public static inline function rankOf(square:Int):Int
  {
    return square >> 3;
  }

  public static inline function isLight(square:Int):Bool
  {
    return ((square & 7) + (square >> 3)) & 1 == 1;
  }

  public static function squareName(square:Int):String
  {
    return 'abcdefgh'.charAt(square & 7) + Std.string((square >> 3) + 1);
  }

  public static function parseSquare(name:String):Int
  {
    if (name.length < 2) return -1;
    final file:Int = 'abcdefgh'.indexOf(name.charAt(0));
    final rank:Int = '12345678'.indexOf(name.charAt(1));
    return file < 0 || rank < 0 ? -1 : rank * 8 + file;
  }

  static function steps(offsets:Array<Array<Int>>):Array<Array<Int>>
  {
    return [
      for (square in 0...64)
        [
          for (offset in offsets)
            if (inside((square & 7) + offset[0], (square >> 3) + offset[1])) square + offset[0] + offset[1] * 8
        ]
    ];
  }

  static function rays(directions:Array<Array<Int>>):Array<Array<Array<Int>>>
  {
    return [
      for (square in 0...64)
        [
          for (direction in directions)
          {
            final list:Array<Int> = [];
            var file:Int = (square & 7) + direction[0];
            var rank:Int = (square >> 3) + direction[1];
            while (inside(file, rank))
            {
              list.push(rank * 8 + file);
              file += direction[0];
              rank += direction[1];
            }
            list;
          }
        ]
    ];
  }

  static inline function inside(file:Int, rank:Int):Bool
  {
    return file >= 0 && file < 8 && rank >= 0 && rank < 8;
  }

  static function castleMask():Array<Int>
  {
    final mask:Array<Int> = [for (_ in 0...64) 15];
    mask[4] = 15 & ~3;
    mask[7] = 15 & ~1;
    mask[0] = 15 & ~2;
    mask[60] = 15 & ~12;
    mask[63] = 15 & ~4;
    mask[56] = 15 & ~8;
    return mask;
  }

  static function randomTable(seed:Int, count:Int):Array<Int>
  {
    var state:Int = seed;
    return [
      for (_ in 0...count)
      {
        state ^= state << 13;
        state ^= state >>> 17;
        state ^= state << 5;
        state;
      }
    ];
  }

  public function load(fen:String):Bool
  {
    for (i in 0...64) squares[i] = EMPTY;
    kings[0] = kings[1] = -1;
    undoMove.resize(0);
    undoCaptured.resize(0);
    undoState.resize(0);
    undoHashA.resize(0);
    undoHashB.resize(0);
    final parts:Array<String> = ~/\s+/g.split(StringTools.trim(fen));
    var file:Int = 0;
    var rank:Int = 7;
    for (i in 0...parts[0].length)
    {
      final letter:String = parts[0].charAt(i);
      if (letter == '/')
      {
        file = 0;
        rank--;
        continue;
      }
      final skip:Null<Int> = Std.parseInt(letter);
      if (skip != null)
      {
        file += skip;
        continue;
      }
      final lower:String = letter.toLowerCase();
      final type:Int = LETTERS.indexOf(lower);
      if (type < 1 || !inside(file, rank)) return false;
      final color:Int = letter == lower ? BLACK : WHITE;
      final square:Int = rank * 8 + file;
      squares[square] = type | color;
      if (type == KING) kings[color >> 3] = square;
      file++;
    }
    turn = parts[1] == 'b' ? BLACK : WHITE;
    castling = 0;
    final rights:String = parts[2] ?? '-';
    if (rights.indexOf('K') >= 0 && squares[4] == KING && squares[7] == ROOK) castling |= 1;
    if (rights.indexOf('Q') >= 0 && squares[4] == KING && squares[0] == ROOK) castling |= 2;
    if (rights.indexOf('k') >= 0 && squares[60] == KING | BLACK && squares[63] == ROOK | BLACK) castling |= 4;
    if (rights.indexOf('q') >= 0 && squares[60] == KING | BLACK && squares[56] == ROOK | BLACK) castling |= 8;
    enPassant = parseSquare(parts[3] ?? '-');
    if (enPassant >= 0 && !canTakeEnPassant(enPassant, turn)) enPassant = -1;
    halfmoves = Std.parseInt(parts[4] ?? '0') ?? 0;
    fullmoves = Std.parseInt(parts[5] ?? '1') ?? 1;
    computeHash();
    return kings[0] >= 0 && kings[1] >= 0;
  }

  public function toFen():String
  {
    final rows:Array<String> = [];
    var rank:Int = 7;
    while (rank >= 0)
    {
      final row:StringBuf = new StringBuf();
      var empty:Int = 0;
      for (file in 0...8)
      {
        final piece:Int = squares[rank * 8 + file];
        if (piece == EMPTY)
        {
          empty++;
          continue;
        }
        if (empty > 0) row.add(empty);
        empty = 0;
        final letter:String = LETTERS.charAt(piece & 7);
        row.add(piece & 8 == WHITE ? letter.toUpperCase() : letter);
      }
      if (empty > 0) row.add(empty);
      rows.push(row.toString());
      rank--;
    }
    var rights:String = (castling & 1 != 0 ? 'K' : '') + (castling & 2 != 0 ? 'Q' : '') + (castling & 4 != 0 ? 'k' : '') + (castling & 8 != 0 ? 'q' : '');
    if (rights.length == 0) rights = '-';
    final target:String = enPassant >= 0 ? squareName(enPassant) : '-';
    return '${rows.join('/')} ${turn == WHITE ? 'w' : 'b'} $rights $target $halfmoves $fullmoves';
  }

  public function copy():ChessBoard
  {
    final board:ChessBoard = new ChessBoard(toFen());
    for (i in 0...undoHashA.length)
    {
      board.pastA.push(undoHashA[i]);
      board.pastB.push(undoHashB[i]);
    }
    return board;
  }

  final pastA:Array<Int> = [];

  final pastB:Array<Int> = [];

  function computeHash():Void
  {
    var a:Int = 0;
    var b:Int = 0;
    for (square in 0...64)
    {
      final piece:Int = squares[square];
      if (piece == EMPTY) continue;
      a ^= ZOBRIST_A[piece * 64 + square];
      b ^= ZOBRIST_B[piece * 64 + square];
    }
    final state:Int = 960 + castling;
    a ^= ZOBRIST_A[state];
    b ^= ZOBRIST_B[state];
    if (enPassant >= 0)
    {
      a ^= ZOBRIST_A[980 + (enPassant & 7)];
      b ^= ZOBRIST_B[980 + (enPassant & 7)];
    }
    if (turn == BLACK)
    {
      a ^= ZOBRIST_A[1000];
      b ^= ZOBRIST_B[1000];
    }
    hashA = a;
    hashB = b;
  }

  inline function put(square:Int, piece:Int):Void
  {
    squares[square] = piece;
    hashA ^= ZOBRIST_A[piece * 64 + square];
    hashB ^= ZOBRIST_B[piece * 64 + square];
  }

  inline function clear(square:Int, piece:Int):Void
  {
    squares[square] = EMPTY;
    hashA ^= ZOBRIST_A[piece * 64 + square];
    hashB ^= ZOBRIST_B[piece * 64 + square];
  }

  inline function toggle(index:Int):Void
  {
    hashA ^= ZOBRIST_A[index];
    hashB ^= ZOBRIST_B[index];
  }

  public inline function kingSquare(color:Int):Int
  {
    return kings[color >> 3];
  }

  function canTakeEnPassant(target:Int, color:Int):Bool
  {
    final rank:Int = target >> 3;
    if (rank != (color == WHITE ? 5 : 2)) return false;
    final from:Int = color == WHITE ? target - 8 : target + 8;
    final pawn:Int = PAWN | color;
    return ((target & 7) > 0 && squares[from - 1] == pawn) || ((target & 7) < 7 && squares[from + 1] == pawn);
  }

  public function make(move:ChessMove):Void
  {
    final from:Int = move.from;
    final to:Int = move.to;
    final flags:Int = move.flags;
    final piece:Int = squares[from];
    final color:Int = turn;
    final captureSquare:Int = flags & ChessMove.FLAG_EN_PASSANT != 0 ? (color == WHITE ? to - 8 : to + 8) : to;
    final captured:Int = squares[captureSquare];

    undoMove.push(move);
    undoCaptured.push(captured);
    undoState.push(castling | ((enPassant + 1) << 4) | (halfmoves << 11));
    undoHashA.push(hashA);
    undoHashB.push(hashB);

    if (enPassant >= 0) toggle(980 + (enPassant & 7));
    toggle(960 + castling);
    if (captured != EMPTY) clear(captureSquare, captured);
    clear(from, piece);
    put(to, move.promotion != 0 ? move.promotion | color : piece);
    if (piece & 7 == KING) kings[color >> 3] = to;
    if (flags & ChessMove.FLAG_CASTLE != 0)
    {
      final rook:Int = ROOK | color;
      if (to > from)
      {
        clear(to + 1, rook);
        put(to - 1, rook);
      }
      else
      {
        clear(to - 2, rook);
        put(to + 1, rook);
      }
    }
    castling &= CASTLE_MASK[from] & CASTLE_MASK[to];
    toggle(960 + castling);
    halfmoves = piece & 7 == PAWN || captured != EMPTY ? 0 : halfmoves + 1;
    if (color == BLACK) fullmoves++;
    turn = color ^ 8;
    toggle(1000);
    enPassant = -1;
    if (flags & ChessMove.FLAG_DOUBLE != 0)
    {
      final target:Int = (from + to) >> 1;
      if (canTakeEnPassant(target, turn))
      {
        enPassant = target;
        toggle(980 + (target & 7));
      }
    }
  }

  public function unmake():Void
  {
    final last:Null<ChessMove> = undoMove.pop();
    if (last == null) return;
    final move:ChessMove = last;
    final captured:Int = undoCaptured.pop() ?? EMPTY;
    final state:Int = undoState.pop() ?? 0;
    hashA = undoHashA.pop() ?? 0;
    hashB = undoHashB.pop() ?? 0;
    turn ^= 8;
    final color:Int = turn;
    final from:Int = move.from;
    final to:Int = move.to;
    final piece:Int = move.promotion != 0 ? PAWN | color : squares[to];
    squares[to] = EMPTY;
    squares[from] = piece;
    final captureSquare:Int = move.isEnPassant ? (color == WHITE ? to - 8 : to + 8) : to;
    if (captured != EMPTY) squares[captureSquare] = captured;
    if (piece & 7 == KING) kings[color >> 3] = from;
    if (move.isCastle)
    {
      if (to > from)
      {
        squares[to - 1] = EMPTY;
        squares[to + 1] = ROOK | color;
      }
      else
      {
        squares[to + 1] = EMPTY;
        squares[to - 2] = ROOK | color;
      }
    }
    castling = state & 15;
    enPassant = ((state >> 4) & 127) - 1;
    halfmoves = state >> 11;
    if (color == BLACK) fullmoves--;
  }

  public function makeNull():Void
  {
    undoMove.push(ChessMove.NONE);
    undoCaptured.push(EMPTY);
    undoState.push(castling | ((enPassant + 1) << 4) | (halfmoves << 11));
    undoHashA.push(hashA);
    undoHashB.push(hashB);
    if (enPassant >= 0) toggle(980 + (enPassant & 7));
    enPassant = -1;
    halfmoves++;
    turn ^= 8;
    toggle(1000);
  }

  public function unmakeNull():Void
  {
    undoMove.pop();
    undoCaptured.pop();
    final state:Int = undoState.pop() ?? 0;
    hashA = undoHashA.pop() ?? 0;
    hashB = undoHashB.pop() ?? 0;
    turn ^= 8;
    enPassant = ((state >> 4) & 127) - 1;
    halfmoves = state >> 11;
  }

  public function isAttacked(square:Int, by:Int):Bool
  {
    final file:Int = square & 7;
    final pawnRow:Int = by == WHITE ? square - 8 : square + 8;
    if (pawnRow >= 0 && pawnRow < 64)
    {
      final pawn:Int = PAWN | by;
      if (file > 0 && squares[pawnRow - 1] == pawn) return true;
      if (file < 7 && squares[pawnRow + 1] == pawn) return true;
    }
    final knight:Int = KNIGHT | by;
    for (target in KNIGHT_TARGETS[square])
      if (squares[target] == knight) return true;
    final king:Int = KING | by;
    for (target in KING_TARGETS[square])
      if (squares[target] == king) return true;
    final lines:Array<Array<Int>> = RAYS[square];
    final queen:Int = QUEEN | by;
    for (direction in 0...8)
    {
      final slider:Int = (direction < 4 ? ROOK : BISHOP) | by;
      for (target in lines[direction])
      {
        final piece:Int = squares[target];
        if (piece == EMPTY) continue;
        if (piece == slider || piece == queen) return true;
        break;
      }
    }
    return false;
  }

  public inline function inCheck():Bool
  {
    return isAttacked(kings[turn >> 3], turn ^ 8);
  }

  public inline function leftKingInCheck():Bool
  {
    return isAttacked(kings[(turn ^ 8) >> 3], turn);
  }

  public function pseudoMoves(output:Array<ChessMove>, capturesOnly:Bool = false):Void
  {
    final color:Int = turn;
    for (from in 0...64)
    {
      final piece:Int = squares[from];
      if (piece == EMPTY || piece & 8 != color) continue;
      switch (piece & 7)
      {
        case PAWN:
          pawnMoves(from, color, output, capturesOnly);
        case KNIGHT:
          stepMoves(from, KNIGHT_TARGETS[from], color, output, capturesOnly);
        case BISHOP:
          rayMoves(from, 4, 8, color, output, capturesOnly);
        case ROOK:
          rayMoves(from, 0, 4, color, output, capturesOnly);
        case QUEEN:
          rayMoves(from, 0, 8, color, output, capturesOnly);
        case KING:
          stepMoves(from, KING_TARGETS[from], color, output, capturesOnly);
          if (!capturesOnly) castleMoves(from, color, output);
        default:
      }
    }
  }

  function stepMoves(from:Int, targets:Array<Int>, color:Int, output:Array<ChessMove>, capturesOnly:Bool):Void
  {
    for (to in targets)
    {
      final target:Int = squares[to];
      if (target == EMPTY)
      {
        if (!capturesOnly) output.push(new ChessMove(from, to));
      }
      else if (target & 8 != color) output.push(new ChessMove(from, to, 0, ChessMove.FLAG_CAPTURE));
    }
  }

  function rayMoves(from:Int, first:Int, last:Int, color:Int, output:Array<ChessMove>, capturesOnly:Bool):Void
  {
    final lines:Array<Array<Int>> = RAYS[from];
    for (direction in first...last)
    {
      for (to in lines[direction])
      {
        final target:Int = squares[to];
        if (target == EMPTY)
        {
          if (!capturesOnly) output.push(new ChessMove(from, to));
          continue;
        }
        if (target & 8 != color) output.push(new ChessMove(from, to, 0, ChessMove.FLAG_CAPTURE));
        break;
      }
    }
  }

  function pawnMoves(from:Int, color:Int, output:Array<ChessMove>, capturesOnly:Bool):Void
  {
    final forward:Int = color == WHITE ? 8 : -8;
    final file:Int = from & 7;
    final rank:Int = from >> 3;
    final last:Bool = rank == (color == WHITE ? 6 : 1);
    final ahead:Int = from + forward;
    if (squares[ahead] == EMPTY)
    {
      if (last) promotions(from, ahead, 0, output);
      else if (!capturesOnly)
      {
        output.push(new ChessMove(from, ahead));
        if (rank == (color == WHITE ? 1 : 6) && squares[ahead + forward] == EMPTY) output.push(new ChessMove(from, ahead + forward, 0, ChessMove.FLAG_DOUBLE));
      }
    }
    for (side in 0...2)
    {
      if (side == 0 ? file == 0 : file == 7) continue;
      final to:Int = ahead + (side == 0 ? -1 : 1);
      final target:Int = squares[to];
      if (target != EMPTY && target & 8 != color)
      {
        if (last) promotions(from, to, ChessMove.FLAG_CAPTURE, output);
        else
          output.push(new ChessMove(from, to, 0, ChessMove.FLAG_CAPTURE));
      }
      else if (to == enPassant) output.push(new ChessMove(from, to, 0, ChessMove.FLAG_CAPTURE | ChessMove.FLAG_EN_PASSANT));
    }
  }

  inline function promotions(from:Int, to:Int, flags:Int, output:Array<ChessMove>):Void
  {
    output.push(new ChessMove(from, to, QUEEN, flags));
    output.push(new ChessMove(from, to, KNIGHT, flags));
    output.push(new ChessMove(from, to, ROOK, flags));
    output.push(new ChessMove(from, to, BISHOP, flags));
  }

  function castleMoves(from:Int, color:Int, output:Array<ChessMove>):Void
  {
    final rights:Int = color == WHITE ? castling & 3 : castling >> 2;
    if (rights == 0) return;
    final enemy:Int = color ^ 8;
    if (isAttacked(from, enemy)) return;
    if (rights & 1 != 0 && squares[from + 1] == EMPTY && squares[from + 2] == EMPTY && !isAttacked(from + 1, enemy)) output.push(new ChessMove(from, from + 2, 0,
      ChessMove.FLAG_CASTLE));
    if (rights & 2 != 0 && squares[from - 1] == EMPTY && squares[from - 2] == EMPTY && squares[from - 3] == EMPTY && !isAttacked(from - 1, enemy)) output.push(new ChessMove(from,
      from - 2, 0, ChessMove.FLAG_CASTLE));
  }

  public function legalMoves(?from:Int):Array<ChessMove>
  {
    final pseudo:Array<ChessMove> = [];
    pseudoMoves(pseudo);
    final result:Array<ChessMove> = [];
    for (move in pseudo)
    {
      if (from != null && move.from != from) continue;
      make(move);
      if (!leftKingInCheck()) result.push(move);
      unmake();
    }
    return result;
  }

  public function hasLegalMove():Bool
  {
    final pseudo:Array<ChessMove> = [];
    pseudoMoves(pseudo);
    for (move in pseudo)
    {
      make(move);
      final legal:Bool = !leftKingInCheck();
      unmake();
      if (legal) return true;
    }
    return false;
  }

  public function findMove(uci:String):ChessMove
  {
    for (move in legalMoves())
      if (move.toUci() == uci) return move;
    return ChessMove.NONE;
  }

  public function repetitions():Int
  {
    var count:Int = 1;
    var left:Int = halfmoves;
    var i:Int = undoHashA.length - 1;
    while (i >= 0 && left > 0)
    {
      if (undoHashA[i] == hashA && undoHashB[i] == hashB) count++;
      i--;
      left--;
    }
    i = pastA.length - 1;
    while (i >= 0 && left > 0)
    {
      if (pastA[i] == hashA && pastB[i] == hashB) count++;
      i--;
      left--;
    }
    return count;
  }

  public function insufficientMaterial():Bool
  {
    var knights:Int = 0;
    var lightBishops:Int = 0;
    var darkBishops:Int = 0;
    for (square in 0...64)
    {
      switch (squares[square] & 7)
      {
        case PAWN | ROOK | QUEEN:
          return false;
        case KNIGHT:
          knights++;
        case BISHOP:
          if (isLight(square)) lightBishops++;
          else
            darkBishops++;
        default:
      }
    }
    if (knights + lightBishops + darkBishops <= 1) return true;
    return knights == 0 && (lightBishops == 0 || darkBishops == 0);
  }

  public function toSan(move:ChessMove):String
  {
    if (move == ChessMove.NONE) return '';
    var text:String;
    final piece:Int = squares[move.from] & 7;
    if (move.isCastle) text = move.to > move.from ? 'O-O' : 'O-O-O';
    else
    {
      if (piece == PAWN) text = move.isCapture ? 'abcdefgh'.charAt(move.from & 7) : '';
      else
      {
        text = LETTERS.charAt(piece).toUpperCase();
        var sameFile:Bool = false;
        var sameRank:Bool = false;
        var ambiguous:Bool = false;
        for (other in legalMoves())
        {
          if (other.to != move.to || other.from == move.from || squares[other.from] & 7 != piece) continue;
          ambiguous = true;
          if (other.from & 7 == move.from & 7) sameFile = true;
          if (other.from >> 3 == move.from >> 3) sameRank = true;
        }
        if (ambiguous)
        {
          final name:String = squareName(move.from);
          text += !sameFile ? name.charAt(0) : (!sameRank ? name.charAt(1) : name);
        }
      }
      if (move.isCapture) text += 'x';
      text += squareName(move.to);
      if (move.promotion != 0) text += '=' + LETTERS.charAt(move.promotion).toUpperCase();
    }
    make(move);
    if (inCheck()) text += hasLegalMove() ? '+' : '#';
    unmake();
    return text;
  }

  public function perft(depth:Int):Int
  {
    final moves:Array<ChessMove> = [];
    pseudoMoves(moves);
    var nodes:Int = 0;
    for (move in moves)
    {
      make(move);
      if (!leftKingInCheck()) nodes += depth <= 1 ? 1 : perft(depth - 1);
      unmake();
    }
    return nodes;
  }
}
