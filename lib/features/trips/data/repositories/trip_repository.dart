import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/database/masari_database.dart';
import '../models/trip_model.dart';

class TripRepository extends ChangeNotifier {
  TripRepository._internal() {
    _initialization = _initialize();
  }

  static final TripRepository instance = TripRepository._internal();

  final List<Trip> _trips = [];

  final SupabaseClient _client = Supabase.instance.client;

  late final Future<void> _initialization;

  bool _isInitialized = false;

  List<Trip> get trips => List.unmodifiable(_trips);

  int get tripCount => _trips.length;

  bool get isInitialized => _isInitialized;

  Future<void> get initialized => _initialization;

  // =====================================================
  // DEFAULT TRIPS
  // =====================================================

  List<Trip> _defaultTrips() {
    return [
      Trip(
        name: 'رحلة إلى أبها',
        destination: 'أبها، المملكة العربية السعودية',
        startDate: DateTime(2026, 12, 20),
        endDate: DateTime(2026, 12, 22),
        participants: 4,
        budget: 1500,
        notes: 'رحلة سياحية مع الأصدقاء',
      ),
      Trip(
        name: 'رحلة إلى الرياض',
        destination: 'الرياض، المملكة العربية السعودية',
        startDate: DateTime(2026, 12, 25),
        endDate: DateTime(2026, 12, 27),
        participants: 3,
        budget: 2000,
        notes: 'زيارة المعالم السياحية والمراكز الترفيهية',
      ),
      Trip(
        name: 'رحلة إلى جدة',
        destination: 'جدة، المملكة العربية السعودية',
        startDate: DateTime(2027, 1, 5),
        endDate: DateTime(2027, 1, 10),
        participants: 5,
        budget: 3000,
        notes: 'رحلة عائلية للاستجمام على البحر الأحمر',
      ),
    ];
  }

  // =====================================================
  // LOCAL SYNC QUEUE
  // =====================================================

  Future<void> _createSyncQueue(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS trip_sync_queue (
        id TEXT NOT NULL,
        userId TEXT NOT NULL,
        operation TEXT NOT NULL,
        payload TEXT,
        PRIMARY KEY (id, userId)
      )
    ''');
  }

  Future<void> _queueChange(
    DatabaseExecutor executor, {
    required String tripId,
    required String userId,
    required String operation,
    Map<String, dynamic>? payload,
  }) async {
    await executor.insert('trip_sync_queue', {
      'id': tripId,
      'userId': userId,
      'operation': operation,
      'payload': payload == null ? null : jsonEncode(payload),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // =====================================================
  // CLOUD DATA MAPPING
  // =====================================================

  Map<String, dynamic> _toCloudMap(Trip trip, String userId) {
    return {
      'id': trip.id,
      'user_id': userId,
      'name': trip.name,
      'destination': trip.destination,
      'start_date': trip.startDate.toIso8601String(),
      'end_date': trip.endDate.toIso8601String(),
      'budget': trip.budget,
      'participants_count': trip.participants,
      'notes': trip.notes,
    };
  }

  Trip _fromCloudMap(Map<String, dynamic> map) {
    return Trip(
      persistentId: map['id'] as String,
      name: map['name'] as String,
      destination: map['destination'] as String,
      startDate: DateTime.parse(map['start_date'] as String),
      endDate: DateTime.parse(map['end_date'] as String),
      budget: (map['budget'] as num?)?.toDouble(),
      participants: (map['participants_count'] as num?)?.toInt() ?? 0,
      notes: map['notes'] as String? ?? '',
    );
  }

  Future<List<Map<String, dynamic>>> _fetchCloudTrips(String userId) async {
    final response = await _client
        .from('trips')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  // =====================================================
  // PROCESS PENDING CLOUD OPERATIONS
  // =====================================================

  Future<void> _flushPendingChanges(Database db, String userId) async {
    final pendingRows = await db.query(
      'trip_sync_queue',
      where: 'userId = ?',
      whereArgs: [userId],
      orderBy: 'rowid ASC',
    );

    for (final row in pendingRows) {
      final tripId = row['id'] as String;
      final operation = row['operation'] as String;

      if (operation == 'upsert') {
        final payloadText = row['payload'] as String?;

        if (payloadText == null) {
          throw StateError('بيانات الرحلة المعلقة غير موجودة: $tripId');
        }

        final payload = jsonDecode(payloadText) as Map<String, dynamic>;

        await _client.from('trips').upsert(payload, onConflict: 'id');
      } else if (operation == 'delete') {
        await _client
            .from('trips')
            .delete()
            .eq('id', tripId)
            .eq('user_id', userId);
      } else {
        throw StateError('عملية مزامنة غير معروفة: $operation');
      }

      await db.delete(
        'trip_sync_queue',
        where: 'id = ? AND userId = ?',
        whereArgs: [tripId, userId],
      );

      debugPrint('MASARI CLOUD: $operation completed for $tripId');
    }
  }

  Future<void> _flushPendingSafely(Database db, String userId) async {
    try {
      await _flushPendingChanges(db, userId);
    } catch (error, stackTrace) {
      debugPrint('MASARI CLOUD SYNC PENDING: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  // =====================================================
  // DOWNLOAD AND RECONCILE CLOUD TRIPS
  // =====================================================

  Future<void> _syncWithCloud(Database db, String userId) async {
    // First, send operations that were waiting for internet.
    await _flushPendingChanges(db, userId);

    var cloudRows = await _fetchCloudTrips(userId);

    final cloudIds = cloudRows.map((row) => row['id'] as String).toSet();

    // Upload local trips that do not exist in the cloud.
    final localRows = await db.query('trips');

    await db.transaction((transaction) async {
      for (final row in localRows) {
        final trip = Trip.fromMap(row);

        if (!cloudIds.contains(trip.id)) {
          await _queueChange(
            transaction,
            tripId: trip.id,
            userId: userId,
            operation: 'upsert',
            payload: _toCloudMap(trip, userId),
          );
        }
      }
    });

    // Send newly queued trips.
    await _flushPendingChanges(db, userId);

    // Get the latest cloud data.
    cloudRows = await _fetchCloudTrips(userId);

    // Save cloud trips locally without deleting local child records.
    for (final row in cloudRows) {
      final trip = _fromCloudMap(row);

      await db.insert(
        'trips',
        trip.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    debugPrint('MASARI CLOUD: ${cloudRows.length} trips synchronized');
  }

  // =====================================================
  // INITIALIZE DATABASE AND CLOUD
  // =====================================================

  Future<void> _initialize() async {
    Database? db;

    try {
      db = await MasariDatabase.instance.database;

      await _createSyncQueue(db);

      final userId = _client.auth.currentUser?.id;

      if (userId != null) {
        try {
          await _syncWithCloud(db, userId);
        } catch (error, stackTrace) {
          debugPrint('MASARI CLOUD INITIALIZATION ERROR: $error');
          debugPrintStack(stackTrace: stackTrace);
        }
      }

      var rows = await db.query('trips', orderBy: 'rowid DESC');

      // Create default trips only when neither local nor cloud
      // data has provided any trips.
      if (rows.isEmpty) {
        final defaults = _defaultTrips();

        await db.transaction((transaction) async {
          for (final trip in defaults.reversed) {
            await transaction.insert(
              'trips',
              trip.toMap(),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );

            if (userId != null) {
              await _queueChange(
                transaction,
                tripId: trip.id,
                userId: userId,
                operation: 'upsert',
                payload: _toCloudMap(trip, userId),
              );
            }
          }
        });

        _trips.addAll(defaults);

        if (userId != null) {
          await _flushPendingSafely(db, userId);
        }
      } else {
        _trips.addAll(rows.map((row) => Trip.fromMap(row)));
      }

      debugPrint('MASARI DATABASE: Trips loaded (${_trips.length})');
    } catch (error, stackTrace) {
      debugPrint('MASARI DATABASE INITIALIZATION ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      // Keep existing local trips available if cloud initialization fails.
      if (db != null) {
        try {
          final rows = await db.query('trips', orderBy: 'rowid DESC');

          if (_trips.isEmpty) {
            _trips.addAll(rows.map((row) => Trip.fromMap(row)));
          }
        } catch (localError) {
          debugPrint('MASARI LOCAL TRIPS RECOVERY ERROR: $localError');
        }
      }
    } finally {
      _isInitialized = true;
      notifyListeners();
    }
  }

  // =====================================================
  // ADD TRIP
  // =====================================================

  void addTrip(Trip trip) {
    unawaited(_saveNewTrip(trip));
  }

  Future<void> _saveNewTrip(Trip trip) async {
    try {
      await _initialization;

      final db = await MasariDatabase.instance.database;
      final userId = _client.auth.currentUser?.id;

      await db.transaction((transaction) async {
        await transaction.insert(
          'trips',
          trip.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );

        if (userId != null) {
          await _queueChange(
            transaction,
            tripId: trip.id,
            userId: userId,
            operation: 'upsert',
            payload: _toCloudMap(trip, userId),
          );
        }
      });

      _trips.removeWhere((item) => item.id == trip.id);
      _trips.insert(0, trip);

      notifyListeners();

      if (userId != null) {
        await _flushPendingSafely(db, userId);
      }

      debugPrint('MASARI DATABASE: Trip saved (${trip.name})');
    } catch (error, stackTrace) {
      debugPrint('MASARI DATABASE SAVE ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  // =====================================================
  // UPDATE TRIP
  // =====================================================

  Future<bool> updateTrip(Trip trip) async {
    try {
      await _initialization;

      final index = _trips.indexWhere((item) => item.id == trip.id);

      if (index == -1) {
        debugPrint('MASARI: Trip not found for update');
        return false;
      }

      // Preserve the original ID.
      final updatedTrip = Trip(
        persistentId: trip.id,
        name: trip.name,
        destination: trip.destination,
        startDate: trip.startDate,
        endDate: trip.endDate,
        budget: trip.budget,
        participants: trip.participants,
        notes: trip.notes,
      );

      final db = await MasariDatabase.instance.database;
      final userId = _client.auth.currentUser?.id;

      final changedRows = await db.transaction<int>((transaction) async {
        final count = await transaction.update(
          'trips',
          updatedTrip.toMap(),
          where: 'id = ?',
          whereArgs: [trip.id],
        );

        if (count > 0 && userId != null) {
          await _queueChange(
            transaction,
            tripId: updatedTrip.id,
            userId: userId,
            operation: 'upsert',
            payload: _toCloudMap(updatedTrip, userId),
          );
        }

        return count;
      });

      if (changedRows == 0) {
        debugPrint('MASARI: Trip update affected no rows');
        return false;
      }

      _trips[index] = updatedTrip;

      notifyListeners();

      if (userId != null) {
        await _flushPendingSafely(db, userId);
      }

      debugPrint('MASARI DATABASE: Trip updated (${updatedTrip.name})');

      return true;
    } catch (error, stackTrace) {
      debugPrint('MASARI DATABASE UPDATE ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      return false;
    }
  }

  // =====================================================
  // DELETE TRIP AND RELATED DATA
  // =====================================================

  Future<bool> deleteTrip(Trip trip) async {
    try {
      await _initialization;

      final db = await MasariDatabase.instance.database;
      final userId = _client.auth.currentUser?.id;

      await db.transaction((transaction) async {
        // Queue the cloud deletion before removing local records.
        if (userId != null) {
          await _queueChange(
            transaction,
            tripId: trip.id,
            userId: userId,
            operation: 'delete',
          );
        }

        await transaction.delete(
          'expenses',
          where: 'tripId = ?',
          whereArgs: [trip.id],
        );

        await transaction.delete(
          'participants',
          where: 'tripId = ?',
          whereArgs: [trip.id],
        );

        await transaction.delete(
          'activities',
          where: 'tripId = ?',
          whereArgs: [trip.id],
        );

        await transaction.delete(
          'destinations',
          where: 'tripId = ?',
          whereArgs: [trip.id],
        );

        final deletedRows = await transaction.delete(
          'trips',
          where: 'id = ?',
          whereArgs: [trip.id],
        );

        if (deletedRows == 0) {
          throw StateError('لم يتم العثور على الرحلة في قاعدة البيانات');
        }
      });

      _trips.removeWhere((item) => item.id == trip.id);

      notifyListeners();

      if (userId != null) {
        await _flushPendingSafely(db, userId);
      }

      debugPrint(
        'MASARI DATABASE: Trip and related data deleted (${trip.name})',
      );

      return true;
    } catch (error, stackTrace) {
      debugPrint('MASARI DATABASE DELETE ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      return false;
    }
  }

  // =====================================================
  // GET TRIP BY INDEX
  // =====================================================

  Trip? getTripAt(int index) {
    if (index < 0 || index >= _trips.length) {
      return null;
    }

    return _trips[index];
  }
}
