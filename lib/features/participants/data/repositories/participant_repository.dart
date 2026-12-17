import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/database/masari_database.dart';
import '../models/participant_model.dart';

class ParticipantRepository extends ChangeNotifier {
  ParticipantRepository._internal();

  static final ParticipantRepository instance =
      ParticipantRepository._internal();

  final SupabaseClient _client = Supabase.instance.client;

  // Participants stored in memory after database loading.
  final Map<String, List<Participant>> _participants = {};

  // Track loaded and loading trips.
  final Set<String> _loadedTrips = {};
  final Map<String, Future<void>> _loadingTrips = {};

  // Serialize database and cloud writes for each trip.
  final Map<String, Future<void>> _writeQueues = {};

  int _idCounter = 0;

  // =====================================================
  // LOCAL SYNC QUEUE
  // =====================================================

  Future<void> _ensureSyncQueue(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS participant_sync_queue (
        tripId TEXT PRIMARY KEY,
        userId TEXT NOT NULL,
        updatedAt TEXT NOT NULL
      )
    ''');
  }

  Future<void> _queueTripSync(
    DatabaseExecutor executor, {
    required String tripId,
    required String userId,
  }) async {
    await executor.insert('participant_sync_queue', {
      'tripId': tripId,
      'userId': userId,
      'updatedAt': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // =====================================================
  // CLOUD MAPPING
  // =====================================================

  Map<String, dynamic> _toCloudMap(Participant participant, String tripId) {
    return {
      'id': participant.id,
      'trip_id': tripId,
      'name': participant.name,
      'email': participant.email,
      'role': participant.role.name,
      'status': participant.status.name,
      'joined_at': participant.joinedAt.toIso8601String(),
    };
  }

  Participant _fromCloudMap(Map<String, dynamic> map) {
    final roleName = map['role']?.toString();
    final statusName = map['status']?.toString();
    final rawJoinedAt = map['joined_at']?.toString();

    return Participant(
      id: map['id'].toString(),
      name: map['name']?.toString() ?? '',
      email: map['email']?.toString() ?? '',
      role: ParticipantRole.values.firstWhere(
        (item) => item.name == roleName,
        orElse: () => ParticipantRole.member,
      ),
      status: InvitationStatus.values.firstWhere(
        (item) => item.name == statusName,
        orElse: () => InvitationStatus.pending,
      ),
      joinedAt: DateTime.tryParse(rawJoinedAt ?? '') ?? DateTime.now(),
    );
  }

  Future<List<Map<String, dynamic>>> _fetchCloudParticipants(
    String tripId,
  ) async {
    final response = await _client
        .from('participants')
        .select()
        .eq('trip_id', tripId)
        .order('joined_at', ascending: true);

    return List<Map<String, dynamic>>.from(response);
  }

  // =====================================================
  // SYNC ONE TRIP TO SUPABASE
  // =====================================================

  Future<void> _syncTripToCloud(
    Database db, {
    required String tripId,
    required String userId,
    required List<Participant> participants,
  }) async {
    // Read current cloud IDs first. If this request fails, nothing is deleted.
    final existingResponse = await _client
        .from('participants')
        .select('id')
        .eq('trip_id', tripId);

    final existingRows = List<Map<String, dynamic>>.from(existingResponse);
    final existingIds = existingRows.map((row) => row['id'].toString()).toSet();

    final currentIds = participants.map((item) => item.id).toSet();

    // Upsert the complete current local snapshot.
    if (participants.isNotEmpty) {
      final payload = participants
          .map((item) => _toCloudMap(item, tripId))
          .toList();

      await _client.from('participants').upsert(payload, onConflict: 'id');
    }

    // Delete only cloud records for this trip that are absent locally.
    // This preserves participants belonging to every other trip.
    final removedIds = existingIds.difference(currentIds);

    for (final participantId in removedIds) {
      await _client
          .from('participants')
          .delete()
          .eq('id', participantId)
          .eq('trip_id', tripId);
    }

    // Clear the pending marker only after every cloud operation succeeds.
    await db.delete(
      'participant_sync_queue',
      where: 'tripId = ? AND userId = ?',
      whereArgs: [tripId, userId],
    );

    debugPrint(
      'MASARI CLOUD: Synchronized ${participants.length} participants '
      'for trip $tripId',
    );
  }

  // =====================================================
  // LOAD PARTICIPANTS FROM SQLITE AND SUPABASE
  // =====================================================

  Future<void> loadParticipants(String tripId) async {
    if (_loadedTrips.contains(tripId)) {
      await _retryPendingSync(tripId);
      return;
    }

    final existingLoad = _loadingTrips[tripId];

    if (existingLoad != null) {
      return existingLoad;
    }

    final future = _loadFromDatabase(tripId);
    _loadingTrips[tripId] = future;

    try {
      await future;
    } finally {
      _loadingTrips.remove(tripId);
    }
  }

  Future<void> _retryPendingSync(String tripId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      final previousWrite = _writeQueues[tripId];
      if (previousWrite != null) {
        await previousWrite.catchError((Object error) {
          debugPrint('PARTICIPANT PREVIOUS WRITE ERROR: $error');
        });
      }

      final db = await MasariDatabase.instance.database;
      await _ensureSyncQueue(db);

      final pendingRows = await db.query(
        'participant_sync_queue',
        where: 'tripId = ? AND userId = ?',
        whereArgs: [tripId, userId],
        limit: 1,
      );

      if (pendingRows.isEmpty) return;

      await _syncTripToCloud(
        db,
        tripId: tripId,
        userId: userId,
        participants: List<Participant>.of(_participants[tripId] ?? []),
      );
    } catch (error, stackTrace) {
      debugPrint('PARTICIPANT PENDING SYNC RETRY ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _loadFromDatabase(String tripId) async {
    final db = await MasariDatabase.instance.database;
    await _ensureSyncQueue(db);

    // Load local data first so it remains available even without internet.
    final localRows = await db.query(
      'participants',
      where: 'tripId = ?',
      whereArgs: [tripId],
      orderBy: 'joinedAt ASC',
    );

    var loadedParticipants = localRows
        .map((row) => Participant.fromMap(row))
        .toList();

    _participants[tripId] = loadedParticipants;
    notifyListeners();

    final userId = _client.auth.currentUser?.id;

    if (userId != null) {
      try {
        final pendingRows = await db.query(
          'participant_sync_queue',
          where: 'tripId = ? AND userId = ?',
          whereArgs: [tripId, userId],
          limit: 1,
        );

        if (pendingRows.isNotEmpty) {
          // Local edits were not confirmed by the cloud; retry them first.
          await _syncTripToCloud(
            db,
            tripId: tripId,
            userId: userId,
            participants: loadedParticipants,
          );
        } else {
          final cloudRows = await _fetchCloudParticipants(tripId);

          if (cloudRows.isNotEmpty) {
            // Cloud is authoritative when there are no pending local edits.
            loadedParticipants = cloudRows.map(_fromCloudMap).toList();

            await db.transaction((transaction) async {
              await transaction.delete(
                'participants',
                where: 'tripId = ?',
                whereArgs: [tripId],
              );

              final batch = transaction.batch();

              for (final participant in loadedParticipants) {
                batch.insert('participants', {
                  ...participant.toMap(),
                  'tripId': tripId,
                }, conflictAlgorithm: ConflictAlgorithm.replace);
              }

              await batch.commit(noResult: true);
            });
          } else if (loadedParticipants.isNotEmpty) {
            // First cloud sync: preserve and upload existing local records.
            await db.transaction((transaction) async {
              await _queueTripSync(transaction, tripId: tripId, userId: userId);
            });

            await _syncTripToCloud(
              db,
              tripId: tripId,
              userId: userId,
              participants: loadedParticipants,
            );
          }
        }
      } catch (error, stackTrace) {
        // Keep SQLite data available if Supabase is temporarily unavailable.
        debugPrint('PARTICIPANT CLOUD LOAD/SYNC ERROR: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }

    _participants[tripId] = loadedParticipants;
    _loadedTrips.add(tripId);

    notifyListeners();

    debugPrint(
      'MASARI DATABASE: Loaded ${loadedParticipants.length} participants '
      'for $tripId',
    );
  }

  // =====================================================
  // GET PARTICIPANTS
  // =====================================================

  List<Participant> getParticipants(String tripId) {
    if (!_loadedTrips.contains(tripId)) {
      unawaited(
        loadParticipants(tripId).catchError((Object error) {
          debugPrint('PARTICIPANT LOAD ERROR: $error');
        }),
      );
    }

    return List.unmodifiable(_participants[tripId] ?? []);
  }

  // =====================================================
  // GET PARTICIPANT BY ID
  // =====================================================

  Participant? getParticipant(String tripId, String participantId) {
    final participants = getParticipants(tripId);

    for (final participant in participants) {
      if (participant.id == participantId) {
        return participant;
      }
    }

    return null;
  }

  // =====================================================
  // COUNTS
  // =====================================================

  int getParticipantCount(String tripId) {
    return getParticipants(tripId).length;
  }

  int getAcceptedCount(String tripId) {
    return getParticipants(tripId)
        .where((participant) => participant.status == InvitationStatus.accepted)
        .length;
  }

  int getPendingCount(String tripId) {
    return getParticipants(tripId)
        .where((participant) => participant.status == InvitationStatus.pending)
        .length;
  }

  // =====================================================
  // GENERATE PARTICIPANT ID
  // =====================================================

  String _generateId() {
    _idCounter++;

    return 'participant_'
        '${DateTime.now().microsecondsSinceEpoch}_$_idCounter';
  }

  // =====================================================
  // SAVE ALL PARTICIPANTS LOCALLY, THEN SYNC TO CLOUD
  // =====================================================

  void _scheduleSave(String tripId) {
    unawaited(
      _persistTrip(tripId).catchError((Object error) {
        debugPrint('PARTICIPANT SAVE ERROR: $error');
      }),
    );
  }

  Future<void> _persistTrip(String tripId) {
    final previous = _writeQueues[tripId] ?? Future<void>.value();

    final next = previous
        .catchError((Object error) {
          debugPrint('PREVIOUS PARTICIPANT WRITE ERROR: $error');
        })
        .then((_) async {
          final db = await MasariDatabase.instance.database;
          await _ensureSyncQueue(db);

          final snapshot = List<Participant>.of(_participants[tripId] ?? []);
          final userId = _client.auth.currentUser?.id;

          await db.transaction((transaction) async {
            await transaction.delete(
              'participants',
              where: 'tripId = ?',
              whereArgs: [tripId],
            );

            final batch = transaction.batch();

            for (final participant in snapshot) {
              batch.insert('participants', {
                ...participant.toMap(),
                'tripId': tripId,
              }, conflictAlgorithm: ConflictAlgorithm.replace);
            }

            // Queue the snapshot in the same local transaction.
            if (userId != null) {
              await _queueTripSync(transaction, tripId: tripId, userId: userId);
            }

            await batch.commit(noResult: true);
          });

          debugPrint(
            'MASARI DATABASE: Saved ${snapshot.length} participants '
            'for $tripId',
          );

          if (userId != null) {
            try {
              await _syncTripToCloud(
                db,
                tripId: tripId,
                userId: userId,
                participants: snapshot,
              );
            } catch (error, stackTrace) {
              // Keep the queue marker so the next load can retry safely.
              debugPrint('PARTICIPANT CLOUD SAVE ERROR: $error');
              debugPrintStack(stackTrace: stackTrace);
            }
          }
        });

    _writeQueues[tripId] = next;

    return next;
  }

  // =====================================================
  // ADD PARTICIPANT
  // =====================================================

  Participant addParticipant({
    required String tripId,
    required String name,
    required String email,
    ParticipantRole role = ParticipantRole.member,
    InvitationStatus status = InvitationStatus.pending,
  }) {
    final cleanName = name.trim();
    final cleanEmail = email.trim().toLowerCase();

    if (cleanName.isEmpty) {
      throw ArgumentError('اسم المشارك مطلوب');
    }

    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      throw ArgumentError('البريد الإلكتروني غير صحيح');
    }

    final participants = _participants.putIfAbsent(tripId, () => []);

    final emailExists = participants.any(
      (participant) => participant.email.toLowerCase() == cleanEmail,
    );

    if (emailExists) {
      throw ArgumentError('هذا البريد الإلكتروني مضاف بالفعل إلى الرحلة');
    }

    // Ensure only one leader exists.
    if (role == ParticipantRole.leader) {
      for (var i = 0; i < participants.length; i++) {
        participants[i] = participants[i].copyWith(
          role: ParticipantRole.member,
        );
      }
    }

    final participant = Participant(
      id: _generateId(),
      name: cleanName,
      email: cleanEmail,
      role: role,
      status: status,
      joinedAt: DateTime.now(),
    );

    participants.add(participant);

    notifyListeners();
    _scheduleSave(tripId);

    return participant;
  }

  // =====================================================
  // UPDATE PARTICIPANT
  // =====================================================

  bool updateParticipant({
    required String tripId,
    required String participantId,
    String? name,
    String? email,
  }) {
    final participants = _participants[tripId];

    if (participants == null) return false;

    final index = participants.indexWhere(
      (participant) => participant.id == participantId,
    );

    if (index == -1) return false;

    final current = participants[index];

    final newName = name?.trim();
    final newEmail = email?.trim().toLowerCase();

    if (newName != null && newName.isEmpty) {
      throw ArgumentError('اسم المشارك مطلوب');
    }

    if (newEmail != null && (newEmail.isEmpty || !newEmail.contains('@'))) {
      throw ArgumentError('البريد الإلكتروني غير صحيح');
    }

    final emailExists =
        newEmail != null &&
        participants.any(
          (participant) =>
              participant.id != participantId &&
              participant.email.toLowerCase() == newEmail,
        );

    if (emailExists) {
      throw ArgumentError('البريد الإلكتروني مستخدم من مشارك آخر');
    }

    participants[index] = current.copyWith(name: newName, email: newEmail);

    notifyListeners();
    _scheduleSave(tripId);

    return true;
  }

  // =====================================================
  // UPDATE INVITATION STATUS
  // =====================================================

  bool updateInvitationStatus({
    required String tripId,
    required String participantId,
    required InvitationStatus status,
  }) {
    final participants = _participants[tripId];

    if (participants == null) return false;

    final index = participants.indexWhere(
      (participant) => participant.id == participantId,
    );

    if (index == -1) return false;

    participants[index] = participants[index].copyWith(status: status);

    notifyListeners();
    _scheduleSave(tripId);

    return true;
  }

  // =====================================================
  // SET TRIP LEADER
  // =====================================================

  bool setLeader({required String tripId, required String participantId}) {
    final participants = _participants[tripId];

    if (participants == null) return false;

    final leaderIndex = participants.indexWhere(
      (participant) => participant.id == participantId,
    );

    if (leaderIndex == -1) return false;

    for (var i = 0; i < participants.length; i++) {
      participants[i] = participants[i].copyWith(
        role: i == leaderIndex
            ? ParticipantRole.leader
            : ParticipantRole.member,
      );
    }

    notifyListeners();
    _scheduleSave(tripId);

    return true;
  }

  // =====================================================
  // REMOVE PARTICIPANT
  // =====================================================

  bool removeParticipant({
    required String tripId,
    required String participantId,
  }) {
    final participants = _participants[tripId];

    if (participants == null) return false;

    final index = participants.indexWhere(
      (participant) => participant.id == participantId,
    );

    if (index == -1) return false;

    participants.removeAt(index);

    notifyListeners();
    _scheduleSave(tripId);

    return true;
  }

  // =====================================================
  // CLEAR TRIP PARTICIPANTS
  // =====================================================

  void clearTripParticipants(String tripId) {
    if (!_participants.containsKey(tripId)) return;

    _participants[tripId]!.clear();

    notifyListeners();
    _scheduleSave(tripId);
  }
}
