import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/database/masari_database.dart';
import '../models/destination_model.dart';

class DestinationRepository extends ChangeNotifier {
  DestinationRepository._internal();

  static final DestinationRepository instance =
      DestinationRepository._internal();

  final SupabaseClient _client = Supabase.instance.client;

  // Store loaded destinations separately for each trip.
  final Map<String, List<DestinationModel>> _destinations = {};

  // Track loaded and loading trips.
  final Set<String> _loadedTrips = {};
  final Map<String, Future<void>> _loadingTrips = {};

  // Serialize database writes for each trip.
  final Map<String, Future<void>> _writeQueues = {};

  int _idCounter = 0;

  // =====================================================
  // LOCAL SYNC QUEUE
  // =====================================================

  Future<void> _ensureSyncQueue(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS destination_sync_queue (
        id TEXT NOT NULL,
        tripId TEXT NOT NULL,
        operation TEXT NOT NULL,
        payload TEXT NOT NULL,
        PRIMARY KEY (id, tripId)
      )
    ''');
  }

  Map<String, dynamic> _toCloudMap(DestinationModel destination) {
    return {
      'id': destination.id,
      'trip_id': destination.tripId,
      'name': destination.name,
      'address': destination.address,
      'description': destination.description,
      'latitude': destination.latitude,
      'longitude': destination.longitude,
      'created_at': destination.createdAt.toIso8601String(),
    };
  }

  DestinationModel _fromCloudMap(Map<String, dynamic> row) {
    return DestinationModel.fromMap({
      'id': row['id']?.toString() ?? '',
      'tripId': row['trip_id']?.toString() ?? '',
      'name': row['name']?.toString() ?? '',
      'address': row['address']?.toString() ?? '',
      'description': row['description']?.toString() ?? '',
      'latitude': (row['latitude'] as num?)?.toDouble() ?? 0.0,
      'longitude': (row['longitude'] as num?)?.toDouble() ?? 0.0,
      'createdAt':
          row['created_at']?.toString() ?? DateTime.now().toIso8601String(),
    });
  }

  Future<void> _queueUpsert(
    DatabaseExecutor executor,
    DestinationModel destination,
  ) async {
    await executor.insert('destination_sync_queue', {
      'id': destination.id,
      'tripId': destination.tripId,
      'operation': 'upsert',
      'payload': jsonEncode(_toCloudMap(destination)),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> _queueDelete(
    DatabaseExecutor executor, {
    required String tripId,
    required String destinationId,
  }) async {
    await executor.insert('destination_sync_queue', {
      'id': destinationId,
      'tripId': tripId,
      'operation': 'delete',
      'payload': '{}',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> _flushPendingChanges(String tripId) async {
    if (_client.auth.currentUser == null) return;

    final db = await MasariDatabase.instance.database;
    await _ensureSyncQueue(db);

    final pending = await db.query(
      'destination_sync_queue',
      where: 'tripId = ?',
      whereArgs: [tripId],
      orderBy: 'rowid ASC',
    );

    for (final item in pending) {
      final destinationId = item['id'] as String;
      final operation = item['operation'] as String;

      if (operation == 'upsert') {
        final payload =
            jsonDecode(item['payload'] as String) as Map<String, dynamic>;
        await _client.from('destinations').upsert(payload, onConflict: 'id');
      } else if (operation == 'delete') {
        await _client
            .from('destinations')
            .delete()
            .eq('id', destinationId)
            .eq('trip_id', tripId);
      }

      await db.delete(
        'destination_sync_queue',
        where: 'id = ? AND tripId = ?',
        whereArgs: [destinationId, tripId],
      );
    }
  }

  Future<void> _syncWithCloud(String tripId) async {
    if (_client.auth.currentUser == null) return;

    final db = await MasariDatabase.instance.database;
    await _ensureSyncQueue(db);

    // Retry any changes that were queued while the device was offline.
    await _flushPendingChanges(tripId);

    final localRows = await db.query(
      'destinations',
      where: 'tripId = ?',
      whereArgs: [tripId],
      orderBy: 'createdAt ASC',
    );

    final cloudResponse = await _client
        .from('destinations')
        .select()
        .eq('trip_id', tripId)
        .order('created_at', ascending: true);

    final cloudRows = List<Map<String, dynamic>>.from(cloudResponse);
    final cloudIds = cloudRows.map((row) => row['id'].toString()).toSet();

    // Preserve and upload local records that have not reached the cloud yet.
    for (final row in localRows) {
      final destination = DestinationModel.fromMap(row);
      if (!cloudIds.contains(destination.id)) {
        await _queueUpsert(db, destination);
      }
    }

    await _flushPendingChanges(tripId);

    // Fetch again so newly uploaded local records are included in the merge.
    final refreshedResponse = await _client
        .from('destinations')
        .select()
        .eq('trip_id', tripId)
        .order('created_at', ascending: true);

    final refreshedRows = List<Map<String, dynamic>>.from(refreshedResponse);
    final merged = refreshedRows.map(_fromCloudMap).toList();

    // Save cloud records locally without clearing any unrelated trip data.
    await db.transaction((transaction) async {
      for (final destination in merged) {
        await transaction.insert(
          'destinations',
          destination.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });

    _destinations[tripId] = merged;
    _loadedTrips.add(tripId);
    notifyListeners();

    debugPrint(
      'MASARI SUPABASE: Synced ${merged.length} destinations for $tripId',
    );
  }

  // =====================================================
  // LOAD DESTINATIONS FROM DATABASE AND CLOUD
  // =====================================================

  Future<void> loadDestinations(String tripId) async {
    if (_loadedTrips.contains(tripId)) return;

    final existingLoad = _loadingTrips[tripId];
    if (existingLoad != null) return existingLoad;

    final future = _loadFromDatabase(tripId);
    _loadingTrips[tripId] = future;

    try {
      await future;
    } finally {
      _loadingTrips.remove(tripId);
    }
  }

  Future<void> _loadFromDatabase(String tripId) async {
    try {
      final db = await MasariDatabase.instance.database;
      final rows = await db.query(
        'destinations',
        where: 'tripId = ?',
        whereArgs: [tripId],
        orderBy: 'createdAt ASC',
      );

      _destinations[tripId] = rows
          .map((row) => DestinationModel.fromMap(row))
          .toList();
      _loadedTrips.add(tripId);
      notifyListeners();

      debugPrint(
        'MASARI DATABASE: Loaded '
        '${_destinations[tripId]!.length} destinations for $tripId',
      );

      // Keep local data available even if cloud synchronization fails.
      try {
        await _syncWithCloud(tripId);
      } catch (error, stackTrace) {
        debugPrint('DESTINATION CLOUD SYNC ERROR: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    } catch (error, stackTrace) {
      debugPrint('DESTINATION LOAD ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  // =====================================================
  // GET DESTINATIONS
  // =====================================================

  List<DestinationModel> getDestinations(String tripId) {
    if (!_loadedTrips.contains(tripId)) {
      unawaited(
        loadDestinations(tripId).catchError((Object error) {
          debugPrint('DESTINATION LOAD ERROR: $error');
        }),
      );
    }

    final destinations = List<DestinationModel>.from(
      _destinations[tripId] ?? [],
    );
    destinations.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return List.unmodifiable(destinations);
  }

  // =====================================================
  // GET DESTINATION BY ID
  // =====================================================

  DestinationModel? getDestination({
    required String tripId,
    required String destinationId,
  }) {
    final destinations = getDestinations(tripId);
    for (final destination in destinations) {
      if (destination.id == destinationId) return destination;
    }
    return null;
  }

  // =====================================================
  // STATISTICS
  // =====================================================

  int getDestinationCount(String tripId) {
    return getDestinations(tripId).length;
  }

  // =====================================================
  // GENERATE ID
  // =====================================================

  String _generateId() {
    _idCounter++;
    return 'destination_'
        '${DateTime.now().microsecondsSinceEpoch}_$_idCounter';
  }

  // =====================================================
  // VALIDATE COORDINATES
  // =====================================================

  void _validateCoordinates({
    required double latitude,
    required double longitude,
  }) {
    if (!latitude.isFinite || latitude < -90 || latitude > 90) {
      throw ArgumentError('خط العرض غير صحيح');
    }
    if (!longitude.isFinite || longitude < -180 || longitude > 180) {
      throw ArgumentError('خط الطول غير صحيح');
    }
  }

  // =====================================================
  // SAVE TRIP DESTINATIONS TO LOCAL DATABASE AND QUEUE CLOUD CHANGES
  // =====================================================

  void _scheduleSave(String tripId, {List<String> deletedIds = const []}) {
    unawaited(
      _persistTrip(tripId, deletedIds: deletedIds).catchError((
        Object error,
        StackTrace stackTrace,
      ) {
        debugPrint('DESTINATION SAVE ERROR: $error');
        debugPrintStack(stackTrace: stackTrace);
      }),
    );
  }

  Future<void> _persistTrip(
    String tripId, {
    List<String> deletedIds = const [],
  }) {
    final previous = _writeQueues[tripId] ?? Future<void>.value();

    final next = previous
        .catchError((Object error) {
          debugPrint('PREVIOUS DESTINATION WRITE ERROR: $error');
        })
        .then((_) async {
          final db = await MasariDatabase.instance.database;
          await _ensureSyncQueue(db);

          final snapshot = List<DestinationModel>.of(
            _destinations[tripId] ?? [],
          );

          await db.transaction((transaction) async {
            await transaction.delete(
              'destinations',
              where: 'tripId = ?',
              whereArgs: [tripId],
            );

            for (final destination in snapshot) {
              await transaction.insert(
                'destinations',
                destination.toMap(),
                conflictAlgorithm: ConflictAlgorithm.replace,
              );

              if (_client.auth.currentUser != null) {
                await _queueUpsert(transaction, destination);
              }
            }

            if (_client.auth.currentUser != null) {
              for (final destinationId in deletedIds) {
                await _queueDelete(
                  transaction,
                  tripId: tripId,
                  destinationId: destinationId,
                );
              }
            }
          });

          debugPrint(
            'MASARI DATABASE: Saved '
            '${snapshot.length} destinations for $tripId',
          );

          if (_client.auth.currentUser != null) {
            try {
              await _flushPendingChanges(tripId);
            } catch (error, stackTrace) {
              // Keep queued operations for the next synchronization attempt.
              debugPrint('DESTINATION CLOUD SAVE ERROR: $error');
              debugPrintStack(stackTrace: stackTrace);
            }
          }
        });

    _writeQueues[tripId] = next;
    return next;
  }

  // =====================================================
  // ADD DESTINATION
  // =====================================================

  DestinationModel addDestination({
    required String tripId,
    required String name,
    required String address,
    String description = '',
    required double latitude,
    required double longitude,
  }) {
    final cleanTripId = tripId.trim();
    final cleanName = name.trim();
    final cleanAddress = address.trim();

    if (cleanTripId.isEmpty) throw ArgumentError('معرّف الرحلة مطلوب');
    if (cleanName.isEmpty) throw ArgumentError('اسم الوجهة مطلوب');
    if (cleanAddress.isEmpty) throw ArgumentError('عنوان الوجهة مطلوب');

    _validateCoordinates(latitude: latitude, longitude: longitude);

    if (!_loadedTrips.contains(cleanTripId)) {
      throw StateError('يجب تحميل وجهات الرحلة قبل إضافة وجهة جديدة');
    }

    final destinations = _destinations.putIfAbsent(cleanTripId, () => []);
    final destination = DestinationModel(
      id: _generateId(),
      tripId: cleanTripId,
      name: cleanName,
      address: cleanAddress,
      description: description.trim(),
      latitude: latitude,
      longitude: longitude,
      createdAt: DateTime.now(),
    );

    destinations.add(destination);
    notifyListeners();
    _scheduleSave(cleanTripId);
    return destination;
  }

  // =====================================================
  // UPDATE DESTINATION
  // =====================================================

  bool updateDestination({
    required String tripId,
    required String destinationId,
    String? name,
    String? address,
    String? description,
    double? latitude,
    double? longitude,
  }) {
    final destinations = _destinations[tripId];
    if (destinations == null || !_loadedTrips.contains(tripId)) return false;

    final index = destinations.indexWhere(
      (destination) => destination.id == destinationId,
    );
    if (index == -1) return false;

    final current = destinations[index];
    final newName = name?.trim();
    final newAddress = address?.trim();
    final newLatitude = latitude ?? current.latitude;
    final newLongitude = longitude ?? current.longitude;

    if (newName != null && newName.isEmpty) {
      throw ArgumentError('اسم الوجهة مطلوب');
    }
    if (newAddress != null && newAddress.isEmpty) {
      throw ArgumentError('عنوان الوجهة مطلوب');
    }

    _validateCoordinates(latitude: newLatitude, longitude: newLongitude);

    destinations[index] = current.copyWith(
      name: newName,
      address: newAddress,
      description: description?.trim(),
      latitude: latitude,
      longitude: longitude,
    );

    notifyListeners();
    _scheduleSave(tripId);
    return true;
  }

  // =====================================================
  // DELETE DESTINATION
  // =====================================================

  bool deleteDestination({
    required String tripId,
    required String destinationId,
  }) {
    final destinations = _destinations[tripId];
    if (destinations == null || !_loadedTrips.contains(tripId)) return false;

    final index = destinations.indexWhere(
      (destination) => destination.id == destinationId,
    );
    if (index == -1) return false;

    destinations.removeAt(index);
    notifyListeners();
    _scheduleSave(tripId, deletedIds: [destinationId]);
    return true;
  }

  // =====================================================
  // CLEAR TRIP DESTINATIONS
  // =====================================================

  void clearTripDestinations(String tripId) {
    if (!_loadedTrips.contains(tripId)) return;

    final destinations = _destinations[tripId]!;
    final deletedIds = destinations.map((item) => item.id).toList();
    destinations.clear();

    notifyListeners();
    _scheduleSave(tripId, deletedIds: deletedIds);
  }
}
