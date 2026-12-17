import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/database/masari_database.dart';
import 'package:flutter/foundation.dart';

class CloudMigrationReport {
  final Map<String, int> migratedCounts;
  final Map<String, int> skippedOrphanRows;
  final List<String> missingTables;

  const CloudMigrationReport({
    required this.migratedCounts,
    required this.skippedOrphanRows,
    required this.missingTables,
  });

  int get totalMigrated =>
      migratedCounts.values.fold(0, (sum, count) => sum + count);

  bool get hasWarnings =>
      missingTables.isNotEmpty ||
      skippedOrphanRows.values.any((count) => count > 0);
}

class CloudMigrationService {
  CloudMigrationService._();

  static final CloudMigrationService instance = CloudMigrationService._();

  final SupabaseClient _client = Supabase.instance.client;

  static const int _batchSize = 100;

  // =====================================================
  // MIGRATE ALL LOCAL DATA TO SUPABASE
  // =====================================================

  Future<CloudMigrationReport> syncLocalDatabaseToCloud() async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw StateError('يجب تسجيل الدخول قبل نقل البيانات.');
    }

    final db = await MasariDatabase.instance.database;

    final migratedCounts = <String, int>{};
    final skippedOrphanRows = <String, int>{};
    final missingTables = <String>[];

    // ===================================================
    // 1. MIGRATE TRIPS FIRST
    // ===================================================

    if (!await _tableExists(db, 'trips')) {
      throw StateError('جدول الرحلات غير موجود في SQLite.');
    }

    final localTrips = await db.query('trips');

    final tripRows = localTrips.map((row) {
      return <String, dynamic>{
        'id': _requiredString(row, 'id'),
        'user_id': user.id,
        'name': _requiredString(row, 'name'),
        'destination': _requiredString(row, 'destination'),
        'start_date': _requiredString(row, 'startDate'),
        'end_date': _requiredString(row, 'endDate'),
        'budget': _optionalDouble(row['budget']),
        'participants_count': _toInt(row['participants']),
        'notes': row['notes']?.toString() ?? '',
      };
    }).toList();

    await _upsertRows('trips', tripRows);

    migratedCounts['trips'] = tripRows.length;

    final ownedTripIds = tripRows.map((trip) => trip['id'] as String).toSet();

    // ===================================================
    // 2. MIGRATE EXPENSES
    // ===================================================

    await _migrateChildTable(
      db: db,
      tableName: 'expenses',
      ownedTripIds: ownedTripIds,
      migratedCounts: migratedCounts,
      skippedOrphanRows: skippedOrphanRows,
      missingTables: missingTables,
      mapRow: (row) {
        return {
          'id': _requiredString(row, 'id'),
          'trip_id': _requiredString(row, 'tripId'),
          'title': _requiredString(row, 'title'),
          'amount': _requiredDouble(row['amount']),
          'note': row['note']?.toString() ?? '',
          'date': _requiredString(row, 'date'),
        };
      },
    );

    // ===================================================
    // 3. MIGRATE PARTICIPANTS
    // ===================================================

    await _migrateChildTable(
      db: db,
      tableName: 'participants',
      ownedTripIds: ownedTripIds,
      migratedCounts: migratedCounts,
      skippedOrphanRows: skippedOrphanRows,
      missingTables: missingTables,
      mapRow: (row) {
        return {
          'id': _requiredString(row, 'id'),
          'trip_id': _requiredString(row, 'tripId'),
          'name': _requiredString(row, 'name'),
          'email': _requiredString(row, 'email'),
          'role': _requiredString(row, 'role'),
          'status': _requiredString(row, 'status'),
          'joined_at': _requiredString(row, 'joinedAt'),
        };
      },
    );

    // ===================================================
    // 4. MIGRATE ACTIVITIES
    // ===================================================

    await _migrateChildTable(
      db: db,
      tableName: 'activities',
      ownedTripIds: ownedTripIds,
      migratedCounts: migratedCounts,
      skippedOrphanRows: skippedOrphanRows,
      missingTables: missingTables,
      mapRow: (row) {
        return {
          'id': _requiredString(row, 'id'),
          'trip_id': _requiredString(row, 'tripId'),
          'day_number': _toInt(row['dayNumber']),
          'title': _requiredString(row, 'title'),
          'location': row['location']?.toString() ?? '',
          'start_time': _requiredString(row, 'startTime'),
          'description': row['description']?.toString() ?? '',
          'is_completed': _toBool(row['isCompleted']),
          'created_at': _requiredString(row, 'createdAt'),
        };
      },
    );

    // ===================================================
    // 5. MIGRATE DESTINATIONS
    // ===================================================

    await _migrateChildTable(
      db: db,
      tableName: 'destinations',
      ownedTripIds: ownedTripIds,
      migratedCounts: migratedCounts,
      skippedOrphanRows: skippedOrphanRows,
      missingTables: missingTables,
      mapRow: (row) {
        return {
          'id': _requiredString(row, 'id'),
          'trip_id': _requiredString(row, 'tripId'),
          'name': _requiredString(row, 'name'),
          'address': _requiredString(row, 'address'),
          'description': row['description']?.toString() ?? '',
          'latitude': _requiredDouble(row['latitude']),
          'longitude': _requiredDouble(row['longitude']),
          'created_at': _requiredString(row, 'createdAt'),
        };
      },
    );

    debugPrint(
      'MASARI CLOUD MIGRATION: '
      '${migratedCounts.toString()}',
    );

    return CloudMigrationReport(
      migratedCounts: migratedCounts,
      skippedOrphanRows: skippedOrphanRows,
      missingTables: missingTables,
    );
  }

  // =====================================================
  // MIGRATE CHILD TABLE
  // =====================================================

  Future<void> _migrateChildTable({
    required Database db,
    required String tableName,
    required Set<String> ownedTripIds,
    required Map<String, int> migratedCounts,
    required Map<String, int> skippedOrphanRows,
    required List<String> missingTables,
    required Map<String, dynamic> Function(Map<String, Object?> row) mapRow,
  }) async {
    if (!await _tableExists(db, tableName)) {
      missingTables.add(tableName);
      migratedCounts[tableName] = 0;

      debugPrint('MASARI CLOUD MIGRATION: Missing local table $tableName');

      return;
    }

    final localRows = await db.query(tableName);

    final eligibleRows = localRows.where((row) {
      final tripId = row['tripId']?.toString();

      return tripId != null && ownedTripIds.contains(tripId);
    }).toList();

    final skippedCount = localRows.length - eligibleRows.length;

    skippedOrphanRows[tableName] = skippedCount;

    final remoteRows = eligibleRows.map(mapRow).toList();

    await _upsertRows(tableName, remoteRows);

    migratedCounts[tableName] = remoteRows.length;
  }

  // =====================================================
  // SAFE UPSERT IN BATCHES
  // =====================================================

  Future<void> _upsertRows(
    String tableName,
    List<Map<String, dynamic>> rows,
  ) async {
    if (rows.isEmpty) return;

    for (var start = 0; start < rows.length; start += _batchSize) {
      final end = (start + _batchSize < rows.length)
          ? start + _batchSize
          : rows.length;

      final batch = rows.sublist(start, end);

      await _client.from(tableName).upsert(batch, onConflict: 'id');
    }
  }

  // =====================================================
  // CHECK LOCAL TABLE EXISTS
  // =====================================================

  Future<bool> _tableExists(Database db, String tableName) async {
    final result = await db.rawQuery(
      '''
      SELECT name
      FROM sqlite_master
      WHERE type = 'table' AND name = ?
      ''',
      [tableName],
    );

    return result.isNotEmpty;
  }

  // =====================================================
  // VALUE CONVERSION
  // =====================================================

  String _requiredString(Map<String, Object?> row, String column) {
    final value = row[column];

    if (value == null) {
      throw FormatException('Missing required value: $column');
    }

    return value.toString();
  }

  int _toInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  double _requiredDouble(Object? value) {
    if (value is num) return value.toDouble();

    final parsed = double.tryParse(value?.toString() ?? '');

    if (parsed == null) {
      throw FormatException('Invalid numeric value: $value');
    }

    return parsed;
  }

  double? _optionalDouble(Object? value) {
    if (value == null) return null;

    if (value is num) return value.toDouble();

    return double.tryParse(value.toString());
  }

  bool _toBool(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;

    final text = value?.toString().toLowerCase();

    return text == 'true' || text == '1';
  }
}
