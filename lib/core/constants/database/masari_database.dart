import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class MasariDatabase {
  MasariDatabase._internal();

  static final MasariDatabase instance = MasariDatabase._internal();

  Database? _database;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    final databaseDirectory = await getDatabasesPath();
    final databasePath = join(databaseDirectory, 'masari.db');

    _database = await openDatabase(
      databasePath,
      version: 5,

      // Create all tables for new installations.
      onCreate: (db, version) async {
        await _createTripsTable(db);
        await _createExpensesTable(db);
        await _createParticipantsTable(db);
        await _createActivitiesTable(db);
        await _createDestinationsTable(db);
      },

      // Upgrade without deleting existing data.
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createExpensesTable(db);
        }

        if (oldVersion < 3) {
          await _createParticipantsTable(db);
        }

        if (oldVersion < 4) {
          await _createActivitiesTable(db);
        }

        if (oldVersion < 5) {
          await _createDestinationsTable(db);
        }
      },
    );

    return _database!;
  }

  // =====================================================
  // TRIPS TABLE
  // =====================================================

  Future<void> _createTripsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS trips (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        destination TEXT NOT NULL,
        startDate TEXT NOT NULL,
        endDate TEXT NOT NULL,
        budget REAL,
        participants INTEGER NOT NULL,
        notes TEXT NOT NULL
      )
    ''');
  }

  // =====================================================
  // EXPENSES TABLE
  // =====================================================

  Future<void> _createExpensesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS expenses (
        id TEXT PRIMARY KEY,
        tripId TEXT NOT NULL,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        date TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_expenses_tripId
      ON expenses(tripId)
    ''');
  }

  // =====================================================
  // PARTICIPANTS TABLE
  // =====================================================

  Future<void> _createParticipantsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS participants (
        id TEXT PRIMARY KEY,
        tripId TEXT NOT NULL,
        name TEXT NOT NULL,
        email TEXT NOT NULL,
        role TEXT NOT NULL,
        status TEXT NOT NULL,
        joinedAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_participants_tripId
      ON participants(tripId)
    ''');
  }

  // =====================================================
  // ACTIVITIES TABLE
  // =====================================================

  Future<void> _createActivitiesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS activities (
        id TEXT PRIMARY KEY,
        tripId TEXT NOT NULL,
        dayNumber INTEGER NOT NULL,
        title TEXT NOT NULL,
        location TEXT NOT NULL DEFAULT '',
        startTime TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        isCompleted INTEGER NOT NULL DEFAULT 0,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_activities_tripId
      ON activities(tripId)
    ''');
  }

  // =====================================================
  // DESTINATIONS TABLE
  // =====================================================

  Future<void> _createDestinationsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS destinations (
        id TEXT PRIMARY KEY,
        tripId TEXT NOT NULL,
        name TEXT NOT NULL,
        address TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_destinations_tripId
      ON destinations(tripId)
    ''');
  }
}
