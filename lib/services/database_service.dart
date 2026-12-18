import 'dart:async';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

/// Central SQLite singleton for log_app_offline.
///
/// Opens (or creates) the single on-device database file.
/// All services access data through [DatabaseService.instance.database].
///
/// Schema conventions:
///   - Primary keys: TEXT (UUID v4 strings)
///   - DateTime columns: INTEGER (millisecondsSinceEpoch)
///   - List<int> / List<String> columns: TEXT (JSON encoded)
///   - Nullable foreign keys: TEXT (null stored as SQL NULL)
class DatabaseService {
  DatabaseService._();

  static final DatabaseService instance = DatabaseService._();

  Database? _db;
  final StreamController<String> _dataChangedController =
      StreamController<String>.broadcast();
  bool _suppressNotifications = false;

  /// Broadcast stream emitting the source/table name whenever local data changes.
  Stream<String> get onDataChanged => _dataChangedController.stream;

  /// True while bulk restore/clear operations are suppressing change events.
  bool get isSuppressingNotifications => _suppressNotifications;

  /// Notifies listeners (e.g., debounced cloud backup) that local data changed.
  void notifyDataChanged([String source = 'db']) {
    if (_suppressNotifications || _dataChangedController.isClosed) return;
    _dataChangedController.add(source);
  }

  /// Executes [action] while suppressing [onDataChanged] emissions.
  Future<T> runWithoutNotifications<T>(Future<T> Function() action) async {
    final prev = _suppressNotifications;
    _suppressNotifications = true;
    try {
      return await action();
    } finally {
      _suppressNotifications = prev;
    }
  }

  /// Returns the open [Database], initializing it if needed.
  Future<Database> get database async {
    _db ??= await _openDatabase();
    return _db!;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Initialization
  // ─────────────────────────────────────────────────────────────────────────

  Future<Database> _openDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'log_app.db');

    return openDatabase(
      path,
      version: 7,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      // Enable WAL mode for better concurrent read performance
      onOpen: (db) async => await db.rawQuery('PRAGMA journal_mode=WAL;'),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Schema
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();

    // Activities
    batch.execute('''
      CREATE TABLE activities (
        id               TEXT PRIMARY KEY,
        name             TEXT NOT NULL,
        isActive         INTEGER NOT NULL DEFAULT 1,
        timestamp        INTEGER NOT NULL,
        trackingType     TEXT NOT NULL DEFAULT 'single',
        targetCount      INTEGER NOT NULL DEFAULT 1,
        reminderEnabled  INTEGER NOT NULL DEFAULT 1,
        repeatDays       TEXT NOT NULL DEFAULT '[]',
        scheduledTime    TEXT,
        startDate        INTEGER,
        endDate          INTEGER,
        subTaskTemplates TEXT NOT NULL DEFAULT '[]',
        description      TEXT NOT NULL DEFAULT '',
        category         TEXT,
        symbolType       TEXT,
        symbolValue      TEXT,
        skippable        INTEGER NOT NULL DEFAULT 0,
        points           INTEGER NOT NULL DEFAULT 10,
        weight           REAL NOT NULL DEFAULT 1.0,
        focusDuration    INTEGER NOT NULL DEFAULT 25,
        isPomodoroFocusEnabled INTEGER NOT NULL DEFAULT 0,
        pausedAt         INTEGER,
        resumeAt         INTEGER,
        createdAt        INTEGER NOT NULL
      )
    ''');
    
    // Tasks (belong to an activity, per-day)
    batch.execute('''
      CREATE TABLE tasks (
        id             TEXT PRIMARY KEY,
        activityId     TEXT NOT NULL,
        taskName       TEXT NOT NULL,
        timestamp      INTEGER NOT NULL,
        checked        INTEGER NOT NULL DEFAULT 0,
        symbolType     TEXT,
        symbolValue    TEXT,
        scheduledTime  TEXT,
        completionTime INTEGER,
        subTasks       TEXT NOT NULL DEFAULT '[]',
        notes          TEXT,
        createdAt      INTEGER NOT NULL,
        FOREIGN KEY (activityId) REFERENCES activities(id) ON DELETE CASCADE
      )
    ''');

    // Check-ins (activity completion records)
    batch.execute('''
      CREATE TABLE check_ins (
        id          TEXT PRIMARY KEY,
        activityId  TEXT NOT NULL,
        timestamp   INTEGER NOT NULL,
        checked     INTEGER NOT NULL DEFAULT 0,
        skipped     INTEGER NOT NULL DEFAULT 0,
        subTaskName TEXT,
        FOREIGN KEY (activityId) REFERENCES activities(id) ON DELETE CASCADE
      )
    ''');

    // Budget limits
    batch.execute('''
      CREATE TABLE budgets (
        id             TEXT PRIMARY KEY,
        name           TEXT NOT NULL,
        categoryName   TEXT NOT NULL,
        limit_amount   REAL NOT NULL DEFAULT 0,
        period         TEXT NOT NULL DEFAULT 'monthly',
        description    TEXT NOT NULL DEFAULT '',
        repeatDays     TEXT NOT NULL DEFAULT '[]',
        scheduledTime  TEXT,
        startDate      INTEGER,
        endDate        INTEGER,
        repeat         INTEGER NOT NULL DEFAULT 1,
        isActive       INTEGER NOT NULL DEFAULT 1,
        alertThreshold REAL NOT NULL DEFAULT 0.7,
        createdAt      INTEGER NOT NULL,
        updatedAt      INTEGER
      )
    ''');

    // Transactions (expenses/credits under a budget)
    batch.execute('''
      CREATE TABLE transactions (
        id            TEXT PRIMARY KEY,
        budgetId      TEXT NOT NULL,
        tag           TEXT NOT NULL DEFAULT '',
        description   TEXT NOT NULL DEFAULT '',
        amount        REAL NOT NULL,
        entryDate     INTEGER NOT NULL,
        expenseDate   INTEGER NOT NULL,
        isValidated   INTEGER NOT NULL DEFAULT 1,
        rawBody       TEXT,
        paymentMethod TEXT NOT NULL DEFAULT 'Cash',
        createdAt     INTEGER NOT NULL,
        FOREIGN KEY (budgetId) REFERENCES budgets(id) ON DELETE CASCADE
      )
    ''');

    // Budget settings (salary / income — single-row table)
    batch.execute('''
      CREATE TABLE budget_settings (
        key            TEXT PRIMARY KEY,
        value          TEXT NOT NULL
      )
    ''');

    // Pomodoro focus sessions (Firebase pomodoro_sessions)
    batch.execute('''
      CREATE TABLE pomodoro_sessions (
        id               TEXT PRIMARY KEY,
        activityId       TEXT NOT NULL,
        activityName     TEXT NOT NULL,
        symbol           TEXT NOT NULL DEFAULT '',
        durationMinutes  INTEGER NOT NULL DEFAULT 0,
        status           TEXT NOT NULL DEFAULT 'completed',
        startedAt        INTEGER,
        completedAt      INTEGER,
        updatedAt        INTEGER NOT NULL
      )
    ''');

    // Day planner items (Firebase day_plans)
    batch.execute('''
      CREATE TABLE day_plans (
        id           TEXT PRIMARY KEY,
        title        TEXT NOT NULL,
        priority     TEXT NOT NULL DEFAULT 'medium',
        dateKey      TEXT NOT NULL,
        isCompleted  INTEGER NOT NULL DEFAULT 0,
        activityId   TEXT,
        symbolValue  TEXT,
        createdAt    INTEGER NOT NULL,
        updatedAt    INTEGER NOT NULL
      )
    ''');

    // Singleton user profile (Firebase profile/default_user)
    batch.execute('''
      CREATE TABLE user_profile (
        id        TEXT PRIMARY KEY,
        name      TEXT NOT NULL DEFAULT '',
        email     TEXT NOT NULL DEFAULT '',
        photoUrl  TEXT,
        coins     INTEGER NOT NULL DEFAULT 0,
        xp        INTEGER NOT NULL DEFAULT 0,
        createdAt INTEGER NOT NULL,
        updatedAt INTEGER NOT NULL
      )
    ''');

    // Generic app settings key/value store
    batch.execute('''
      CREATE TABLE app_settings (
        key   TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    // Drive sync metadata key/value store
    batch.execute('''
      CREATE TABLE sync_metadata (
        key   TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    // Indexes for common offline queries
    batch.execute('CREATE INDEX idx_checkins_activity_timestamp ON check_ins(activityId, timestamp)');
    batch.execute('CREATE INDEX idx_tasks_activity_timestamp ON tasks(activityId, timestamp)');
    batch.execute('CREATE INDEX idx_transactions_budget_expense ON transactions(budgetId, expenseDate)');
    batch.execute('CREATE INDEX idx_pomodoro_sessions_started_at ON pomodoro_sessions(startedAt DESC)');
    batch.execute('CREATE INDEX idx_day_plans_date_completed ON day_plans(dateKey, isCompleted)');

    await batch.commit(noResult: true);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 3) {
      final tables = await _existingTables(db);
      if (!tables.contains('activities')) {
        await _onCreate(db, newVersion);
        return;
      }
      // Best-effort legacy upgrade: preserve rows and add later columns.
      await _addColumnIfMissing(db, 'activities', 'points', 'points INTEGER NOT NULL DEFAULT 10');
      await _addColumnIfMissing(db, 'activities', 'weight', 'weight REAL NOT NULL DEFAULT 1.0');
      await _addColumnIfMissing(db, 'activities', 'focusDuration', 'focusDuration INTEGER NOT NULL DEFAULT 25');
      await _addColumnIfMissing(db, 'activities', 'isPomodoroFocusEnabled', 'isPomodoroFocusEnabled INTEGER NOT NULL DEFAULT 0');
      if (tables.contains('tasks')) {
        await _addColumnIfMissing(db, 'tasks', 'notes', 'notes TEXT');
      }
    } else {
      if (oldVersion < 4) {
        await _addColumnIfMissing(db, 'activities', 'points', 'points INTEGER NOT NULL DEFAULT 10');
      }
      if (oldVersion < 5) {
        await _addColumnIfMissing(db, 'activities', 'weight', 'weight REAL NOT NULL DEFAULT 1.0');
        await _addColumnIfMissing(db, 'activities', 'focusDuration', 'focusDuration INTEGER NOT NULL DEFAULT 25');
        await _addColumnIfMissing(db, 'activities', 'isPomodoroFocusEnabled', 'isPomodoroFocusEnabled INTEGER NOT NULL DEFAULT 0');
      }
      if (oldVersion < 6) {
        await _addColumnIfMissing(db, 'tasks', 'notes', 'notes TEXT');
      }
    }

    if (oldVersion < 7) {
      await _addColumnIfMissing(db, 'activities', 'pausedAt', 'pausedAt INTEGER');
      await _addColumnIfMissing(db, 'activities', 'resumeAt', 'resumeAt INTEGER');
      await _addColumnIfMissing(db, 'budgets', 'updatedAt', 'updatedAt INTEGER');
      await _createPhase2Tables(db);
    }
  }

  Future<Set<String>> _existingTables(Database db) async {
    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    return rows.map((r) => r['name'] as String).toSet();
  }

  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String columnDefinition,
  ) async {
    final rows = await db.rawQuery('PRAGMA table_info($table)');
    final exists = rows.any((r) => r['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $columnDefinition');
    }
  }

  Future<void> _createPhase2Tables(Database db) async {
    final batch = db.batch();

    batch.execute('''
      CREATE TABLE IF NOT EXISTS pomodoro_sessions (
        id               TEXT PRIMARY KEY,
        activityId       TEXT NOT NULL,
        activityName     TEXT NOT NULL,
        symbol           TEXT NOT NULL DEFAULT '',
        durationMinutes  INTEGER NOT NULL DEFAULT 0,
        status           TEXT NOT NULL DEFAULT 'completed',
        startedAt        INTEGER,
        completedAt      INTEGER,
        updatedAt        INTEGER NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS day_plans (
        id           TEXT PRIMARY KEY,
        title        TEXT NOT NULL,
        priority     TEXT NOT NULL DEFAULT 'medium',
        dateKey      TEXT NOT NULL,
        isCompleted  INTEGER NOT NULL DEFAULT 0,
        activityId   TEXT,
        symbolValue  TEXT,
        createdAt    INTEGER NOT NULL,
        updatedAt    INTEGER NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS user_profile (
        id        TEXT PRIMARY KEY,
        name      TEXT NOT NULL DEFAULT '',
        email     TEXT NOT NULL DEFAULT '',
        photoUrl  TEXT,
        coins     INTEGER NOT NULL DEFAULT 0,
        xp        INTEGER NOT NULL DEFAULT 0,
        createdAt INTEGER NOT NULL,
        updatedAt INTEGER NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        key   TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE IF NOT EXISTS sync_metadata (
        key   TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    batch.execute('CREATE INDEX IF NOT EXISTS idx_checkins_activity_timestamp ON check_ins(activityId, timestamp)');
    batch.execute('CREATE INDEX IF NOT EXISTS idx_tasks_activity_timestamp ON tasks(activityId, timestamp)');
    batch.execute('CREATE INDEX IF NOT EXISTS idx_transactions_budget_expense ON transactions(budgetId, expenseDate)');
    batch.execute('CREATE INDEX IF NOT EXISTS idx_pomodoro_sessions_started_at ON pomodoro_sessions(startedAt DESC)');
    batch.execute('CREATE INDEX IF NOT EXISTS idx_day_plans_date_completed ON day_plans(dateKey, isCompleted)');

    await batch.commit(noResult: true);
  }
}
