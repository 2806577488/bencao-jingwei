import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'schema.dart';

/// A deliberately thin wrapper over drift's cross-platform [QueryExecutor].
///
/// All domain SQL lives in `repository.dart`; drift supplies the SQLite engine
/// (native file via sqlite3, or IndexedDB/OPFS-backed WASM on the web) and the
/// transaction queue. No generated table classes are needed for raw SQL.
class AppDatabase {
  AppDatabase({this.injectedExecutor});

  /// Optional executor used by native unit tests (`NativeDatabase.memory()`).
  final QueryExecutor? injectedExecutor;
  QueryExecutor? _executor;
  _AppDatabaseUser? _user;
  Future<void>? _opening;
  String storageLabel = 'SQLite';

  bool get isOpen => _executor != null;
  QueryExecutor get executor {
    final e = _executor;
    if (e == null) throw StateError('数据库尚未打开');
    return e;
  }

  Future<void> open() {
    return _opening ??= _open();
  }

  Future<void> _open() async {
    try {
      final user = _AppDatabaseUser();
      if (injectedExecutor != null) {
        // Wrap the bare executor through drift's connection queue just like the
        // production LazyDatabase/WASM path, so beforeOpen runs in an open tx.
        _executor = DatabaseConnection.delayed(
          Future.value(DatabaseConnection(injectedExecutor!)),
        ).executor;
      } else {
        final connection = driftDatabase(
          name: 'bencao_jingwei',
          web: DriftWebOptions(
            sqlite3Wasm: Uri.parse('sqlite3.wasm'),
            driftWorker: Uri.parse('drift_worker.js'),
            onResult: (result) {
              storageLabel = 'SQLite WASM · ${result.chosenImplementation.name}';
            },
          ),
        );
        _executor = connection.executor;
      }
      await _executor!.ensureOpen(user);
      _user = user;
      if (injectedExecutor == null) storageLabel = 'SQLite · 本机持久化';
    } catch (error) {
      _opening = null;
      rethrow;
    }
  }

  Future<List<Map<String, Object?>>> select(String sql, [List<Object?> args = const []]) async {
    await open();
    return executor.runSelect(sql, args);
  }

  Future<int> write(String sql, [List<Object?> args = const []]) async {
    await open();
    return executor.runInsert(sql, args);
  }

  Future<int> update(String sql, [List<Object?> args = const []]) async {
    await open();
    return executor.runUpdate(sql, args);
  }

  Future<int> delete(String sql, [List<Object?> args = const []]) async {
    await open();
    return executor.runDelete(sql, args);
  }

  Future<void> execute(String sql, [List<Object?> args = const []]) async {
    await open();
    await executor.runCustom(sql, args);
  }

  /// Runs [action] inside drift's serialized transaction queue.
  Future<T> transaction<T>(Future<T> Function(QueryExecutor tx) action) async {
    await open();
    final tx = executor.beginTransaction();
    await tx.ensureOpen(_user!);
    try {
      final result = await action(tx);
      await tx.send();
      return result;
    } catch (_) {
      await tx.rollback();
      rethrow;
    }
  }

  Future<void> close() async {
    await _executor?.close();
    _executor = null;
    _opening = null;
  }
}

class _AppDatabaseUser extends QueryExecutorUser {
  @override
  int get schemaVersion => kSchemaVersion;

  @override
  Future<void> beforeOpen(QueryExecutor executor, OpeningDetails details) async {
    // drift hands us a before-opening view of the executor; mark it usable
    // before issuing the initial PRAGMAs/DDL (required for native test executors).
    await executor.ensureOpen(this);
    // PRAGMA foreign_keys is per-connection and must be set every time.
    await executor.runCustom('PRAGMA foreign_keys = ON');
    final versionRows = await executor.runSelect('PRAGMA user_version', const []);
    final version = (versionRows.first.values.first as int?) ?? 0;
    final previousVersion = version;
    if (version < kSchemaVersion) {
      if (version < 1) {
        for (final statement in schemaV1Statements) {
          await executor.runCustom(statement);
        }
      }
      if (version < 2) {
        for (final statement in schemaV2Statements) {
          await executor.runCustom(statement);
        }
      }
      if (version < 4) {
        // Fresh DBs also reach this branch (after v1 + v2): the v4 statements
        // are additive ALTERs/indexes, so they work for both old and new DBs.
        // Check columns first so a database whose user_version was reset or
        // partially migrated can be opened idempotently.
        final columns = await executor.runSelect('PRAGMA table_info(herb)', const []);
        final names = {for (final c in columns) c['name'] as String};
        const required = ['parent_id', 'variant_kind', 'variant_note'];
        for (var i = 0; i < required.length; i++) {
          if (!names.contains(required[i])) {
            await executor.runCustom(schemaV4Statements[i]);
          }
        }
        for (final statement in schemaV4Statements.skip(required.length)) {
          await executor.runCustom(statement);
        }
      }
      await executor.runCustom('PRAGMA user_version = $kSchemaVersion');
    }
    final countRows = await executor.runSelect('SELECT COUNT(*) AS c FROM herb', const []);
    final herbCount = ((countRows.first['c'] as int?) ?? 0);
    if (herbCount == 0) {
      // Empty database (first run or user cleared everything): load the
      // explicitly labelled demo library so the app is usable immediately.
      await _loadSeed(executor);
    } else if (previousVersion < kSchemaVersion) {
      final customRows = await executor.runSelect('SELECT COUNT(*) AS c FROM formula WHERE is_builtin = 0', const []);
      final extras = await executor.runSelect('SELECT COUNT(*) AS c FROM herb WHERE id > 403', const []);
      final pristine = herbCount == 403 &&
          ((customRows.first['c'] as int?) ?? 0) == 0 &&
          ((extras.first['c'] as int?) ?? 0) == 0;
      if (pristine) {
        // v1/v2/v3 pristine demo library: re-seed once with the latest
        // Pharmacopoeia-corrected data, now including v4 processed products
        // and region/species variants as their own rows.
        await _resetDemoTablesAndSeed(executor);
      } else if (previousVersion < 2) {
        // v1 databases with user content: keep all user herbs; add the
        // built-in formulas and the v4 variant rows by name (no fixed ids).
        final raw = await rootBundle.loadString('assets/seed/seed.json');
        final statements = (jsonDecode(raw) as List<dynamic>).cast<String>();
        for (final statement in statements) {
          final trimmed = statement.trimLeft();
          if (trimmed.startsWith('INSERT INTO formula ') || trimmed.startsWith('INSERT INTO formula_item ')) {
            await executor.runCustom(statement);
          }
        }
        await _loadV4Additions(executor);
      } else {
        // v2/v3 database with custom herbs or saved formulas: never reset it.
        // Add the new variant herbs idempotently by name; user rows and ids
        // stay intact. The legacy proc rows remain visible as old evidence.
        await _loadV4Additions(executor);
      }
    }
  }

  Future<void> _loadSeed(QueryExecutor executor) async {
    final raw = await rootBundle.loadString('assets/seed/seed.json');
    final statements = (jsonDecode(raw) as List<dynamic>).cast<String>();
    for (final statement in statements) {
      await executor.runCustom(statement);
    }
  }

  Future<void> _loadV4Additions(QueryExecutor executor) async {
    final raw = await rootBundle.loadString('assets/seed/v4_additions.json');
    final statements = (jsonDecode(raw) as List<dynamic>).cast<String>();
    for (final statement in statements) {
      await executor.runCustom(statement);
    }
  }

  Future<void> _resetDemoTablesAndSeed(QueryExecutor executor) async {
    const tables = <String>[
      'formula_item', 'formula', 'herb_rel', 'guiding', 'herb_bingji', 'herb_tag',
      'herb_locus', 'herb_effect', 'herb_proc', 'herb_alias', 'herb', 'effect_dict',
      'bingji_dict', 'tag_dict', 'meridian_map', 'ref',
    ];
    for (final table in tables) {
      await executor.runCustom('DELETE FROM $table');
    }
    await executor.runCustom('DELETE FROM herb_fts');
    await _loadSeed(executor);
  }
}
