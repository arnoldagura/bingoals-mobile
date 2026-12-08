import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../models/board.dart';

/// Overridden in main() once storage is open. Without it the app still works,
/// it just has nothing saved on the device.
final localCacheProvider = Provider<LocalCache>((ref) => const LocalCache());

/// Boards and preferences saved on the device so the app opens instantly.
/// Boards are encrypted; preferences are not sensitive.
class LocalCache {
  final Box<String>? _boards;
  final Box<String>? _preferences;

  const LocalCache({Box<String>? boards, Box<String>? preferences})
    : _boards = boards,
      _preferences = preferences;

  static const _encryptionKeyName = 'cache_encryption_key';
  static const _summariesKey = 'summaries';
  static const _themeKey = 'theme';

  static String _boardKey(String id) => 'board:$id';

  static Future<LocalCache> open(FlutterSecureStorage secureStorage) async {
    await Hive.initFlutter();
    return LocalCache(
      boards: await _openBoards(secureStorage),
      preferences: await _openBox('preferences'),
    );
  }

  static Future<Box<String>?> _openBoards(
    FlutterSecureStorage secureStorage,
  ) async {
    try {
      var key = await secureStorage.read(key: _encryptionKeyName);
      if (key == null) {
        key = base64Encode(Hive.generateSecureKey());
        await secureStorage.write(key: _encryptionKeyName, value: key);
      }
      return _openBox('boards', cipher: HiveAesCipher(base64Decode(key)));
    } catch (e) {
      debugPrint('Board cache unavailable: $e');
      return null;
    }
  }

  static Future<Box<String>?> _openBox(
    String name, {
    HiveAesCipher? cipher,
  }) async {
    try {
      return await Hive.openBox<String>(name, encryptionCipher: cipher);
    } catch (_) {
      // Unreadable, e.g. the key was lost in a device restore. The server has
      // the real data, so start again with an empty box.
      try {
        await Hive.deleteBoxFromDisk(name);
        return await Hive.openBox<String>(name, encryptionCipher: cipher);
      } catch (e) {
        debugPrint('Cache "$name" unavailable: $e');
        return null;
      }
    }
  }

  List<BoardSummary>? readSummaries() => _read(
    _summariesKey,
    (json) => (json as List)
        .map((b) => BoardSummary.fromJson(b as Map<String, dynamic>))
        .toList(),
  );

  Future<void> writeSummaries(List<BoardSummary> boards) =>
      _write(_summariesKey, boards.map((b) => b.toJson()).toList());

  Board? readBoard(String id) => _read(
    _boardKey(id),
    (json) => Board.fromJson(json as Map<String, dynamic>),
  );

  Future<void> writeBoard(Board board) =>
      _write(_boardKey(board.id), board.toJson());

  Future<void> removeBoard(String id) async => _boards?.delete(_boardKey(id));

  /// Removes everything that belongs to the signed-in user.
  Future<void> clearBoards() async => _boards?.clear();

  String? readTheme() => _preferences?.get(_themeKey);

  Future<void> writeTheme(String name) async =>
      _preferences?.put(_themeKey, name);

  T? _read<T>(String key, T Function(Object? json) parse) {
    final raw = _boards?.get(key);
    if (raw == null) return null;
    try {
      return parse(jsonDecode(raw));
    } catch (_) {
      return null; // Saved by an older app version; the server copy replaces it.
    }
  }

  Future<void> _write(String key, Object json) async =>
      _boards?.put(key, jsonEncode(json));
}
