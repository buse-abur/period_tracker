import 'dart:io';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('period_tracker.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
      onOpen: _onOpen,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE periods (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        start_date TEXT NOT NULL UNIQUE
      )
    ''');
    await _createDailyLogsTable(db);
  }

  Future<void> _onOpen(Database db) async {
    await _createDailyLogsTable(db);
  }

  Future<void> _createDailyLogsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS daily_logs (
        log_date TEXT PRIMARY KEY,
        mood TEXT,
        symptoms TEXT
      )
    ''');
  }

  Future<void> insertPeriodDate(DateTime date) async {
    final db = await instance.database;
    final dateString = formatDate(date);
    await db.insert(
      'periods',
      {'start_date': dateString},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deletePeriodDate(DateTime date) async {
    final db = await instance.database;
    final dateString = formatDate(date);
    await db.delete(
      'periods',
      where: 'start_date = ?',
      whereArgs: [dateString],
    );
  }

  Future<List<DateTime>> getPeriodDates() async {
    final db = await instance.database;
    final result = await db.query('periods', orderBy: 'start_date ASC');
    return result.map((json) => DateTime.parse(json['start_date'] as String)).toList();
  }

  Future<void> saveDailyLog(DateTime date, String? mood, List<String> symptoms) async {
    final db = await instance.database;
    final dateString = formatDate(date);

    if ((mood == null || mood.isEmpty) && symptoms.isEmpty) {
      await db.delete('daily_logs', where: 'log_date = ?', whereArgs: [dateString]);
      return;
    }

    await db.insert(
      'daily_logs',
      {
        'log_date': dateString,
        'mood': mood ?? '',
        'symptoms': symptoms.join(','),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, Map<String, dynamic>>> getDailyLogs() async {
    final db = await instance.database;
    final result = await db.query('daily_logs');
    final Map<String, Map<String, dynamic>> logsMap = {};

    for (var row in result) {
      final dateStr = row['log_date'] as String;
      final moodStr = row['mood'] as String?;
      final symptomsStr = row['symptoms'] as String?;
      logsMap[dateStr] = {
        'mood': (moodStr != null && moodStr.isNotEmpty) ? moodStr : null,
        'symptoms': (symptomsStr != null && symptomsStr.isNotEmpty)
            ? symptomsStr.split(',')
            : <String>[],
      };
    }
    return logsMap;
  }

  String formatDate(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }
}
