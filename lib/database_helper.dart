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
    // Windows ve masaüstü ortamlarında SQLite'ın çalışması için gerekli ayar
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
    );
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE periods (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        start_date TEXT NOT NULL UNIQUE
      )
    ''');
  }

  // Yeni regl başlangıç tarihi ekler (veya varsa günceller)
  Future<void> insertPeriodDate(DateTime date) async {
    final db = await instance.database;
    final dateString = _formatDate(date);
    await db.insert(
      'periods',
      {'start_date': dateString},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Seçili tarihi siler
  Future<void> deletePeriodDate(DateTime date) async {
    final db = await instance.database;
    final dateString = _formatDate(date);
    await db.delete(
      'periods',
      where: 'start_date = ?',
      whereArgs: [dateString],
    );
  }

  // Kayıtlı tüm tarihleri eskiden yeniye sıralı getirir
  Future<List<DateTime>> getPeriodDates() async {
    final db = await instance.database;
    final result = await db.query('periods', orderBy: 'start_date ASC');
    return result.map((json) => DateTime.parse(json['start_date'] as String)).toList();
  }

  String _formatDate(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }
}