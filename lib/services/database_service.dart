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
///   - `List<int>` / `List<String>` columns: TEXT (JSON encoded)
///   - Nullable foreign keys: TEXT (null stored as SQL NULL)
class DatabaseService {
  DatabaseService._();

  static final DatabaseService instance = DatabaseService._();

  Future<Database>? _dbFuture;
  final StreamController<String> _dataChangedController =
      StreamController<String>.broadcast();
  bool _suppressNotifications = false;
  Timer? _notifyDebounce;
  final Set<String> _pendingSources = {};

  /// Broadcast stream emitting the source/table name whenever local data changes.
  Stream<String> get onDataChanged => _dataChangedController.stream;

  /// True while bulk restore/clear operations are suppressing change events.
  bool get isSuppressingNotifications => _suppressNotifications;

  /// Notifies listeners (e.g., debounced cloud backup) that local data changed.
  ///
  /// Bursts of writes are coalesced so each stream listener re-runs its query
  /// once per burst instead of once per row.
  void notifyDataChanged([String source = 'db']) {
    if (_suppressNotifications || _dataChangedController.isClosed) return;
    _pendingSources.add(source);
    _notifyDebounce?.cancel();
    _notifyDebounce = Timer(const Duration(milliseconds: 120), () {
      if (_suppressNotifications || _dataChangedController.isClosed) {
        _pendingSources.clear();
        return;
      }
      final sources = List<String>.from(_pendingSources);
      _pendingSources.clear();
      for (final pending in sources) {
        _dataChangedController.add(pending);
      }
    });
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

  /// Returns the open [Database], initializing it exactly once even when
  /// several services request it concurrently.
  Future<Database> get database {
    final existing = _dbFuture;
    if (existing != null) return existing;

    final future = _openDatabase();
    _dbFuture = future;
    // Allow a retry if opening failed.
    future.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        if (identical(_dbFuture, future)) _dbFuture = null;
      },
    );
    return future;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // Initialization
  // ─────────────────────────────────────────────────────────────────────────

  Future<Database> _openDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'log_app.db');

    return openDatabase(
      path,
      version: 10,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onConfigure: (db) async {
        // Enforce declared foreign keys and keep WAL writes durable but fast.
        // PRAGMAs return a result row, so they must run through rawQuery.
        await db.rawQuery('PRAGMA foreign_keys = ON;');
        await db.rawQuery('PRAGMA synchronous = NORMAL;');
        await db.rawQuery('PRAGMA busy_timeout = 5000;');
      },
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
        defaultDurationMinutes INTEGER,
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
        pointsAwarded REAL,
        activityName TEXT,
        symbol      TEXT,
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

    _addV9Tables(batch);

    // Indexes for common offline queries
    batch.execute('CREATE INDEX IF NOT EXISTS idx_checkins_activity_timestamp ON check_ins(activityId, timestamp)');
    batch.execute('CREATE INDEX IF NOT EXISTS idx_tasks_activity_timestamp ON tasks(activityId, timestamp)');
    batch.execute('CREATE INDEX IF NOT EXISTS idx_transactions_budget_expense ON transactions(budgetId, expenseDate)');
    batch.execute('CREATE INDEX IF NOT EXISTS idx_pomodoro_sessions_started_at ON pomodoro_sessions(startedAt DESC)');
    batch.execute('CREATE INDEX IF NOT EXISTS idx_day_plans_date_completed ON day_plans(dateKey, isCompleted)');
    for (final statement in _v10Statements) {
      batch.execute(statement);
    }
    batch.execute('CREATE INDEX IF NOT EXISTS idx_fasting_start_time ON fasting_entries(startTime DESC)');
    batch.execute('CREATE INDEX IF NOT EXISTS idx_hour_log_end_time ON hour_log_entries(endTime DESC)');
    batch.execute('CREATE INDEX IF NOT EXISTS idx_udhar_contact_created ON udhar_entries(contactId, createdAt DESC)');
    batch.execute('CREATE INDEX IF NOT EXISTS idx_sticky_updated_at ON sticky_reminders(updatedAt DESC)');
    batch.execute('CREATE INDEX IF NOT EXISTS idx_rules_updated_at ON rules_secrets(updatedAt DESC)');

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

    if (oldVersion < 8) {
      await _addColumnIfMissing(db, 'check_ins', 'pointsAwarded', 'pointsAwarded REAL');
      await _addColumnIfMissing(db, 'check_ins', 'activityName', 'activityName TEXT');
      await _addColumnIfMissing(db, 'check_ins', 'symbol', 'symbol TEXT');
    }

    if (oldVersion < 9) {
      await _addColumnIfMissing(db, 'activities', 'defaultDurationMinutes', 'defaultDurationMinutes INTEGER');
      await _createV9Tables(db);
    }

    if (oldVersion < 10) {
      final batch = db.batch();
      for (final statement in _v10Statements) {
        batch.execute(statement);
      }
      await batch.commit(noResult: true);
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

  // ─────────────────────────────────────────────────────────────────────────
  // v9 tables (feature parity with log_app_firebase)
  // ─────────────────────────────────────────────────────────────────────────

  /// Adds v9 table statements to an existing [batch] (used by [_onCreate]).
  void _addV9Tables(Batch batch) {
    for (final statement in _v9Statements) {
      batch.execute(statement);
    }
  }

  /// Creates v9 tables with a fresh batch (used by [_onUpgrade]).
  Future<void> _createV9Tables(Database db) async {
    final batch = db.batch();
    _addV9Tables(batch);
    await batch.commit(noResult: true);
  }

  static const List<String> _v9Statements = [
    '''
      CREATE TABLE IF NOT EXISTS fasting_entries (
        id        TEXT PRIMARY KEY,
        startTime INTEGER NOT NULL,
        endTime   INTEGER,
        goalHours INTEGER NOT NULL DEFAULT 16
      )
    ''',
    '''
      CREATE TABLE IF NOT EXISTS hour_log_entries (
        id         TEXT PRIMARY KEY,
        label      TEXT NOT NULL,
        source     TEXT NOT NULL DEFAULT 'manual',
        appName    TEXT,
        activityId TEXT,
        startTime  INTEGER NOT NULL,
        endTime    INTEGER NOT NULL,
        note       TEXT,
        createdAt  INTEGER,
        updatedAt  INTEGER
      )
    ''',
    '''
      CREATE TABLE IF NOT EXISTS contacts (
        id               TEXT PRIMARY KEY,
        name             TEXT NOT NULL,
        phone            TEXT,
        upiId            TEXT,
        avatarColorIndex INTEGER NOT NULL DEFAULT 0,
        createdAt        INTEGER NOT NULL
      )
    ''',
    '''
      CREATE TABLE IF NOT EXISTS udhar_entries (
        id            TEXT PRIMARY KEY,
        contactId     TEXT NOT NULL,
        transactionId TEXT,
        direction     TEXT NOT NULL,
        amount        REAL NOT NULL,
        settledAmount REAL NOT NULL DEFAULT 0,
        status        TEXT NOT NULL DEFAULT 'pending',
        dueDate       INTEGER,
        notes         TEXT,
        createdAt     INTEGER NOT NULL,
        settledAt     INTEGER
      )
    ''',
    '''
      CREATE TABLE IF NOT EXISTS sticky_reminders (
        id             TEXT PRIMARY KEY,
        title          TEXT NOT NULL DEFAULT '',
        content        TEXT NOT NULL DEFAULT '',
        colorIndex     INTEGER NOT NULL DEFAULT 0,
        isAcknowledged INTEGER NOT NULL DEFAULT 0,
        acknowledgedAt INTEGER,
        createdAt      INTEGER NOT NULL,
        updatedAt      INTEGER NOT NULL
      )
    ''',
    '''
      CREATE TABLE IF NOT EXISTS rules_secrets (
        id        TEXT PRIMARY KEY,
        title     TEXT NOT NULL DEFAULT '',
        content   TEXT NOT NULL DEFAULT '',
        isPinned  INTEGER NOT NULL DEFAULT 0,
        createdAt INTEGER NOT NULL,
        updatedAt INTEGER NOT NULL
      )
    ''',
    'CREATE INDEX IF NOT EXISTS idx_fasting_start_time ON fasting_entries(startTime DESC)',
    'CREATE INDEX IF NOT EXISTS idx_hour_log_end_time ON hour_log_entries(endTime DESC)',
    'CREATE INDEX IF NOT EXISTS idx_udhar_contact_created ON udhar_entries(contactId, createdAt DESC)',
    'CREATE INDEX IF NOT EXISTS idx_sticky_updated_at ON sticky_reminders(updatedAt DESC)',
    'CREATE INDEX IF NOT EXISTS idx_rules_updated_at ON rules_secrets(updatedAt DESC)',
  ];

  /// Extra indexes for hot query paths (v10).
  static const List<String> _v10Statements = [
    'CREATE INDEX IF NOT EXISTS idx_tasks_timestamp ON tasks(timestamp)',
    'CREATE INDEX IF NOT EXISTS idx_checkins_timestamp ON check_ins(timestamp DESC)',
    'CREATE INDEX IF NOT EXISTS idx_transactions_expense_date ON transactions(expenseDate DESC)',
    'CREATE INDEX IF NOT EXISTS idx_pomodoro_sessions_completed_at ON pomodoro_sessions(completedAt DESC)',
  ];
}
