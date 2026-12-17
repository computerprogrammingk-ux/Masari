import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/database/masari_database.dart';
import '../models/activity_model.dart';

class ItineraryRepository extends ChangeNotifier {
  ItineraryRepository._internal();

  static final ItineraryRepository instance = ItineraryRepository._internal();

  final SupabaseClient _client = Supabase.instance.client;

  // Store loaded activities separately for each trip.
  final Map<String, List<ActivityModel>> _activities = {};

  // Track loaded and loading trips.
  final Set<String> _loadedTrips = {};
  final Map<String, Future<void>> _loadingTrips = {};

  // Serialize database writes for each trip.
  final Map<String, Future<void>> _writeQueues = {};

  int _idCounter = 0;

  // =====================================================
  // CLOUD / LOCAL MAPPING
  // =====================================================

  Map<String, dynamic> _toCloudMap(ActivityModel activity) {
    return {
      'id': activity.id,
      'trip_id': activity.tripId,
      'day_number': activity.dayNumber,
      'title': activity.title,
      'location': activity.location,
      'start_time': activity.startTime,
      'description': activity.description,
      'is_completed': activity.isCompleted,
      'created_at': activity.createdAt.toIso8601String(),
    };
  }

  ActivityModel _fromCloudMap(Map<String, dynamic> map) {
    final completedValue = map['is_completed'];
    final rawCreatedAt = map['created_at'];

    return ActivityModel(
      id: map['id'] as String,
      tripId: map['trip_id'] as String,
      dayNumber: (map['day_number'] as num).toInt(),
      title: map['title'] as String,
      location: map['location'] as String? ?? '',
      startTime: map['start_time'] as String,
      description: map['description'] as String? ?? '',
      isCompleted: completedValue == true || completedValue == 1,
      createdAt:
          DateTime.tryParse(rawCreatedAt?.toString() ?? '') ?? DateTime.now(),
    );
  }

  // =====================================================
  // LOCAL SYNC QUEUE
  // =====================================================

  Future<void> _createSyncQueue(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS activity_sync_queue (
        id TEXT NOT NULL,
        tripId TEXT NOT NULL,
        operation TEXT NOT NULL,
        payload TEXT,
        PRIMARY KEY (id, tripId)
      )
    ''');
  }

  Future<void> _queueOperation(
    DatabaseExecutor executor, {
    required String activityId,
    required String tripId,
    required String operation,
    Map<String, dynamic>? payload,
  }) async {
    await executor.insert('activity_sync_queue', {
      'id': activityId,
      'tripId': tripId,
      'operation': operation,
      'payload': payload == null ? null : jsonEncode(payload),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // =====================================================
  // PROCESS PENDING CLOUD OPERATIONS
  // =====================================================

  Future<void> _flushPendingChanges(Database db) async {
    final user = _client.auth.currentUser;
    if (user == null) return;

    final pendingRows = await db.query(
      'activity_sync_queue',
      orderBy: 'rowid ASC',
    );

    for (final row in pendingRows) {
      final activityId = row['id'] as String;
      final tripId = row['tripId'] as String;
      final operation = row['operation'] as String;

      if (operation == 'upsert') {
        final payloadText = row['payload'] as String?;
        if (payloadText == null) {
          throw StateError('بيانات النشاط المعلقة غير موجودة: $activityId');
        }

        final payload = jsonDecode(payloadText) as Map<String, dynamic>;
        await _client.from('activities').upsert(payload, onConflict: 'id');
      } else if (operation == 'delete') {
        await _client
            .from('activities')
            .delete()
            .eq('id', activityId)
            .eq('trip_id', tripId);
      } else {
        throw StateError('عملية مزامنة غير معروفة: $operation');
      }

      await db.delete(
        'activity_sync_queue',
        where: 'id = ? AND tripId = ?',
        whereArgs: [activityId, tripId],
      );

      debugPrint('MASARI CLOUD: Activity $operation completed: $activityId');
    }
  }

  Future<void> _flushPendingSafely(Database db) async {
    try {
      await _flushPendingChanges(db);
    } catch (error, stackTrace) {
      debugPrint('ACTIVITY CLOUD SYNC ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  // =====================================================
  // DOWNLOAD / RECONCILE ACTIVITIES
  // =====================================================

  Future<void> _syncWithCloud(Database db, String tripId) async {
    final user = _client.auth.currentUser;
    if (user == null) return;

    // Send locally queued changes first. Do not download stale cloud values
    // when an earlier local change could not be uploaded.
    await _flushPendingChanges(db);

    var response = await _client
        .from('activities')
        .select()
        .eq('trip_id', tripId)
        .order('day_number', ascending: true)
        .order('start_time', ascending: true);

    var cloudRows = List<Map<String, dynamic>>.from(response);
    final cloudIds = cloudRows.map((row) => row['id'] as String).toSet();

    // Upload local records that are not yet present in the cloud. This also
    // safely handles records created before cloud sync was enabled.
    final localRows = await db.query(
      'activities',
      where: 'tripId = ?',
      whereArgs: [tripId],
    );

    await db.transaction((transaction) async {
      for (final row in localRows) {
        final activity = ActivityModel.fromMap(row);
        if (!cloudIds.contains(activity.id)) {
          await _queueOperation(
            transaction,
            activityId: activity.id,
            tripId: tripId,
            operation: 'upsert',
            payload: _toCloudMap(activity),
          );
        }
      }
    });

    await _flushPendingChanges(db);

    // Fetch again after local-only records have been uploaded.
    response = await _client
        .from('activities')
        .select()
        .eq('trip_id', tripId)
        .order('day_number', ascending: true)
        .order('start_time', ascending: true);
    cloudRows = List<Map<String, dynamic>>.from(response);

    final current = _activities[tripId] ?? <ActivityModel>[];
    final mergedById = <String, ActivityModel>{
      for (final activity in current) activity.id: activity,
    };

    for (final row in cloudRows) {
      final activity = _fromCloudMap(row);
      mergedById[activity.id] = activity;

      await db.insert(
        'activities',
        activity.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    final merged = mergedById.values.toList()
      ..sort((a, b) {
        final dayComparison = a.dayNumber.compareTo(b.dayNumber);
        if (dayComparison != 0) return dayComparison;
        return a.startTime.compareTo(b.startTime);
      });

    _activities[tripId] = merged;
    _loadedTrips.add(tripId);
    notifyListeners();

    debugPrint(
      'MASARI CLOUD: Synchronized ${cloudRows.length} activities for $tripId',
    );
  }

  // =====================================================
  // LOAD ACTIVITIES FROM LOCAL DATABASE AND CLOUD
  // =====================================================

  Future<void> loadActivities(String tripId) async {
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
    final db = await MasariDatabase.instance.database;
    await _createSyncQueue(db);

    try {
      final rows = await db.query(
        'activities',
        where: 'tripId = ?',
        whereArgs: [tripId],
        orderBy: 'dayNumber ASC, startTime ASC',
      );

      final loadedActivities = rows
          .map((row) => ActivityModel.fromMap(row))
          .toList();

      _activities[tripId] = loadedActivities;
      _loadedTrips.add(tripId);
      notifyListeners();

      debugPrint(
        'MASARI DATABASE: Loaded ${loadedActivities.length} activities for $tripId',
      );
    } catch (error, stackTrace) {
      debugPrint('ACTIVITY LOAD ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }

    // Cloud problems must not make existing local activities unavailable.
    if (_client.auth.currentUser != null) {
      try {
        await _syncWithCloud(db, tripId);
      } catch (error, stackTrace) {
        debugPrint('ACTIVITY CLOUD LOAD ERROR: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  // =====================================================
  // GET ALL ACTIVITIES
  // =====================================================

  List<ActivityModel> getActivities(String tripId) {
    if (!_loadedTrips.contains(tripId)) {
      unawaited(
        loadActivities(tripId).catchError((Object error) {
          debugPrint('ACTIVITY LOAD ERROR: $error');
        }),
      );
    }

    final result = List<ActivityModel>.from(_activities[tripId] ?? []);
    result.sort((a, b) {
      final dayComparison = a.dayNumber.compareTo(b.dayNumber);
      if (dayComparison != 0) return dayComparison;
      return a.startTime.compareTo(b.startTime);
    });

    return List.unmodifiable(result);
  }

  // =====================================================
  // GET ACTIVITIES BY DAY
  // =====================================================

  List<ActivityModel> getActivitiesByDay({
    required String tripId,
    required int dayNumber,
  }) {
    return List.unmodifiable(
      getActivities(
        tripId,
      ).where((activity) => activity.dayNumber == dayNumber),
    );
  }

  // =====================================================
  // STATISTICS
  // =====================================================

  int getActivityCount(String tripId) => getActivities(tripId).length;

  int getCompletedCount(String tripId) =>
      getActivities(tripId).where((activity) => activity.isCompleted).length;

  int getPendingCount(String tripId) =>
      getActivities(tripId).where((activity) => !activity.isCompleted).length;

  // =====================================================
  // GENERATE ACTIVITY ID
  // =====================================================

  String _generateId() {
    _idCounter++;
    return 'activity_${DateTime.now().microsecondsSinceEpoch}_$_idCounter';
  }

  // =====================================================
  // SAVE LOCAL SNAPSHOT AND QUEUE CLOUD CHANGES
  // =====================================================

  void _scheduleSave(String tripId, {Iterable<String> deletedIds = const []}) {
    unawaited(
      _persistTrip(tripId, deletedIds: deletedIds).catchError((Object error) {
        debugPrint('ACTIVITY SAVE ERROR: $error');
      }),
    );
  }

  Future<void> _persistTrip(
    String tripId, {
    Iterable<String> deletedIds = const [],
  }) {
    final deletedSnapshot = deletedIds.toSet();
    final previous = _writeQueues[tripId] ?? Future<void>.value();

    final next = previous
        .catchError((Object error) {
          debugPrint('PREVIOUS ACTIVITY WRITE ERROR: $error');
        })
        .then((_) async {
          final db = await MasariDatabase.instance.database;
          await _createSyncQueue(db);
          final snapshot = List<ActivityModel>.of(_activities[tripId] ?? []);

          await db.transaction((transaction) async {
            await transaction.delete(
              'activities',
              where: 'tripId = ?',
              whereArgs: [tripId],
            );

            final batch = transaction.batch();
            for (final activity in snapshot) {
              batch.insert(
                'activities',
                activity.toMap(),
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            }
            await batch.commit(noResult: true);

            // Queue active records for upsert and removed records for delete.
            if (_client.auth.currentUser != null) {
              for (final activity in snapshot) {
                await _queueOperation(
                  transaction,
                  activityId: activity.id,
                  tripId: tripId,
                  operation: 'upsert',
                  payload: _toCloudMap(activity),
                );
              }

              for (final activityId in deletedSnapshot) {
                await _queueOperation(
                  transaction,
                  activityId: activityId,
                  tripId: tripId,
                  operation: 'delete',
                );
              }
            }
          });

          debugPrint(
            'MASARI DATABASE: Saved ${snapshot.length} activities for $tripId',
          );

          if (_client.auth.currentUser != null) {
            await _flushPendingSafely(db);
          }
        });

    _writeQueues[tripId] = next;
    return next;
  }

  // =====================================================
  // ADD ACTIVITY
  // =====================================================

  ActivityModel addActivity({
    required String tripId,
    required int dayNumber,
    required String title,
    String location = '',
    required String startTime,
    String description = '',
  }) {
    final cleanTripId = tripId.trim();
    final cleanTitle = title.trim();
    final cleanLocation = location.trim();
    final cleanDescription = description.trim();
    final cleanTime = startTime.trim();

    if (cleanTripId.isEmpty) throw ArgumentError('معرّف الرحلة مطلوب');
    if (cleanTitle.isEmpty) throw ArgumentError('اسم النشاط مطلوب');
    if (dayNumber < 1) throw ArgumentError('رقم يوم الرحلة غير صحيح');
    if (!RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(cleanTime)) {
      throw ArgumentError('وقت النشاط غير صحيح');
    }
    if (!_loadedTrips.contains(cleanTripId)) {
      throw StateError('يجب تحميل أنشطة الرحلة قبل إضافة نشاط جديد');
    }

    final activities = _activities.putIfAbsent(cleanTripId, () => []);
    final activity = ActivityModel(
      id: _generateId(),
      tripId: cleanTripId,
      dayNumber: dayNumber,
      title: cleanTitle,
      location: cleanLocation,
      startTime: cleanTime,
      description: cleanDescription,
      isCompleted: false,
      createdAt: DateTime.now(),
    );

    activities.add(activity);
    notifyListeners();
    _scheduleSave(cleanTripId);
    return activity;
  }

  // =====================================================
  // UPDATE ACTIVITY
  // =====================================================

  bool updateActivity({
    required String tripId,
    required String activityId,
    int? dayNumber,
    String? title,
    String? location,
    String? startTime,
    String? description,
  }) {
    final activities = _activities[tripId];
    if (activities == null || !_loadedTrips.contains(tripId)) return false;

    final index = activities.indexWhere(
      (activity) => activity.id == activityId,
    );
    if (index == -1) return false;

    if (dayNumber != null && dayNumber < 1) {
      throw ArgumentError('رقم يوم الرحلة غير صحيح');
    }
    if (title != null && title.trim().isEmpty) {
      throw ArgumentError('اسم النشاط مطلوب');
    }
    if (startTime != null &&
        !RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(startTime.trim())) {
      throw ArgumentError('وقت النشاط غير صحيح');
    }

    activities[index] = activities[index].copyWith(
      dayNumber: dayNumber,
      title: title?.trim(),
      location: location?.trim(),
      startTime: startTime?.trim(),
      description: description?.trim(),
    );

    notifyListeners();
    _scheduleSave(tripId);
    return true;
  }

  // =====================================================
  // TOGGLE ACTIVITY COMPLETION
  // =====================================================

  bool toggleActivityCompletion({
    required String tripId,
    required String activityId,
  }) {
    final activities = _activities[tripId];
    if (activities == null || !_loadedTrips.contains(tripId)) return false;

    final index = activities.indexWhere(
      (activity) => activity.id == activityId,
    );
    if (index == -1) return false;

    activities[index] = activities[index].copyWith(
      isCompleted: !activities[index].isCompleted,
    );

    notifyListeners();
    _scheduleSave(tripId);
    return true;
  }

  // =====================================================
  // DELETE ACTIVITY
  // =====================================================

  bool deleteActivity({required String tripId, required String activityId}) {
    final activities = _activities[tripId];
    if (activities == null || !_loadedTrips.contains(tripId)) return false;

    final index = activities.indexWhere(
      (activity) => activity.id == activityId,
    );
    if (index == -1) return false;

    activities.removeAt(index);
    notifyListeners();
    _scheduleSave(tripId, deletedIds: [activityId]);
    return true;
  }

  // =====================================================
  // CLEAR ALL ACTIVITIES FOR A TRIP
  // =====================================================

  void clearTripActivities(String tripId) {
    final activities = _activities[tripId];
    if (activities == null || activities.isEmpty) return;

    final deletedIds = activities.map((activity) => activity.id).toList();
    activities.clear();
    notifyListeners();
    _scheduleSave(tripId, deletedIds: deletedIds);
  }
}
