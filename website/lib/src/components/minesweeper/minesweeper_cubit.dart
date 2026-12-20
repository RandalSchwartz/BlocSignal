import 'dart:convert';
import 'dart:math';

import 'package:bloc_signals_hydrate/bloc_signals_hydrate.dart';
import 'package:blocsignal_website/src/cubits/web_local_storage_hydrated_storage.dart';
import 'package:blocsignal_website/src/cubits/web_storage_bridge_stub.dart'
    if (dart.library.js_interop) 'package:blocsignal_website/src/cubits/web_storage_bridge_web.dart';
import 'package:meta/meta.dart';

enum Difficulty({
  required final int rows,
  required final int cols,
  required final int mines,
  required final String name,
}) {
  beginner(rows: 9, cols: 9, mines: 10, name: 'Beginner'),
  intermediate(rows: 12, cols: 12, mines: 20, name: 'Intermediate'),
  expert(rows: 16, cols: 16, mines: 40, name: 'Expert'),
}

enum GameStatus() {
  initial,
  playing,
  won,
  lost,
}

List<List<MinesweeperCell>> _freezeBoard(List<List<MinesweeperCell>> board) =>
    List<List<MinesweeperCell>>.unmodifiable(
      board.map(List<MinesweeperCell>.unmodifiable),
    );

@immutable
class const MinesweeperCell({
  required final int row,
  required final int col,
  final bool hasMine = false,
  final bool isRevealed = false,
  final bool isFlagged = false,
  final int adjacentMines = 0,
}) {
  factory fromJson(Map<String, dynamic> json) {
    final cell = tryFromJson(json);
    if (cell == null) {
      throw const FormatException('Invalid MinesweeperCell JSON');
    }
    return cell;
  }

  static MinesweeperCell? tryFromJson(dynamic json) {
    if (json is! Map) return null;
    final row = json['row'];
    final col = json['col'];
    final hasMine = json['hasMine'];
    final isRevealed = json['isRevealed'];
    final isFlagged = json['isFlagged'];
    final adjacentMines = json['adjacentMines'];
    if (row is! int ||
        col is! int ||
        hasMine is! bool ||
        isRevealed is! bool ||
        isFlagged is! bool ||
        adjacentMines is! int) {
      return null;
    }
    return MinesweeperCell(
      row: row,
      col: col,
      hasMine: hasMine,
      isRevealed: isRevealed,
      isFlagged: isFlagged,
      adjacentMines: adjacentMines,
    );
  }

  MinesweeperCell copyWith({
    bool? hasMine,
    bool? isRevealed,
    bool? isFlagged,
    int? adjacentMines,
  }) {
    return MinesweeperCell(
      row: row,
      col: col,
      hasMine: hasMine ?? this.hasMine,
      isRevealed: isRevealed ?? this.isRevealed,
      isFlagged: isFlagged ?? this.isFlagged,
      adjacentMines: adjacentMines ?? this.adjacentMines,
    );
  }

  Map<String, dynamic> toJson() => {
    'row': row,
    'col': col,
    'hasMine': hasMine,
    'isRevealed': isRevealed,
    'isFlagged': isFlagged,
    'adjacentMines': adjacentMines,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MinesweeperCell &&
          other.row == row &&
          other.col == col &&
          other.hasMine == hasMine &&
          other.isRevealed == isRevealed &&
          other.isFlagged == isFlagged &&
          other.adjacentMines == adjacentMines;

  @override
  int get hashCode =>
      Object.hash(row, col, hasMine, isRevealed, isFlagged, adjacentMines);
}

/// Immutable snapshot of a Minesweeper game board and metadata.
///
/// Direct callers constructing [MinesweeperState] must supply unmodifiable
/// board lists; prefer [copyWith] or [tryFromJson] to preserve immutability.
@immutable
class const MinesweeperState({
  required final Difficulty difficulty,
  required final List<List<MinesweeperCell>> board,
  required final GameStatus status,
  required final int minesRemaining,
  required final int timerSeconds,
  required final int seed,
}) {
  factory fromJson(Map<String, dynamic> json) {
    final state = tryFromJson(json);
    if (state == null) {
      throw const FormatException('Invalid MinesweeperState JSON');
    }
    return state;
  }

  static MinesweeperState? tryFromJson(dynamic json) {
    if (json is! Map) return null;
    final rawDiff = json['difficulty'];
    final rawStatus = json['status'];
    final rawBoard = json['board'];
    final minesRemaining = json['minesRemaining'];
    final timerSeconds = json['timerSeconds'];
    final seed = json['seed'];
    if (rawDiff is! String ||
        rawStatus is! String ||
        rawBoard is! List ||
        minesRemaining is! int ||
        timerSeconds is! int ||
        seed is! int) {
      return null;
    }

    Difficulty? diff;
    for (final candidate in Difficulty.values) {
      if (candidate.name == rawDiff) {
        diff = candidate;
        break;
      }
    }
    if (diff == null) return null;

    GameStatus? status;
    for (final candidate in GameStatus.values) {
      if (candidate.name == rawStatus) {
        status = candidate;
        break;
      }
    }
    if (status == null) return null;

    if (rawBoard.length != diff.rows) return null;
    final board = <List<MinesweeperCell>>[];
    for (var r = 0; r < rawBoard.length; r++) {
      final rawRow = rawBoard[r];
      if (rawRow is! List || rawRow.length != diff.cols) return null;
      final row = <MinesweeperCell>[];
      for (var c = 0; c < rawRow.length; c++) {
        final cell = MinesweeperCell.tryFromJson(rawRow[c]);
        if (cell == null ||
            cell.row != r ||
            cell.col != c ||
            cell.adjacentMines < 0 ||
            cell.adjacentMines > 8) {
          return null;
        }
        row.add(cell);
      }
      board.add(row);
    }

    return MinesweeperState(
      difficulty: diff,
      board: _freezeBoard(board),
      status: status,
      minesRemaining: minesRemaining,
      timerSeconds: timerSeconds,
      seed: seed,
    );
  }

  MinesweeperState copyWith({
    Difficulty? difficulty,
    List<List<MinesweeperCell>>? board,
    GameStatus? status,
    int? minesRemaining,
    int? timerSeconds,
    int? seed,
  }) {
    return MinesweeperState(
      difficulty: difficulty ?? this.difficulty,
      board: board == null ? this.board : _freezeBoard(board),
      status: status ?? this.status,
      minesRemaining: minesRemaining ?? this.minesRemaining,
      timerSeconds: timerSeconds ?? this.timerSeconds,
      seed: seed ?? this.seed,
    );
  }

  Map<String, dynamic> toJson() => {
    'difficulty': difficulty.name,
    'board': board
        .map((row) => row.map((cell) => cell.toJson()).toList())
        .toList(),
    'status': status.name,
    'minesRemaining': minesRemaining,
    'timerSeconds': timerSeconds,
    'seed': seed,
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! MinesweeperState ||
        other.difficulty != difficulty ||
        other.status != status ||
        other.minesRemaining != minesRemaining ||
        other.timerSeconds != timerSeconds ||
        other.seed != seed ||
        other.board.length != board.length) {
      return false;
    }
    for (var r = 0; r < board.length; r++) {
      final row = board[r];
      final otherRow = other.board[r];
      if (row.length != otherRow.length) return false;
      for (var c = 0; c < row.length; c++) {
        if (row[c] != otherRow[c]) return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    difficulty,
    status,
    minesRemaining,
    timerSeconds,
    seed,
    Object.hashAll(board.map(Object.hashAll)),
  );
}

class MinesweeperCubit._(
  HydratedStorage storage, {
  Difficulty difficulty = Difficulty.beginner,
  int? seed,
}) extends HydratedCubitSignal<MinesweeperState> {
  /// Creates a [MinesweeperCubit] backed by browser `localStorage` via
  /// [WebLocalStorageHydratedStorage].
  factory({Difficulty difficulty = Difficulty.beginner}) {
    final bridge = WebStorageBridge();
    final storage = WebLocalStorageHydratedStorage(bridge);
    _migrateLegacyState(bridge, storage);
    return MinesweeperCubit._(storage, difficulty: difficulty);
  }

  /// Creates a [MinesweeperCubit] with explicit [storage] and optional
  /// [bridge], [difficulty], and [seed] dependencies for testing.
  @visibleForTesting
  factory withDependencies({
    required HydratedStorage storage,
    WebStorageBridge? bridge,
    Difficulty difficulty = Difficulty.beginner,
    int? seed,
  }) {
    if (bridge != null && storage is WebLocalStorageHydratedStorage) {
      _migrateLegacyState(bridge, storage);
    }
    return MinesweeperCubit._(storage, difficulty: difficulty, seed: seed);
  }

  this
    : super(
        initialState: _generateNewGame(difficulty: difficulty, seed: seed),
        storage: storage,
      );

  static const _storagePrefix = 'MinesweeperCubit';
  static const _legacyStorageKey = 'blocsignal_minesweeper_state';

  static void _migrateLegacyState(
    WebStorageBridge bridge,
    WebLocalStorageHydratedStorage storage,
  ) {
    final String? rawLegacy;
    try {
      rawLegacy = bridge.readStorage(_legacyStorageKey);
    } on Object catch (error) {
      // SCAR-ERR-02: Justified exception: JS interop `localStorage.getItem` can
      // throw non-Dart DOMException/SecurityError objects on restricted origins.
      if (error is Error) rethrow;
      return;
    }
    if (rawLegacy == null || rawLegacy.isEmpty) return;

    // Skip migration if the new hydrated key already exists or throws so
    // HydratedMixin.initHydratedState handles corrupt new-key JSON via onError.
    final Object? existing;
    try {
      existing = storage.read(_storagePrefix);
    } on Object catch (error) {
      // SCAR-ERR-02: Justified exception: storage.read wraps JS interop
      // `localStorage` access which may throw non-Dart DOMException objects.
      if (error is Error) rethrow;
      return;
    }
    if (existing != null) return;

    final MinesweeperState? migrated;
    try {
      final decoded = jsonDecode(rawLegacy);
      migrated = MinesweeperState.tryFromJson(decoded);
    } on FormatException catch (_) {
      return;
    }
    if (migrated == null) return;

    try {
      storage.write(_storagePrefix, migrated.toJson());
      // Only remove the legacy key after confirming persistence succeeded.
      if (storage.read(_storagePrefix) != null) {
        bridge.removeStorage(_legacyStorageKey);
      }
    } on Object catch (error) {
      // SCAR-ERR-02: Justified exception: JS interop `localStorage.setItem` /
      // `removeItem` may throw non-Dart DOMException (such as
      // QuotaExceededError or SecurityError).
      if (error is Error) rethrow;
    }
  }

  @override
  String get storagePrefix => _storagePrefix;

  @override
  MinesweeperState? fromJson(dynamic json) =>
      MinesweeperState.tryFromJson(json);

  @override
  Map<String, dynamic> toJson(MinesweeperState state) => state.toJson();

  static MinesweeperState _generateNewGame({
    required Difficulty difficulty,
    int? seed,
  }) {
    final currentSeed = seed ?? Random().nextInt(1000000);
    final rand = Random(currentSeed);

    final board = List.generate(
      difficulty.rows,
      (r) => List.generate(
        difficulty.cols,
        (c) => MinesweeperCell(row: r, col: c),
      ),
    );

    var placed = 0;
    while (placed < difficulty.mines) {
      final r = rand.nextInt(difficulty.rows);
      final c = rand.nextInt(difficulty.cols);
      if (!board[r][c].hasMine) {
        board[r][c] = board[r][c].copyWith(hasMine: true);
        placed++;
      }
    }

    for (var r = 0; r < difficulty.rows; r++) {
      for (var c = 0; c < difficulty.cols; c++) {
        if (!board[r][c].hasMine) {
          var count = 0;
          for (var dr = -1; dr <= 1; dr++) {
            for (var dc = -1; dc <= 1; dc++) {
              if (dr == 0 && dc == 0) continue;
              final nr = r + dr;
              final nc = c + dc;
              if (nr >= 0 &&
                  nr < difficulty.rows &&
                  nc >= 0 &&
                  nc < difficulty.cols &&
                  board[nr][nc].hasMine) {
                count++;
              }
            }
          }
          board[r][c] = board[r][c].copyWith(adjacentMines: count);
        }
      }
    }

    return MinesweeperState(
      difficulty: difficulty,
      board: _freezeBoard(board),
      status: GameStatus.initial,
      minesRemaining: difficulty.mines,
      timerSeconds: 0,
      seed: currentSeed,
    );
  }

  void resetGame({Difficulty? difficulty, int? seed}) {
    if (isClosed) return;
    final diff = difficulty ?? stateValue.difficulty;
    final newState = _generateNewGame(difficulty: diff, seed: seed);
    emit(newState);
  }

  void revealCell(int row, int col) {
    if (isClosed ||
        stateValue.status == GameStatus.won ||
        stateValue.status == GameStatus.lost) {
      return;
    }

    final cell = stateValue.board[row][col];
    final newBoard = stateValue.board
        .map((r) => r.map((c) => c).toList())
        .toList();

    // 1. Chording support for already revealed cells with adjacent mines
    if (cell.isRevealed && cell.adjacentMines > 0) {
      var flaggedCount = 0;
      for (var dr = -1; dr <= 1; dr++) {
        for (var dc = -1; dc <= 1; dc++) {
          if (dr == 0 && dc == 0) continue;
          final nr = row + dr;
          final nc = col + dc;
          if (nr >= 0 &&
              nr < stateValue.difficulty.rows &&
              nc >= 0 &&
              nc < stateValue.difficulty.cols) {
            if (newBoard[nr][nc].isFlagged) flaggedCount++;
          }
        }
      }

      if (flaggedCount == cell.adjacentMines) {
        var hitMine = false;
        void floodFill(int r, int c) {
          if (r < 0 ||
              r >= stateValue.difficulty.rows ||
              c < 0 ||
              c >= stateValue.difficulty.cols) {
            return;
          }
          final target = newBoard[r][c];
          if (target.isRevealed || target.isFlagged) return;

          newBoard[r][c] = target.copyWith(isRevealed: true);

          if (target.hasMine) {
            hitMine = true;
            return;
          }

          if (target.adjacentMines == 0) {
            for (var dr = -1; dr <= 1; dr++) {
              for (var dc = -1; dc <= 1; dc++) {
                if (dr == 0 && dc == 0) continue;
                floodFill(r + dr, c + dc);
              }
            }
          }
        }

        for (var dr = -1; dr <= 1; dr++) {
          for (var dc = -1; dc <= 1; dc++) {
            if (dr == 0 && dc == 0) continue;
            final nr = row + dr;
            final nc = col + dc;
            if (nr >= 0 &&
                nr < stateValue.difficulty.rows &&
                nc >= 0 &&
                nc < stateValue.difficulty.cols) {
              if (!newBoard[nr][nc].isFlagged && !newBoard[nr][nc].isRevealed) {
                floodFill(nr, nc);
              }
            }
          }
        }

        if (hitMine) {
          for (var r = 0; r < stateValue.difficulty.rows; r++) {
            for (var c = 0; c < stateValue.difficulty.cols; c++) {
              if (newBoard[r][c].hasMine) {
                newBoard[r][c] = newBoard[r][c].copyWith(isRevealed: true);
              }
            }
          }
        }

        var hasWon = true;
        for (var r = 0; r < stateValue.difficulty.rows; r++) {
          for (var c = 0; c < stateValue.difficulty.cols; c++) {
            if (!newBoard[r][c].hasMine && !newBoard[r][c].isRevealed) {
              hasWon = false;
              break;
            }
          }
        }

        final nextStatus = hitMine
            ? GameStatus.lost
            : (hasWon ? GameStatus.won : GameStatus.playing);
        final newState = stateValue.copyWith(
          board: _freezeBoard(newBoard),
          status: nextStatus,
        );
        emit(newState);
      }
      return;
    }

    if (cell.isRevealed || cell.isFlagged) return;

    // 2. First-click Mine Safety: Move mine if click #1 lands on a mine
    if (stateValue.status == GameStatus.initial && cell.hasMine) {
      newBoard[row][col] = cell.copyWith(hasMine: false);
      // Move mine to first non-mine cell
      outerLoop:
      for (var r = 0; r < stateValue.difficulty.rows; r++) {
        for (var c = 0; c < stateValue.difficulty.cols; c++) {
          if ((r != row || c != col) && !newBoard[r][c].hasMine) {
            newBoard[r][c] = newBoard[r][c].copyWith(hasMine: true);
            break outerLoop;
          }
        }
      }
      // Recalculate adjacent mines for all cells
      for (var r = 0; r < stateValue.difficulty.rows; r++) {
        for (var c = 0; c < stateValue.difficulty.cols; c++) {
          if (!newBoard[r][c].hasMine) {
            var count = 0;
            for (var dr = -1; dr <= 1; dr++) {
              for (var dc = -1; dc <= 1; dc++) {
                if (dr == 0 && dc == 0) continue;
                final nr = r + dr;
                final nc = c + dc;
                if (nr >= 0 &&
                    nr < stateValue.difficulty.rows &&
                    nc >= 0 &&
                    nc < stateValue.difficulty.cols &&
                    newBoard[nr][nc].hasMine) {
                  count++;
                }
              }
            }
            newBoard[r][c] = newBoard[r][c].copyWith(adjacentMines: count);
          }
        }
      }
    }

    // 3. Normal Cell Reveal
    final targetCell = newBoard[row][col];
    if (targetCell.hasMine) {
      for (var r = 0; r < stateValue.difficulty.rows; r++) {
        for (var c = 0; c < stateValue.difficulty.cols; c++) {
          if (newBoard[r][c].hasMine) {
            newBoard[r][c] = newBoard[r][c].copyWith(isRevealed: true);
          }
        }
      }
      final newState = stateValue.copyWith(
        board: _freezeBoard(newBoard),
        status: GameStatus.lost,
      );
      emit(newState);
      return;
    }

    void floodFill(int r, int c) {
      if (r < 0 ||
          r >= stateValue.difficulty.rows ||
          c < 0 ||
          c >= stateValue.difficulty.cols) {
        return;
      }
      final target = newBoard[r][c];
      if (target.isRevealed || target.isFlagged || target.hasMine) return;

      newBoard[r][c] = target.copyWith(isRevealed: true);

      if (target.adjacentMines == 0) {
        for (var dr = -1; dr <= 1; dr++) {
          for (var dc = -1; dc <= 1; dc++) {
            if (dr == 0 && dc == 0) continue;
            floodFill(r + dr, c + dc);
          }
        }
      }
    }

    floodFill(row, col);

    var hasWon = true;
    for (var r = 0; r < stateValue.difficulty.rows; r++) {
      for (var c = 0; c < stateValue.difficulty.cols; c++) {
        if (!newBoard[r][c].hasMine && !newBoard[r][c].isRevealed) {
          hasWon = false;
          break;
        }
      }
    }

    final nextStatus = hasWon ? GameStatus.won : GameStatus.playing;
    final newState = stateValue.copyWith(
      board: _freezeBoard(newBoard),
      status: nextStatus,
    );
    emit(newState);
  }

  void toggleFlag(int row, int col) {
    if (isClosed ||
        stateValue.status == GameStatus.won ||
        stateValue.status == GameStatus.lost) {
      return;
    }

    final cell = stateValue.board[row][col];
    if (cell.isRevealed) return;

    final newBoard = stateValue.board
        .map((r) => r.map((c) => c).toList())
        .toList();
    final newFlagged = !cell.isFlagged;
    newBoard[row][col] = cell.copyWith(isFlagged: newFlagged);

    final delta = newFlagged ? -1 : 1;
    final newState = stateValue.copyWith(
      board: _freezeBoard(newBoard),
      minesRemaining: stateValue.minesRemaining + delta,
      status: GameStatus.playing,
    );
    emit(newState);
  }

  String generatePasscode() {
    final payload = '${stateValue.difficulty.name}:${stateValue.seed}';
    return base64Url.encode(utf8.encode(payload));
  }

  bool loadPasscode(String code) {
    if (isClosed) return false;
    try {
      final decoded = utf8.decode(base64Url.decode(code.trim()));
      final parts = decoded.split(':');
      if (parts.length != 2) return false;
      final diffName = parts[0];
      final seed = int.parse(parts[1]);
      final diff = Difficulty.values.firstWhere(
        (d) => d.name == diffName,
        orElse: () => Difficulty.beginner,
      );
      resetGame(difficulty: diff, seed: seed);
      return true;
    } on FormatException catch (_) {
      return false;
    }
  }
}
