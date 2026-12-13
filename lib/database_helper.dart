import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class UserProfile {
  final String name;
  final DateTime? birthDate;
  final int defaultPeriodDuration;
  final int defaultCycleLength;
  final String selectedFlowerId;

  const UserProfile({
    required this.name,
    this.birthDate,
    this.defaultPeriodDuration = 5,
    this.defaultCycleLength = 28,
    this.selectedFlowerId = 'sakayik',
  });

  UserProfile copyWith({
    String? name,
    DateTime? birthDate,
    int? defaultPeriodDuration,
    int? defaultCycleLength,
    String? selectedFlowerId,
  }) {
    return UserProfile(
      name: name ?? this.name,
      birthDate: birthDate ?? this.birthDate,
      defaultPeriodDuration:
          defaultPeriodDuration ?? this.defaultPeriodDuration,
      defaultCycleLength: defaultCycleLength ?? this.defaultCycleLength,
      selectedFlowerId: selectedFlowerId ?? this.selectedFlowerId,
    );
  }
}

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  static final List<DateTime> _webMemoryDates = [];
  static final Map<String, Map<String, dynamic>> _webMemoryLogs = {};
  static UserProfile? _webMemoryProfile;

  DatabaseHelper._init();

  SupabaseClient get _supabase => Supabase.instance.client;
  String? get _currentUserId => _supabase.auth.currentUser?.id;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('period_tracker.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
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
    await _createExtraTables(db);
  }

  Future<void> _onOpen(Database db) async {
    await _createExtraTables(db);
  }

  Future<void> _createExtraTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS daily_logs (
        log_date TEXT PRIMARY KEY,
        mood TEXT,
        symptoms TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS user_profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        name TEXT NOT NULL,
        birth_date TEXT,
        default_period_duration INTEGER NOT NULL,
        default_cycle_length INTEGER NOT NULL,
        selected_flower_id TEXT NOT NULL
      )
    ''');
  }

  /// Oturum kapatıldığında veya hesap silindiğinde yerel önbelleği temizler
  Future<void> clearLocalData() async {
    _webMemoryDates.clear();
    _webMemoryLogs.clear();
    _webMemoryProfile = null;
    if (kIsWeb) return;

    final db = await instance.database;
    await db.delete('periods');
    await db.delete('daily_logs');
    await db.delete('user_profile');
  }

  // --- PROFIL İŞLEMLERİ ---

  Future<UserProfile?> getUserProfile() async {
    final uid = _currentUserId;
    if (uid != null) {
      try {
        final data = await _supabase
            .from('profiles')
            .select()
            .eq('user_id', uid)
            .maybeSingle();

        if (data != null) {
          final birthStr = data['birth_date'] as String?;
          final profile = UserProfile(
            name: (data['name'] as String?) ?? 'Kendini her zaman çok sev',
            birthDate: (birthStr != null && birthStr.isNotEmpty)
                ? DateTime.parse(birthStr)
                : null,
            defaultPeriodDuration:
                (data['default_period_duration'] as int?) ?? 5,
            defaultCycleLength: (data['default_cycle_length'] as int?) ?? 28,
            selectedFlowerId:
                (data['selected_flower_id'] as String?) ?? 'sakayik',
          );
          await _saveProfileLocalOnly(profile);
          return profile;
        }
      } catch (e) {
        debugPrint('Supabase profil okuma hatası: $e');
      }
    }

    if (kIsWeb) return _webMemoryProfile;
    final db = await instance.database;
    final result = await db.query('user_profile', where: 'id = 1');
    if (result.isEmpty) return null;

    final row = result.first;
    final birthStr = row['birth_date'] as String?;
    return UserProfile(
      name: row['name'] as String,
      birthDate: (birthStr != null && birthStr.isNotEmpty)
          ? DateTime.parse(birthStr)
          : null,
      defaultPeriodDuration: (row['default_period_duration'] as int?) ?? 5,
      defaultCycleLength: (row['default_cycle_length'] as int?) ?? 28,
      selectedFlowerId: (row['selected_flower_id'] as String?) ?? 'sakayik',
    );
  }

  Future<void> saveUserProfile(UserProfile profile) async {
    await _saveProfileLocalOnly(profile);

    final uid = _currentUserId;
    if (uid != null) {
      try {
        await _supabase.from('profiles').upsert({
          'user_id': uid,
          'name': profile.name,
          'birth_date':
              profile.birthDate != null ? formatDate(profile.birthDate!) : null,
          'default_period_duration': profile.defaultPeriodDuration,
          'default_cycle_length': profile.defaultCycleLength,
          'selected_flower_id': profile.selectedFlowerId,
          'updated_at': DateTime.now().toIso8601String(),
        });
      } catch (e) {
        debugPrint('Supabase profil kaydetme hatası: $e');
      }
    }
  }

  Future<void> _saveProfileLocalOnly(UserProfile profile) async {
    if (kIsWeb) {
      _webMemoryProfile = profile;
      return;
    }
    final db = await instance.database;
    await db.insert(
      'user_profile',
      {
        'id': 1,
        'name': profile.name,
        'birth_date':
            profile.birthDate != null ? formatDate(profile.birthDate!) : '',
        'default_period_duration': profile.defaultPeriodDuration,
        'default_cycle_length': profile.defaultCycleLength,
        'selected_flower_id': profile.selectedFlowerId,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // --- REGL TARİHLERİ ---

  Future<void> insertPeriodDate(DateTime date) async {
    final dateString = formatDate(date);
    if (kIsWeb) {
      if (!_webMemoryDates.any((d) =>
          d.year == date.year && d.month == date.month && d.day == date.day)) {
        _webMemoryDates.add(DateTime(date.year, date.month, date.day));
      }
    } else {
      final db = await instance.database;
      await db.insert(
        'periods',
        {'start_date': dateString},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    final uid = _currentUserId;
    if (uid != null) {
      try {
        await _supabase.from('period_dates').upsert(
          {'user_id': uid, 'period_date': dateString},
          onConflict: 'user_id,period_date',
        );
      } catch (e) {
        debugPrint('Supabase tarih ekleme hatası: $e');
      }
    }
  }

  Future<void> deletePeriodDate(DateTime date) async {
    final dateString = formatDate(date);
    if (kIsWeb) {
      _webMemoryDates.removeWhere((d) =>
          d.year == date.year && d.month == date.month && d.day == date.day);
    } else {
      final db = await instance.database;
      await db.delete(
        'periods',
        where: 'start_date = ?',
        whereArgs: [dateString],
      );
    }

    final uid = _currentUserId;
    if (uid != null) {
      try {
        await _supabase
            .from('period_dates')
            .delete()
            .eq('user_id', uid)
            .eq('period_date', dateString);
      } catch (e) {
        debugPrint('Supabase tarih silme hatası: $e');
      }
    }
  }

  Future<List<DateTime>> getPeriodDates() async {
    final uid = _currentUserId;
    if (uid != null) {
      try {
        final rows = await _supabase
            .from('period_dates')
            .select('period_date')
            .eq('user_id', uid)
            .order('period_date', ascending: true);

        final cloudDates = (rows as List)
            .map((r) => DateTime.parse(r['period_date'] as String))
            .toList();

        if (!kIsWeb) {
          final db = await instance.database;
          await db.delete('periods');
          for (final d in cloudDates) {
            await db.insert(
              'periods',
              {'start_date': formatDate(d)},
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
        return cloudDates;
      } catch (e) {
        debugPrint('Supabase tarih okuma hatası: $e');
      }
    }

    if (kIsWeb) return List<DateTime>.from(_webMemoryDates);
    final db = await instance.database;
    final result = await db.query('periods', orderBy: 'start_date ASC');
    return result
        .map((json) => DateTime.parse(json['start_date'] as String))
        .toList();
  }

  // --- GÜNLÜK SEMPTOM & RUH HALİ KAYITLARI ---

  Future<void> saveDailyLog(
      DateTime date, String? mood, List<String> symptoms) async {
    final dateString = formatDate(date);
    final isEmptyLog = (mood == null || mood.isEmpty) && symptoms.isEmpty;

    if (kIsWeb) {
      if (isEmptyLog) {
        _webMemoryLogs.remove(dateString);
      } else {
        _webMemoryLogs[dateString] = {
          'mood': mood,
          'symptoms': List<String>.from(symptoms),
        };
      }
    } else {
      final db = await instance.database;
      if (isEmptyLog) {
        await db.delete('daily_logs',
            where: 'log_date = ?', whereArgs: [dateString]);
      } else {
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
    }

    final uid = _currentUserId;
    if (uid != null) {
      try {
        if (isEmptyLog) {
          await _supabase
              .from('daily_logs')
              .delete()
              .eq('user_id', uid)
              .eq('log_date', dateString);
        } else {
          await _supabase.from('daily_logs').upsert(
            {
              'user_id': uid,
              'log_date': dateString,
              'mood': mood ?? '',
              'symptoms': symptoms,
              'updated_at': DateTime.now().toIso8601String(),
            },
            onConflict: 'user_id,log_date',
          );
        }
      } catch (e) {
        debugPrint('Supabase günlük kayıt hatası: $e');
      }
    }
  }

  Future<Map<String, Map<String, dynamic>>> getDailyLogs() async {
    final uid = _currentUserId;
    if (uid != null) {
      try {
        final rows = await _supabase
            .from('daily_logs')
            .select('log_date, mood, symptoms')
            .eq('user_id', uid);

        final Map<String, Map<String, dynamic>> logsMap = {};
        for (final row in (rows as List)) {
          final dateStr = row['log_date'] as String;
          final moodStr = row['mood'] as String?;
          final rawSymptoms = row['symptoms'];
          final symptomList = rawSymptoms is List
              ? rawSymptoms.map((e) => e.toString()).toList()
              : <String>[];

          logsMap[dateStr] = {
            'mood': (moodStr != null && moodStr.isNotEmpty) ? moodStr : null,
            'symptoms': symptomList,
          };
        }
        return logsMap;
      } catch (e) {
        debugPrint('Supabase günlük okuma hatası: $e');
      }
    }

    if (kIsWeb) return Map<String, Map<String, dynamic>>.from(_webMemoryLogs);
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