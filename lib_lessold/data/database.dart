import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Opens (and on first run creates) the SQLite database file on the device.
Future<Database> openAppDatabase() async {
  final dir = await getDatabasesPath();
  return openDatabase(
    p.join(dir, 'fritter.db'),
    version: 2,
    onCreate: (db, version) async {
      await db.execute('''
        CREATE TABLE profiles (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE categories (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          profile_id INTEGER NOT NULL,
          name TEXT NOT NULL,
          is_preset INTEGER NOT NULL DEFAULT 0
        )
      ''');
      await db.execute('''
        CREATE TABLE expenses (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          profile_id INTEGER NOT NULL,
          category_id INTEGER NOT NULL,
          name TEXT NOT NULL,
          description TEXT,
          amount_cents INTEGER NOT NULL,
          currency TEXT NOT NULL,
          rate REAL NOT NULL,
          php_cents INTEGER NOT NULL,
          date TEXT NOT NULL,
          subscription_id INTEGER,
          deleted_at TEXT
        )
      ''');
      await db.execute('''
        CREATE TABLE subscriptions (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          profile_id INTEGER NOT NULL,
          name TEXT NOT NULL,
          description TEXT,
          amount_cents INTEGER NOT NULL,
          currency TEXT NOT NULL,
          frequency TEXT NOT NULL,
          next_due TEXT NOT NULL,
          paused INTEGER NOT NULL DEFAULT 0,
          deleted_at TEXT
        )
      ''');
      await db.execute('''
        CREATE TABLE budgets (
          profile_id INTEGER NOT NULL,
          period TEXT NOT NULL,
          amount_cents INTEGER NOT NULL,
          PRIMARY KEY (profile_id, period)
        )
      ''');
    },
    // Runs when an older database file is found on the phone. Existing data
    // is kept: we only reshape the budgets table.
    onUpgrade: (db, oldVersion, newVersion) async {
      if (oldVersion < 2) {
        // Version 1 allowed one budget per profile. Version 2 allows one per
        // profile AND period (daily, weekly, monthly).
        await db.execute('ALTER TABLE budgets RENAME TO budgets_old');
        await db.execute('''
          CREATE TABLE budgets (
            profile_id INTEGER NOT NULL,
            period TEXT NOT NULL,
            amount_cents INTEGER NOT NULL,
            PRIMARY KEY (profile_id, period)
          )
        ''');
        await db.execute('''
          INSERT INTO budgets (profile_id, period, amount_cents)
          SELECT profile_id, period, amount_cents FROM budgets_old
        ''');
        await db.execute('DROP TABLE budgets_old');
      }
    },
  );
}
