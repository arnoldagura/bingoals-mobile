import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/boards_api.dart';
import '../cache/local_cache.dart';
import '../models/models.dart';
import 'auth_provider.dart';

final _userIdProvider = Provider<String?>(
  (ref) => ref.watch(authProvider.select((auth) => auth.user?.id)),
);

final boardSummariesProvider =
    AsyncNotifierProvider<BoardSummariesNotifier, List<BoardSummary>>(
      BoardSummariesNotifier.new,
    );

final boardDetailProvider =
    AsyncNotifierProvider.family<BoardNotifier, Board, String>(
      BoardNotifier.new,
    );

/// The board list: the saved copy first, then the server's.
class BoardSummariesNotifier extends AsyncNotifier<List<BoardSummary>> {
  /// Goes up whenever the list changes on this device.
  int _revision = 0;

  /// Goes up with every refresh; only the newest one counts.
  int _request = 0;

  LocalCache get _cache => ref.read(localCacheProvider);

  @override
  Future<List<BoardSummary>> build() async {
    final request = ++_request;
    final userId = ref.watch(_userIdProvider);
    if (userId == null) return [];

    final saved = _cache.readSummaries();
    if (saved != null) {
      unawaited(Future.microtask(refresh));
      return saved;
    }
    final boards = await ref.read(boardsApiProvider).getBoards();
    if (request == _request && userId == ref.read(_userIdProvider)) {
      await _cache.writeSummaries(boards);
    }
    return boards;
  }

  /// Returns false if the server could not be reached.
  Future<bool> refresh() async {
    final request = ++_request;
    final userId = ref.read(_userIdProvider);
    if (userId == null) return false;
    try {
      final revision = _revision;
      var boards = await ref.read(boardsApiProvider).getBoards();
      if (revision != _revision) {
        // Something changed here meanwhile, so that answer is out of date.
        boards = await ref.read(boardsApiProvider).getBoards();
      }
      if (request != _request || userId != ref.read(_userIdProvider)) {
        return true;
      }
      state = AsyncData(boards);
      await _cache.writeSummaries(boards);
      return true;
    } on DioException catch (e) {
      debugPrint('Could not refresh boards: ${e.type}');
      if (request == _request && !state.hasValue) {
        state = AsyncError(e, e.stackTrace);
      }
      return false;
    }
  }

  /// Keeps the list in step with a board that just changed on this device.
  void showBoard(Board board) {
    final boards = state.valueOrNull;
    if (boards == null || !boards.any((b) => b.id == board.id)) return;
    _revision++;
    state = AsyncData([
      for (final b in boards)
        b.id == board.id ? BoardSummary.fromBoard(board) : b,
    ]);
  }

  Future<void> save() async {
    final boards = state.valueOrNull;
    if (boards != null) await _cache.writeSummaries(boards);
  }
}

class _Change {
  final Board Function(Board) apply;
  const _Change(this.apply);
}

/// One board. What is on screen is always the last version confirmed by the
/// server plus the changes still being sent, so changes show at once and a
/// failed one disappears without touching the others.
class BoardNotifier extends FamilyAsyncNotifier<Board, String> {
  Board? _confirmed;
  List<_Change> _pending = const [];
  Future<void> _queue = Future.value();

  /// Goes up when a change is settled: anything fetched before is out of date.
  int _revision = 0;

  /// Goes up on every rebuild. Together with the user it tells whether an
  /// answer still belongs on this screen and may be saved.
  int _rebuilds = 0;

  (int, String?) get _session => (_rebuilds, ref.read(_userIdProvider));

  LocalCache get _cache => ref.read(localCacheProvider);
  BoardsApi get _api => ref.read(boardsApiProvider);

  @override
  Future<Board> build(String arg) async {
    _rebuilds++;
    _confirmed = null;
    _pending = const [];
    if (ref.watch(_userIdProvider) == null) throw StateError('Signed out');

    final saved = _cache.readBoard(arg);
    if (saved != null) {
      _confirmed = saved;
      unawaited(Future.microtask(refresh));
      return saved;
    }
    final session = _session;
    final fetched = await _api.getBoard(arg);
    if (session != _session) return fetched;
    _confirmed ??= fetched;
    await _cache.writeBoard(_confirmed!);
    return _visible!;
  }

  Board? get _visible {
    final confirmed = _confirmed;
    if (confirmed == null) return null;
    return _pending.fold<Board>(confirmed, (b, change) => change.apply(b));
  }

  /// Returns false if the server could not be reached.
  Future<bool> refresh() async {
    final session = _session;
    final revision = _revision;
    try {
      final board = await _api.getBoard(arg);
      if (session != _session || revision != _revision) return true;
      _confirmed = board;
      _show();
      await _cache.writeBoard(board);
      return true;
    } on DioException catch (e) {
      if (session != _session) return false;
      final status = e.response?.statusCode;
      if (status == 404 || status == 403) {
        // Deleted, or the user was removed from it.
        await _cache.removeBoard(arg);
        state = AsyncError<Board>(e, e.stackTrace);
      }
      debugPrint('Could not refresh board: ${e.type}');
      return false;
    }
  }

  /// Shows [apply] immediately and sends the change. Changes to a board are
  /// sent one at a time, in the order they were made. Throws if it fails, after
  /// taking the change back off the screen.
  Future<T> change<T>(
    Board Function(Board) apply,
    Future<T> Function() send,
  ) async {
    final session = _session;
    final change = _Change(apply);
    _pending = [..._pending, change];
    _show();

    final previous = _queue;
    final finished = Completer<void>();
    _queue = finished.future;
    await previous;

    try {
      final result = await send();
      if (session == _session) _settle(change, succeeded: true);
      return result;
    } catch (_) {
      if (session == _session) _settle(change, succeeded: false);
      rethrow;
    } finally {
      finished.complete();
    }
  }

  void _settle(_Change change, {required bool succeeded}) {
    _revision++;
    final confirmed = _confirmed;
    if (succeeded && confirmed != null) _confirmed = change.apply(confirmed);
    _pending = [
      for (final c in _pending)
        if (!identical(c, change)) c,
    ];
    _show();
    if (_pending.isNotEmpty) return;

    if (_confirmed != null) unawaited(_cache.writeBoard(_confirmed!));
    unawaited(ref.read(boardSummariesProvider.notifier).save());
    unawaited(refresh());
  }

  void _show() {
    final board = _visible;
    if (board == null) return;
    state = AsyncData(board);
    ref.read(boardSummariesProvider.notifier).showBoard(board);
  }
}
