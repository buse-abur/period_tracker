import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'database_helper.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'login_screen.dart';
import 'profile_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
  url: 'https://wdnaznvzeqykgalraftj.supabase.co',
  publishableKey: 'sb_publishable_uMgRVOGrnNVU-A5r9k1AHA_o7DrrzMy',
);

  runApp(const PeriodTrackerApp());
}

class PeriodTrackerApp extends StatelessWidget {
  const PeriodTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bloom & Cycle',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0E0B14),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE5989B),
          brightness: Brightness.dark,
        ),
      ),
      home: StreamBuilder<AuthState>(
        stream: Supabase.instance.client.auth.onAuthStateChange,
        builder: (context, snapshot) {
          final event = snapshot.data?.event;
          final session = Supabase.instance.client.auth.currentSession;

          if (event == AuthChangeEvent.passwordRecovery) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _showNewPasswordDialog(context);
            });
          }

          if (session != null) {
            return const CalendarScreen();
          }
          return const LoginScreen();
        },
      ),
    );
  }

  void _showNewPasswordDialog(BuildContext context) {
    final passController = TextEditingController();
    bool isSaving = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1A1226),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: const BorderSide(color: Color(0xFFE8A2C8), width: 0.8),
              ),
              title: const Text(
                'Yeni Şifre Belirle',
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
              content: TextField(
                controller: passController,
                obscureText: true,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Yeni Şifre (En az 6 karakter)',
                  labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
                  prefixIcon: const Icon(Icons.lock_reset_rounded, color: Colors.white60),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.05),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('İptal', style: TextStyle(color: Colors.white60)),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final newPass = passController.text.trim();
                          if (newPass.length < 6) return;
                          setDialogState(() => isSaving = true);
                          try {
                            await Supabase.instance.client.auth.updateUser(
                              UserAttributes(password: newPass),
                            );
                            if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                          } finally {
                            if (dialogCtx.mounted) setDialogState(() => isSaving = false);
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD884B4),
                    foregroundColor: const Color(0xFF160B1E),
                  ),
                  child: const Text('Kaydet'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class FlowerThemeOption {
  final String id;
  final String name;
  final String assetPath;
  final Color primaryGlow;
  final Color secondaryGlow;
  final Color petalColor;

  const FlowerThemeOption({
    required this.id,
    required this.name,
    required this.assetPath,
    required this.primaryGlow,
    required this.secondaryGlow,
    required this.petalColor,
  });
}

class BloomStageInfo {
  final String phaseTitle;
  final String flowerTitle;
  final String description;
  final double zoomScale;
  final double brightnessOpacity;
  final bool isSheddingPetals;

  const BloomStageInfo({
    required this.phaseTitle,
    required this.flowerTitle,
    required this.description,
    required this.zoomScale,
    required this.brightnessOpacity,
    required this.isSheddingPetals,
  });
}

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen>
    with SingleTickerProviderStateMixin {
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  List<DateTime> _savedDates = [];
  Map<String, Map<String, dynamic>> _dailyLogs = {};
  UserProfile? _userProfile;
  bool _isLoading = true;
  late AnimationController _petalController;
  late String _currentGreeting;

  final List<String> _sweetGreetings = const [
    'Merhaba çiçeğim 🌸',
    'Nasılsın güneşim ☀️',
    'İyi misin birtanem 🦋',
    'Bugün harika görünüyorsun 🌿',
    'Işığın parlıyor güzellik ✨',
    'Kendini her zaman çok sev 🌷',
  ];

  final List<FlowerThemeOption> _flowerThemes = const [
    FlowerThemeOption(
      id: 'sakayik',
      name: 'Pembe Şakayık',
      assetPath: 'assets/images/sakayik.jpeg',
      primaryGlow: Color(0xFFE899B5),
      secondaryGlow: Color(0xFF4A2538),
      petalColor: Color(0xFFF4B6CC),
    ),
    FlowerThemeOption(
      id: 'mavi_cicek',
      name: 'Gece Mavisi',
      assetPath: 'assets/images/mavi_cicek.jpeg',
      primaryGlow: Color(0xFF6495ED),
      secondaryGlow: Color(0xFF142442),
      petalColor: Color(0xFF8BB4F7),
    ),
    FlowerThemeOption(
      id: 'zambak_pembe',
      name: 'Pembe Zambak',
      assetPath: 'assets/images/zambak_pembe.jpeg',
      primaryGlow: Color(0xFFD988A6),
      secondaryGlow: Color(0xFF3D2233),
      petalColor: Color(0xFFEBA8C0),
    ),
    FlowerThemeOption(
      id: 'zambak_kirmizi',
      name: 'Kırmızı Zambak',
      assetPath: 'assets/images/zambak_kirmizi.jpeg',
      primaryGlow: Color(0xFFD9535F),
      secondaryGlow: Color(0xFF3B151B),
      petalColor: Color(0xFFE87A84),
    ),
    FlowerThemeOption(
      id: 'zambak_beyaz',
      name: 'Beyaz Zambak',
      assetPath: 'assets/images/zambak_beyaz.jpeg',
      primaryGlow: Color(0xFFD8D4E6),
      secondaryGlow: Color(0xFF282536),
      petalColor: Color(0xFFEAE7F5),
    ),
    FlowerThemeOption(
      id: 'lotus',
      name: 'Pembe Lotus',
      assetPath: 'assets/images/lotus.jpeg',
      primaryGlow: Color(0xFFE5A1B8),
      secondaryGlow: Color(0xFF3E2434),
      petalColor: Color(0xFFF5C2D3),
    ),
    FlowerThemeOption(
      id: 'mor_cicek',
      name: 'Ay Işığı Çiçeği',
      assetPath: 'assets/images/mor_cicek.jpeg',
      primaryGlow: Color(0xFFB39DDB),
      secondaryGlow: Color(0xFF231936),
      petalColor: Color(0xFFD8C8F5),
    ),
  ];

  late FlowerThemeOption _selectedFlower;

  final List<Map<String, String>> _moodOptions = [
    {'label': 'Mutlu', 'emoji': '😊'},
    {'label': 'Enerjik', 'emoji': '✨'},
    {'label': 'Sakin', 'emoji': '🌿'},
    {'label': 'Yorgun', 'emoji': '😴'},
    {'label': 'Hassas', 'emoji': '🥺'},
    {'label': 'Stresli', 'emoji': '🌪️'},
  ];

  final List<Map<String, String>> _symptomOptions = [
    {'label': 'Kramplar', 'emoji': '💢'},
    {'label': 'Baş Ağrısı', 'emoji': '🤕'},
    {'label': 'Şişkinlik', 'emoji': '🎈'},
    {'label': 'Tatlı İsteği', 'emoji': '🍫'},
    {'label': 'Bel Ağrısı', 'emoji': '🧘‍♀️'},
  ];

  @override
  void initState() {
    super.initState();
    _selectedFlower = _flowerThemes.first;
    _selectedDay = _normalize(DateTime.now());
    _currentGreeting = _sweetGreetings[Random().nextInt(_sweetGreetings.length)];
    _petalController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();
    _initializeApp();
  }

  @override
  void dispose() {
    _petalController.dispose();
    super.dispose();
  }

  DateTime _normalize(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  Future<void> _initializeApp() async {
    final profile = await DatabaseHelper.instance.getUserProfile();
    final dates = await DatabaseHelper.instance.getPeriodDates();
    final logs = await DatabaseHelper.instance.getDailyLogs();

    setState(() {
      _userProfile = profile;
      if (profile != null) {
        _selectedFlower = _flowerThemes.firstWhere(
          (f) => f.id == profile.selectedFlowerId,
          orElse: () => _flowerThemes.first,
        );
      }
      _savedDates = dates.map(_normalize).toList()..sort();
      _dailyLogs = logs;
      _isLoading = false;
    });

    if (profile == null && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showWelcomeProfileDialog(isInitialSetup: true);
      });
    }
  }

  Future<void> _reloadData() async {
    final dates = await DatabaseHelper.instance.getPeriodDates();
    final logs = await DatabaseHelper.instance.getDailyLogs();
    setState(() {
      _savedDates = dates.map(_normalize).toList()..sort();
      _dailyLogs = logs;
    });
  }

  bool get _isUserBirthday {
    final birth = _userProfile?.birthDate;
    if (birth == null) return false;
    final now = DateTime.now();
    return birth.month == now.month && birth.day == now.day;
  }

  bool _isPeriodDay(DateTime day) {
    return _savedDates.any((savedDate) => isSameDay(savedDate, day));
  }

  List<List<DateTime>> _getCycleClusters() {
    if (_savedDates.isEmpty) return [];
    List<List<DateTime>> clusters = [];
    List<DateTime> currentCluster = [_savedDates.first];

    for (int i = 1; i < _savedDates.length; i++) {
      final diff = _savedDates[i].difference(_savedDates[i - 1]).inDays;
      if (diff <= 1) {
        currentCluster.add(_savedDates[i]);
      } else {
        clusters.add(currentCluster);
        currentCluster = [_savedDates[i]];
      }
    }
    clusters.add(currentCluster);
    return clusters;
  }

  int _calculateAverageCycleLength() {
    final defaultCycle = _userProfile?.defaultCycleLength ?? 28;
    final clusters = _getCycleClusters();
    if (clusters.length < 2) return defaultCycle;

    List<int> cycleLengths = [];
    for (int i = 1; i < clusters.length; i++) {
      final diff = clusters[i].first.difference(clusters[i - 1].first).inDays;
      if (diff > 0) cycleLengths.add(diff);
    }
    if (cycleLengths.isEmpty) return defaultCycle;

    final recentCycles = cycleLengths.length > 6
        ? cycleLengths.sublist(cycleLengths.length - 6)
        : cycleLengths;
    final totalDays = recentCycles.reduce((a, b) => a + b);
    return (totalDays / recentCycles.length).round();
  }

  int _calculateAveragePeriodDuration() {
    final defaultDur = _userProfile?.defaultPeriodDuration ?? 5;
    final clusters = _getCycleClusters();
    if (clusters.isEmpty) return defaultDur;

    final completedClusters = clusters.where((c) => c.length >= 2).toList();
    if (completedClusters.isEmpty) return defaultDur;

    final recentClusters = completedClusters.length > 6
        ? completedClusters.sublist(completedClusters.length - 6)
        : completedClusters;
    final totalDuration =
        recentClusters.fold<int>(0, (sum, c) => sum + c.length);
    return (totalDuration / recentClusters.length).round();
  }

  List<DateTime>? _getActiveClusterForSelection() {
    final clusters = _getCycleClusters();
    if (clusters.isEmpty || _selectedDay == null) return null;

    final lastCluster = clusters.last;
    final daysFromStart = _selectedDay!.difference(lastCluster.first).inDays;
    if (daysFromStart >= 0 && daysFromStart <= 12) {
      return lastCluster;
    }
    return null;
  }

  DateTime? _getEstimatedEndDateForActiveCycle() {
    final clusters = _getCycleClusters();
    if (clusters.isEmpty) return null;

    final today = _normalize(DateTime.now());
    final lastCluster = clusters.last;
    final avgDuration = _calculateAveragePeriodDuration();
    final estimatedEnd =
        lastCluster.first.add(Duration(days: avgDuration - 1));

    final daysSinceStart = today.difference(lastCluster.first).inDays;
    if (daysSinceStart >= 0 && daysSinceStart < avgDuration) {
      return estimatedEnd;
    }
    return null;
  }

  DateTime? _getNextPredictedStart() {
    final clusters = _getCycleClusters();
    if (clusters.isEmpty) return null;
    return clusters.last.first
        .add(Duration(days: _calculateAverageCycleLength()));
  }

  bool _isPredictedPeriodDay(DateTime day) {
    final clusters = _getCycleClusters();
    if (clusters.isEmpty) return false;
    final avgDuration = _calculateAveragePeriodDuration();

    final lastCluster = clusters.last;
    for (int i = 0; i < avgDuration; i++) {
      final candidate = lastCluster.first.add(Duration(days: i));
      if (!_isPeriodDay(candidate) && isSameDay(candidate, day)) {
        return true;
      }
    }

    final nextStart = _getNextPredictedStart();
    if (nextStart != null) {
      for (int i = 0; i < avgDuration; i++) {
        if (isSameDay(nextStart.add(Duration(days: i)), day)) return true;
      }
    }
    return false;
  }

  bool _isFertileDay(DateTime day) {
    final nextStart = _getNextPredictedStart();
    if (nextStart == null) return false;
    final ovulationDay = nextStart.subtract(const Duration(days: 14));
    for (int i = -3; i <= 1; i++) {
      if (isSameDay(ovulationDay.add(Duration(days: i)), day)) return true;
    }
    return false;
  }

  int _getCurrentCycleDay() {
    final clusters = _getCycleClusters();
    if (clusters.isEmpty) return 1;
    final referenceDate = _selectedDay ?? _normalize(DateTime.now());
    final avgCycle = _calculateAverageCycleLength();
    final diff = referenceDate.difference(clusters.last.first).inDays;
    if (diff < 0) return 1;
    return (diff % avgCycle) + 1;
  }

  BloomStageInfo _getBloomStageInfo() {
    final cycleDay = _getCurrentCycleDay();
    final avgCycle = _calculateAverageCycleLength();
    final avgDuration = _calculateAveragePeriodDuration();
    final ovulationCenter = (avgCycle - 14).clamp(avgDuration + 2, avgCycle - 4);

    if (cycleDay <= avgDuration) {
      final progress = cycleDay / avgDuration;
      return BloomStageInfo(
        phaseTitle: 'Menstrüel Faz (Regl) • Kapalı Tomurcuk',
        flowerTitle: _selectedFlower.name,
        description:
            'Tomurcuk evresi: Bedeninin dinlendiği, yapraklarını içine kapatıp yenilenme için enerji topladığı doğal arınma günleri.',
        zoomScale: 0.94 + (progress * 0.04),
        brightnessOpacity: 0.56 + (progress * 0.08),
        isSheddingPetals: false,
      );
    }

    if (cycleDay < ovulationCenter - 2) {
      final span = (ovulationCenter - 2 - avgDuration).clamp(1, 15);
      final progress = ((cycleDay - avgDuration) / span).clamp(0.0, 1.0);
      return BloomStageInfo(
        phaseTitle: 'Foliküler Faz • Aralanan Yapraklar',
        flowerTitle: _selectedFlower.name,
        description:
            'Aralanan yapraklar evresi: Östrojenin yükselişiyle tomurcuğun güneşe doğru yavaşça açıldığı, canlılık ve üretkenlik dönemi.',
        zoomScale: 0.98 + (progress * 0.05),
        brightnessOpacity: 0.64 + (progress * 0.12),
        isSheddingPetals: false,
      );
    }

    if (cycleDay <= ovulationCenter + 2) {
      return BloomStageInfo(
        phaseTitle: 'Ovulasyon (Yumurtlama) • Tam Çiçek Açma',
        flowerTitle: _selectedFlower.name,
        description:
            'Tam çiçek açma evresi: Çiçeğin tüm yapraklarını zarafetle sergilediği, enerjinin ve ışıltının zirveye ulaştığı günler.',
        zoomScale: 1.05,
        brightnessOpacity: 0.84,
        isSheddingPetals: false,
      );
    }

    return BloomStageInfo(
      phaseTitle: 'Luteal Faz • Hafif Yaprak Dökümü',
      flowerTitle: _selectedFlower.name,
      description:
          'Yaprak dökümü evresi: Progesteronun etkisiyle bedenin yavaşladığı, çiçeğin yapraklarını nazikçe bırakarak yeni döngüye hazırlandığı huzur zamanı.',
      zoomScale: 1.00,
      brightnessOpacity: 0.64,
      isSheddingPetals: true,
    );
  }

  void _showCycleFlowerGuideDialog() {
    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 480),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  color: const Color(0xFF1A1526).withValues(alpha: 0.90),
                  border: Border.all(
                    color: _selectedFlower.primaryGlow.withValues(alpha: 0.45),
                    width: 1.3,
                  ),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.auto_awesome,
                              color: _selectedFlower.petalColor, size: 22),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Döngü Fazları & Çiçek Anlamları',
                              style: TextStyle(
                                fontFamily: 'Georgia',
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            icon: const Icon(Icons.close,
                                color: Colors.white70, size: 20),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildGuidePhaseRow(
                        emoji: '🌱',
                        title: '1. Menstrüel Faz → Kapalı Tomurcuk',
                        desc:
                            'Regl günlerinde beden içe döner ve dinlenir; çiçek de yapraklarını kapatıp güç toplar.',
                      ),
                      const SizedBox(height: 10),
                      _buildGuidePhaseRow(
                        emoji: '🌷',
                        title: '2. Foliküler Faz → Aralanan Yapraklar',
                        desc:
                            'Regl sonrası hormonlar yükselirken enerji artar; tomurcuk ışığa doğru yavaşça aralanır.',
                      ),
                      const SizedBox(height: 10),
                      _buildGuidePhaseRow(
                        emoji: '🌸',
                        title: '3. Ovulasyon Fazı → Tam Çiçek Açma',
                        desc:
                            'Yumurtlama döneminde canlılık ve özgüven zirvededir; çiçek en parlak ve açık halindedir.',
                      ),
                      const SizedBox(height: 10),
                      _buildGuidePhaseRow(
                        emoji: '🍃',
                        title: '4. Luteal Faz → Hafif Yaprak Dökümü',
                        desc:
                            'Adet öncesi dönemde beden yavaşlar ve sakinlik ister; çiçek yapraklarını nazikçe dökerek yeni döngüye hazırlanır.',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGuidePhaseRow({
    required String emoji,
    required String title,
    required String desc,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: _selectedFlower.petalColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  desc,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handlePeriodStarted() async {
    if (_selectedDay == null) return;
    await DatabaseHelper.instance.insertPeriodDate(_selectedDay!);
    await _reloadData();
  }

  Future<void> _handlePeriodEnded(List<DateTime> activeCluster) async {
    if (_selectedDay == null) return;
    final startDate = activeCluster.first;
    final endDate = _selectedDay!;
    final totalDays = endDate.difference(startDate).inDays;

    if (totalDays < 0) return;

    for (int i = 0; i <= totalDays; i++) {
      await DatabaseHelper.instance
          .insertPeriodDate(startDate.add(Duration(days: i)));
    }

    for (final existingDay in activeCluster) {
      if (existingDay.isAfter(endDate)) {
        await DatabaseHelper.instance.deletePeriodDate(existingDay);
      }
    }

    await _reloadData();
  }

  Future<void> _toggleSingleDay() async {
    if (_selectedDay == null) return;
    if (_isPeriodDay(_selectedDay!)) {
      await DatabaseHelper.instance.deletePeriodDate(_selectedDay!);
    } else {
      await DatabaseHelper.instance.insertPeriodDate(_selectedDay!);
    }
    await _reloadData();
  }

  Future<void> _toggleMood(String moodLabel) async {
    if (_selectedDay == null) return;
    final key = DatabaseHelper.instance.formatDate(_selectedDay!);
    final currentLog =
        _dailyLogs[key] ?? {'mood': null, 'symptoms': <String>[]};
    final newMood = currentLog['mood'] == moodLabel ? null : moodLabel;
    final symptoms = List<String>.from(currentLog['symptoms'] ?? []);
    await DatabaseHelper.instance
        .saveDailyLog(_selectedDay!, newMood, symptoms);
    await _reloadData();
  }

  Future<void> _toggleSymptom(String symptomLabel) async {
    if (_selectedDay == null) return;
    final key = DatabaseHelper.instance.formatDate(_selectedDay!);
    final currentLog =
        _dailyLogs[key] ?? {'mood': null, 'symptoms': <String>[]};
    final mood = currentLog['mood'] as String?;
    final symptoms = List<String>.from(currentLog['symptoms'] ?? []);
    if (symptoms.contains(symptomLabel)) {
      symptoms.remove(symptomLabel);
    } else {
      symptoms.add(symptomLabel);
    }
    await DatabaseHelper.instance.saveDailyLog(_selectedDay!, mood, symptoms);
    await _reloadData();
  }

  String _formatReadableDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  String _getCountdownText(DateTime targetDate) {
    final today = _normalize(DateTime.now());
    final diff = targetDate.difference(today).inDays;
    if (diff > 0) return '$diff Gün Kaldı';
    if (diff == 0) return 'Bugün';
    return '${diff.abs()} Gün Geçti';
  }

  Future<void> _showWelcomeProfileDialog({bool isInitialSetup = false}) async {
    if (!isInitialSetup) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ProfileScreen(
            initialName: _userProfile?.name ?? '',
            initialCycleLength: _userProfile?.defaultCycleLength ?? 28,
            initialPeriodLength: _userProfile?.defaultPeriodDuration ?? 5,
            initialBirthday: _userProfile?.birthDate,
            accentColor: _selectedFlower.primaryGlow,
            flowerName: _selectedFlower.name,
            onSaveProfile: ({
              required String name,
              required int cycleLength,
              required int periodLength,
              DateTime? birthday,
            }) async {
              await DatabaseHelper.instance.saveUserProfile(
                UserProfile(
                  name: name,
                  defaultCycleLength: cycleLength,
                  defaultPeriodDuration: periodLength,
                  birthDate: birthday,
                ),
              );
              final updatedProfile = await DatabaseHelper.instance.getUserProfile();
if (mounted) {
  setState(() => _userProfile = updatedProfile);
}
            },
          ),
        ),
      );
      return;
    }
    final nameController =
        TextEditingController(text: _userProfile?.name ?? '');
    DateTime? pickedBirthDate = _userProfile?.birthDate;
    int selectedDuration = _userProfile?.defaultPeriodDuration ?? 5;
    int selectedCycle = _userProfile?.defaultCycleLength ?? 28;

    await showDialog(
      context: context,
      barrierDismissible: !isInitialSetup,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 20),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 440),
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      color: const Color(0xFF1A1526).withValues(alpha: 0.88),
                      border: Border.all(
                        color:
                            _selectedFlower.primaryGlow.withValues(alpha: 0.45),
                        width: 1.4,
                      ),
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.spa,
                                  color: _selectedFlower.petalColor, size: 26),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Text(
                                  'Bloom & Cycle’a Hoş Geldin',
                                  style: TextStyle(
                                    fontFamily: 'Georgia',
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Sana özel döngü tahminleri ve doğum günü sürprizleri için birkaç küçük bilgi paylaşabilirsin.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.75),
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Adın veya Hitap Şeklin',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: nameController,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              hintText: 'Örn: Buse',
                              hintStyle: TextStyle(
                                color: Colors.white.withValues(alpha: 0.35),
                              ),
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.08),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.2),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.2),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Doğum Tarihin',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          InkWell(
                            onTap: () async {
                              final now = DateTime.now();
                              final date = await showDatePicker(
                                context: ctx,
                                initialDate: pickedBirthDate ??
                                    DateTime(now.year - 22, now.month, now.day),
                                firstDate: DateTime(1960),
                                lastDate: now,
                              );
                              if (date != null) {
                                setDialogState(() {
                                  pickedBirthDate = date;
                                });
                              }
                            },
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 13,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.cake_outlined,
                                      color: _selectedFlower.petalColor,
                                      size: 20),
                                  const SizedBox(width: 10),
                                  Text(
                                    pickedBirthDate != null
                                        ? _formatReadableDate(pickedBirthDate!)
                                        : 'Doğum tarihini seç (İsteğe bağlı)',
                                    style: TextStyle(
                                      color: pickedBirthDate != null
                                          ? Colors.white
                                          : Colors.white.withValues(alpha: 0.5),
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Tahmini Regl Süren:',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '$selectedDuration Gün',
                                style: TextStyle(
                                  color: _selectedFlower.petalColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            value: selectedDuration.toDouble(),
                            min: 2,
                            max: 10,
                            divisions: 8,
                            activeColor: _selectedFlower.primaryGlow,
                            onChanged: (val) {
                              setDialogState(() {
                                selectedDuration = val.round();
                              });
                            },
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Ortalama Döngü Süren:',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '$selectedCycle Gün',
                                style: TextStyle(
                                  color: _selectedFlower.petalColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            value: selectedCycle.toDouble(),
                            min: 21,
                            max: 38,
                            divisions: 17,
                            activeColor: _selectedFlower.primaryGlow,
                            onChanged: (val) {
                              setDialogState(() {
                                selectedCycle = val.round();
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: _GlassActionButton(
                              label: 'Başlayalım ✨',
                              icon: Icons.check,
                              isPrimary: true,
                              glowColor: _selectedFlower.primaryGlow,
                              onTap: () async {
                                final enteredName =
                                    nameController.text.trim().isEmpty
                                        ? 'Çiçeğim'
                                        : nameController.text.trim();
                                final newProfile = UserProfile(
                                  name: enteredName,
                                  birthDate: pickedBirthDate,
                                  defaultPeriodDuration: selectedDuration,
                                  defaultCycleLength: selectedCycle,
                                  selectedFlowerId: _selectedFlower.id,
                                );
                                await DatabaseHelper.instance
                                    .saveUserProfile(newProfile);
                                setState(() {
                                  _userProfile = newProfile;
                                });
                                if (ctx.mounted) Navigator.of(ctx).pop();
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final stageInfo = _getBloomStageInfo();
    final currentCycleDay = _getCurrentCycleDay();
    final avgCycle = _calculateAverageCycleLength();
    final avgDuration = _calculateAveragePeriodDuration();
    final nextPredictedStart = _getNextPredictedStart();
    final estimatedActiveEnd = _getEstimatedEndDateForActiveCycle();
    final activeCluster = _getActiveClusterForSelection();
    final isSelectedSaved =
        _selectedDay != null && _isPeriodDay(_selectedDay!);

    final selectedKey = _selectedDay != null
        ? DatabaseHelper.instance.formatDate(_selectedDay!)
        : '';
    final selectedLog =
        _dailyLogs[selectedKey] ?? {'mood': null, 'symptoms': <String>[]};
    final selectedMood = selectedLog['mood'] as String?;
    final selectedSymptoms = List<String>.from(selectedLog['symptoms'] ?? []);

    final bool canMarkPeriodEnd = activeCluster != null &&
        _selectedDay != null &&
        _selectedDay!.isAfter(activeCluster.first);

    final screenSize = MediaQuery.of(context).size;
    final isMobile = screenSize.width < 600;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Katman: Koyu Mistik Zemin
          AnimatedContainer(
            duration: const Duration(milliseconds: 900),
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.center,
                radius: 1.15,
                colors: [
                  _selectedFlower.secondaryGlow,
                  const Color(0xFF0A0810),
                ],
              ),
            ),
          ),

          // 2. Katman: Dengeli Boyutta, Kenarları Yumuşatılmış Arka Plan Çiçeği
          Center(
            child: AnimatedScale(
              scale: stageInfo.zoomScale,
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              child: AnimatedOpacity(
                opacity: stageInfo.brightnessOpacity,
                duration: const Duration(milliseconds: 900),
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (rect) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.white,
                      Colors.white,
                      Colors.transparent,
                    ],
                    stops: [0.0, 0.15, 0.85, 1.0],
                  ).createShader(rect),
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (rect) => const LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Colors.transparent,
                        Colors.white,
                        Colors.white,
                        Colors.transparent,
                      ],
                      stops: [0.0, 0.18, 0.82, 1.0],
                    ).createShader(rect),
                    child: Image.asset(
                      _selectedFlower.assetPath,
                      height: isMobile ? screenSize.height * 0.88 : 880,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
          ),

          IgnorePointer(
            child: AnimatedBuilder(
              animation: _petalController,
              builder: (context, _) {
                return CustomPaint(
                  painter: DriftingPetalsPainter(
                    progress: _petalController.value,
                    petalColor: _selectedFlower.petalColor,
                    intenseShedding:
                        stageInfo.isSheddingPetals || _isUserBirthday,
                  ),
                );
              },
            ),
          ),

          // 4. Katman: Mobil & Masaüstü Uyumlu Buzlu Cam Arayüz
          SafeArea(
            child: Column(
              children: [
                _buildTopBar(isMobile),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      isMobile ? 14 : 20,
                      6,
                      isMobile ? 14 : 20,
                      28,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Column(
                          children: [
                            if (_isUserBirthday) ...[
                              _GlassCard(
                                borderColor: const Color(0xFFF2CC8F)
                                    .withValues(alpha: 0.7),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: const Color(0xFFF2CC8F)
                                            .withValues(alpha: 0.18),
                                        border: Border.all(
                                          color: const Color(0xFFF2CC8F),
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: const Text(
                                        '🎂',
                                        style: TextStyle(fontSize: 24),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'İyi ki doğdun ${_userProfile?.name ?? 'Çiçeğim'}! ✨',
                                            style: const TextStyle(
                                              fontFamily: 'Georgia',
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFFFFE5B4),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Yeni yaşında tüm çiçeklerin en güzel haliyle açsın, harika bir yıl seninle olsun 🌸',
                                            style: TextStyle(
                                              color: Colors.white
                                                  .withValues(alpha: 0.85),
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                            ],

                            // Ana Çiçek & Minimalist Döngü İlerleme Halkası Kartı
                            _GlassCard(
                              borderColor: _selectedFlower.primaryGlow
                                  .withValues(alpha: 0.35),
                              padding: EdgeInsets.all(isMobile ? 16 : 22),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 6,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 11,
                                                vertical: 5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: _selectedFlower
                                                    .primaryGlow
                                                    .withValues(alpha: 0.18),
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                                border: Border.all(
                                                  color: _selectedFlower
                                                      .primaryGlow
                                                      .withValues(alpha: 0.35),
                                                ),
                                              ),
                                              child: Text(
                                                stageInfo.phaseTitle,
                                                style: TextStyle(
                                                  color: _selectedFlower
                                                      .petalColor,
                                                  fontSize:
                                                      isMobile ? 11 : 12,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                            InkWell(
                                              onTap:
                                                  _showCycleFlowerGuideDialog,
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 9,
                                                  vertical: 5,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.08),
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                  border: Border.all(
                                                    color: Colors.white
                                                        .withValues(alpha: 0.2),
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      Icons.info_outline,
                                                      size: 13,
                                                      color: _selectedFlower
                                                          .petalColor,
                                                    ),
                                                    const SizedBox(width: 4),
                                                    const Text(
                                                      'Faz Rehberi',
                                                      style: TextStyle(
                                                        color: Colors.white70,
                                                        fontSize: 11,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          stageInfo.flowerTitle,
                                          style: TextStyle(
                                            fontFamily: 'Georgia',
                                            fontSize: isMobile ? 23 : 28,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                            letterSpacing: 0.4,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          stageInfo.description,
                                          style: TextStyle(
                                            color: Colors.white
                                                .withValues(alpha: 0.85),
                                            fontSize: isMobile ? 12.5 : 13.5,
                                            height: 1.45,
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        if (estimatedActiveEnd != null) ...[
                                          Text(
                                            'Tahmini Bitiş:',
                                            style: TextStyle(
                                              color: _selectedFlower.petalColor,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${_formatReadableDate(estimatedActiveEnd)} (${_getCountdownText(estimatedActiveEnd)})',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: isMobile ? 15 : 17,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ] else ...[
                                          Text(
                                            'Sonraki Tahmini Regl:',
                                            style: TextStyle(
                                              color: Colors.white
                                                  .withValues(alpha: 0.65),
                                              fontSize: 12,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            nextPredictedStart != null
                                                ? '${_getCountdownText(nextPredictedStart)} (${_formatReadableDate(nextPredictedStart)})'
                                                : 'Takvimden başlangıç gününü seç',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: isMobile ? 15 : 17,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  SizedBox(width: isMobile ? 12 : 20),

                                  // Minimalist Gün Sayacı & Işıklı Döngü İlerleme Halkası
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        width: isMobile ? 96 : 114,
                                        height: isMobile ? 96 : 114,
                                        child: CustomPaint(
                                          painter: CycleProgressRingPainter(
                                            progress: (currentCycleDay /
                                                    avgCycle.clamp(1, 60))
                                                .clamp(0.03, 1.0),
                                            glowColor:
                                                _selectedFlower.primaryGlow,
                                            petalColor:
                                                _selectedFlower.petalColor,
                                          ),
                                          child: Center(
                                            child: Container(
                                              width: isMobile ? 76 : 92,
                                              height: isMobile ? 76 : 92,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: const Color(0xFF14101E)
                                                    .withValues(alpha: 0.72),
                                                border: Border.all(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.1),
                                                ),
                                              ),
                                              child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Text(
                                                    '$currentCycleDay. Gün',
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize:
                                                          isMobile ? 16 : 19,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 1),
                                                  Text(
                                                    '/ $avgCycle',
                                                    style: TextStyle(
                                                      color: Colors.white
                                                          .withValues(
                                                              alpha: 0.55),
                                                      fontSize:
                                                          isMobile ? 11.5 : 13,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Döngü İlerlemesi',
                                        style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.68),
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 14),

                            // Ortalama Döngü & Süre Kartları
                            Row(
                              children: [
                                Expanded(
                                  child: _GlassCard(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isMobile ? 14 : 18,
                                      vertical: 14,
                                    ),
                                    child: Row(
                                      children: [
                                        _buildGlassIconBadge(Icons.loop),
                                        const SizedBox(width: 12),
                                        Flexible(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Ortalama Döngü:',
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.65),
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                              Text(
                                                '$avgCycle Gün',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: isMobile ? 16 : 18,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _GlassCard(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isMobile ? 14 : 18,
                                      vertical: 14,
                                    ),
                                    child: Row(
                                      children: [
                                        _buildGlassIconBadge(
                                            Icons.water_drop_outlined),
                                        const SizedBox(width: 12),
                                        Flexible(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Ortalama Süre:',
                                                style: TextStyle(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.65),
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                              Text(
                                                '$avgDuration Gün',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: isMobile ? 16 : 18,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 14),

                            // Geliştirilmiş Notlu Gün Rozetli Buzlu Cam Takvim
                            _GlassCard(
                              padding:
                                  const EdgeInsets.fromLTRB(12, 8, 12, 16),
                              child: Column(
                                children: [
                                  TableCalendar(
                                    firstDay: DateTime.utc(2020, 1, 1),
                                    lastDay: DateTime.utc(2030, 12, 31),
                                    focusedDay: _focusedDay,
                                    headerStyle: const HeaderStyle(
                                      formatButtonVisible: false,
                                      titleCentered: true,
                                      titleTextStyle: TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      leftChevronIcon: Icon(
                                        Icons.chevron_left,
                                        color: Colors.white70,
                                      ),
                                      rightChevronIcon: Icon(
                                        Icons.chevron_right,
                                        color: Colors.white70,
                                      ),
                                    ),
                                    daysOfWeekStyle: DaysOfWeekStyle(
                                      weekdayStyle: TextStyle(
                                        color: Colors.white
                                            .withValues(alpha: 0.65),
                                        fontSize: 12,
                                      ),
                                      weekendStyle: TextStyle(
                                        color: Colors.white
                                            .withValues(alpha: 0.65),
                                        fontSize: 12,
                                      ),
                                    ),
                                    calendarStyle: CalendarStyle(
                                      defaultTextStyle: const TextStyle(
                                        color: Colors.white,
                                      ),
                                      weekendTextStyle: TextStyle(
                                        color: Colors.white
                                            .withValues(alpha: 0.85),
                                      ),
                                      outsideTextStyle: TextStyle(
                                        color: Colors.white
                                            .withValues(alpha: 0.25),
                                      ),
                                    ),
                                    selectedDayPredicate: (day) =>
                                        isSameDay(_selectedDay, day),
                                    onDaySelected: (selectedDay, focusedDay) {
                                      setState(() {
                                        _selectedDay = _normalize(selectedDay);
                                        _focusedDay = focusedDay;
                                      });
                                    },
                                    calendarBuilders: CalendarBuilders(
                                      selectedBuilder:
                                          (ctx, day, focusedDay) {
                                        final hasLog = _dailyLogs.containsKey(
                                          DatabaseHelper.instance
                                              .formatDate(day),
                                        );
                                        return _buildGlassDayCircle(
                                          day: day.day,
                                          fill: _selectedFlower.primaryGlow
                                              .withValues(alpha: 0.42),
                                          border: Colors.white,
                                          borderWidth: 1.8,
                                          hasNoteBadge: hasLog,
                                        );
                                      },
                                      defaultBuilder:
                                          (ctx, day, focusedDay) {
                                        final hasLog = _dailyLogs.containsKey(
                                          DatabaseHelper.instance
                                              .formatDate(day),
                                        );
                                        if (_isPeriodDay(day)) {
                                          return _buildGlassDayCircle(
                                            day: day.day,
                                            fill: _selectedFlower.primaryGlow
                                                .withValues(alpha: 0.45),
                                            border: _selectedFlower.petalColor,
                                            hasNoteBadge: hasLog,
                                          );
                                        }
                                        if (_isPredictedPeriodDay(day)) {
                                          return _buildGlassDayCircle(
                                            day: day.day,
                                            fill: Colors.white
                                                .withValues(alpha: 0.08),
                                            border: _selectedFlower.petalColor
                                                .withValues(alpha: 0.8),
                                            hasNoteBadge: hasLog,
                                          );
                                        }
                                        if (_isFertileDay(day)) {
                                          return _buildGlassDayCircle(
                                            day: day.day,
                                            fill: const Color(0xFFF2CC8F)
                                                .withValues(alpha: 0.28),
                                            border: const Color(0xFFF2CC8F),
                                            hasNoteBadge: hasLog,
                                          );
                                        }
                                        if (hasLog) {
                                          return _buildGlassDayCircle(
                                            day: day.day,
                                            fill: const Color(0xFF81B29A)
                                                .withValues(alpha: 0.24),
                                            border: const Color(0xFF81B29A),
                                            hasNoteBadge: true,
                                          );
                                        }
                                        return null;
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 16,
                                    runSpacing: 6,
                                    alignment: WrapAlignment.center,
                                    children: [
                                      _buildLegendItem(
                                          _selectedFlower.primaryGlow, 'Regl'),
                                      _buildLegendItem(
                                          _selectedFlower.petalColor,
                                          'Tahmini'),
                                      _buildLegendItem(
                                          const Color(0xFFF2CC8F),
                                          'Yumurtlama'),
                                      _buildLegendItem(
                                          const Color(0xFF81B29A),
                                          'Notlu Gün (✦)'),
                                    ],
                                  ),
                                  if (selectedMood != null ||
                                      selectedSymptoms.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF81B29A)
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: const Color(0xFF81B29A)
                                              .withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            '✦ ${_formatReadableDate(_selectedDay!)} Notu:',
                                            style: const TextStyle(
                                              color: Color(0xFFA8E6CF),
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          if (selectedMood != null)
                                            Text(
                                              'Ruh Hali: $selectedMood',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 12,
                                              ),
                                            ),
                                          if (selectedSymptoms.isNotEmpty)
                                            Text(
                                              '• Belirtiler: ${selectedSymptoms.join(', ')}',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 12,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),

                            const SizedBox(height: 14),

                            // Parıltı İkonlu "Reglim Bitti" Butonu + Ruh Hali Kartı
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final isWide = constraints.maxWidth > 620;
                                final buttonsSection = Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          flex: 3,
                                          child: canMarkPeriodEnd
                                              ? _GlassActionButton(
                                                  label: 'Reglim Bitti',
                                                  icon: Icons.auto_awesome,
                                                  isPrimary: true,
                                                  glowColor: _selectedFlower
                                                      .primaryGlow,
                                                  onTap: () =>
                                                      _handlePeriodEnded(
                                                          activeCluster),
                                                )
                                              : _GlassActionButton(
                                                  label: 'Regl Başladı',
                                                  icon: Icons.favorite_border,
                                                  isPrimary: true,
                                                  glowColor: _selectedFlower
                                                      .primaryGlow,
                                                  onTap: _handlePeriodStarted,
                                                ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          flex: 2,
                                          child: _GlassActionButton(
                                            label: isSelectedSaved
                                                ? 'Günü Sil'
                                                : 'Tek Gün',
                                            icon: isSelectedSaved
                                                ? Icons.close
                                                : Icons.add,
                                            isPrimary: false,
                                            glowColor:
                                                _selectedFlower.primaryGlow,
                                            onTap: _toggleSingleDay,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4),
                                      child: Text(
                                        canMarkPeriodEnd
                                            ? 'Başlangıç: ${_formatReadableDate(activeCluster.first)} • Bitiş günü seçili (${_selectedDay!.difference(activeCluster.first).inDays + 1} gün)'
                                            : 'İpucu: Başlangıç gününü seçip "Regl Başladı"ya, bitince bitiş gününü seçip "Reglim Bitti"ye dokun.',
                                        style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.65),
                                          fontSize: 11.5,
                                          height: 1.35,
                                        ),
                                      ),
                                    ),
                                  ],
                                );

                                final moodCard = _GlassCard(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Bugün Nasıl Hissediyorsun? • ${_selectedDay != null ? _formatReadableDate(_selectedDay!) : ''}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: _moodOptions.map((mood) {
                                          final isSelected =
                                              selectedMood == mood['label'];
                                          return _GlassChip(
                                            label:
                                                '${mood['emoji']} ${mood['label']}',
                                            selected: isSelected,
                                            glowColor:
                                                _selectedFlower.primaryGlow,
                                            onTap: () =>
                                                _toggleMood(mood['label']!),
                                          );
                                        }).toList(),
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children:
                                            _symptomOptions.map((symptom) {
                                          final isSelected = selectedSymptoms
                                              .contains(symptom['label']);
                                          return _GlassChip(
                                            label:
                                                '${symptom['emoji']} ${symptom['label']}',
                                            selected: isSelected,
                                            glowColor:
                                                _selectedFlower.primaryGlow,
                                            onTap: () => _toggleSymptom(
                                                symptom['label']!),
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  ),
                                );

                                if (isWide) {
                                  return Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                          flex: 5, child: buttonsSection),
                                      const SizedBox(width: 14),
                                      Expanded(flex: 6, child: moodCard),
                                    ],
                                  );
                                }
                                return Column(
                                  children: [
                                    buttonsSection,
                                    const SizedBox(height: 14),
                                    moodCard,
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(bool isMobile) {
    final userName = _userProfile?.name ?? 'Çiçeğim';
    final greetingText = _isUserBirthday
        ? 'İyi ki doğdun $userName 🎂'
        : _currentGreeting;

    final greetingPill = _GlassPill(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () {
              setState(() {
                _currentGreeting = _sweetGreetings[
                    Random().nextInt(_sweetGreetings.length)];
              });
            },
            child: Text(
              greetingText,
              style: TextStyle(
                color: Colors.white,
                fontSize: isMobile ? 11.5 : 12.5,
              ),
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: () => _showWelcomeProfileDialog(isInitialSetup: false),
            child: Icon(Icons.edit_outlined,
                color: Colors.white.withValues(alpha: 0.65), size: 14),
          ),
        ],
      ),
    );

    final flowerSelector = PopupMenuButton<FlowerThemeOption>(
      color: const Color(0xFF1D1729),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: _selectedFlower.primaryGlow.withValues(alpha: 0.4),
        ),
      ),
      onSelected: (flower) async {
        setState(() {
          _selectedFlower = flower;
        });
        if (_userProfile != null) {
          final updated = _userProfile!.copyWith(selectedFlowerId: flower.id);
          await DatabaseHelper.instance.saveUserProfile(updated);
          setState(() {
            _userProfile = updated;
          });
        }
      },
      itemBuilder: (context) => _flowerThemes.map((flower) {
        return PopupMenuItem<FlowerThemeOption>(
          value: flower,
          child: Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: flower.primaryGlow,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                flower.name,
                style: const TextStyle(color: Colors.white),
              ),
            ],
          ),
        );
      }).toList(),
      child: _GlassPill(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_florist,
                color: _selectedFlower.petalColor, size: 15),
            const SizedBox(width: 5),
            Text(
              _selectedFlower.name,
              style: TextStyle(
                color: Colors.white,
                fontSize: isMobile ? 11.5 : 12.5,
              ),
            ),
            const SizedBox(width: 3),
            const Icon(Icons.keyboard_arrow_down,
                color: Colors.white70, size: 17),
          ],
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 20,
        vertical: 10,
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.spa_outlined,
                        color: _selectedFlower.petalColor, size: 22),
                    const SizedBox(width: 8),
                    const Text(
                      'Bloom & Cycle',
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const Spacer(),
                    flowerSelector,
                  ],
                ),
                const SizedBox(height: 8),
                greetingPill,
              ],
            )
          : Row(
              children: [
                Icon(Icons.spa_outlined,
                    color: _selectedFlower.petalColor, size: 24),
                const SizedBox(width: 8),
                const Text(
                  'Bloom & Cycle',
                  style: TextStyle(
                    fontFamily: 'Georgia',
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const Spacer(),
                greetingPill,
                const SizedBox(width: 8),
                flowerSelector,
              ],
            ),
    );
  }

  Widget _buildGlassIconBadge(IconData icon) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.08),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Icon(icon, color: _selectedFlower.petalColor, size: 20),
    );
  }

  Widget _buildGlassDayCircle({
    required int day,
    required Color fill,
    required Color border,
    double borderWidth = 1.3,
    bool hasNoteBadge = false,
  }) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          margin: const EdgeInsets.all(5),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: fill,
            border: Border.all(color: border, width: borderWidth),
          ),
          child: Text(
            '$day',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
        if (hasNoteBadge)
          Positioned(
            top: 4,
            right: 6,
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: const Color(0xFF81B29A),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF0E0B14), width: 1.2),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.75),
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

class CycleProgressRingPainter extends CustomPainter {
  final double progress;
  final Color glowColor;
  final Color petalColor;

  CycleProgressRingPainter({
    required this.progress,
    required this.glowColor,
    required this.petalColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 5;

    final trackPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5;
    canvas.drawCircle(center, radius, trackPaint);

    final sweepAngle = 2 * pi * progress;
    const startAngle = -pi / 2;

    final glowPaint = Paint()
      ..color = glowColor.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9.0
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      glowPaint,
    );

    final arcPaint = Paint()
      ..shader = SweepGradient(
        startAngle: startAngle,
        endAngle: startAngle + sweepAngle,
        colors: [glowColor, petalColor],
        transform: const GradientRotation(-pi / 2),
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      arcPaint,
    );

    final tipAngle = startAngle + sweepAngle;
    final tipOffset = Offset(
      center.dx + radius * cos(tipAngle),
      center.dy + radius * sin(tipAngle),
    );
    final tipGlowPaint = Paint()
      ..color = petalColor.withValues(alpha: 0.65)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawCircle(tipOffset, 6.0, tipGlowPaint);

    final tipDotPaint = Paint()..color = Colors.white;
    canvas.drawCircle(tipOffset, 3.2, tipDotPaint);
  }

  @override
  bool shouldRepaint(covariant CycleProgressRingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.glowColor != glowColor;
}

class _GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;

  const _GlassCard({
    required this.child,
    required this.padding,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            color: const Color(0xFF1E192B).withValues(alpha: 0.52),
            border: Border.all(
              color: borderColor ?? Colors.white.withValues(alpha: 0.16),
              width: 1.2,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  final Widget child;
  const _GlassPill({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: Colors.white.withValues(alpha: 0.1),
            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _GlassActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isPrimary;
  final Color glowColor;
  final VoidCallback onTap;

  const _GlassActionButton({
    required this.label,
    required this.icon,
    required this.isPrimary,
    required this.glowColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: isPrimary
                  ? LinearGradient(
                      colors: [
                        Colors.white.withValues(alpha: 0.85),
                        glowColor.withValues(alpha: 0.65),
                      ],
                    )
                  : null,
              color: isPrimary ? null : Colors.white.withValues(alpha: 0.12),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isPrimary ? const Color(0xFF1A1221) : Colors.white,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: isPrimary ? const Color(0xFF1A1221) : Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color glowColor;
  final VoidCallback onTap;

  const _GlassChip({
    required this.label,
    required this.selected,
    required this.glowColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: selected
              ? glowColor.withValues(alpha: 0.35)
              : Colors.white.withValues(alpha: 0.08),
          border: Border.all(
            color: selected
                ? glowColor
                : Colors.white.withValues(alpha: 0.18),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
      ),
    );
  }
}

class DriftingPetalsPainter extends CustomPainter {
  final double progress;
  final Color petalColor;
  final bool intenseShedding;

  DriftingPetalsPainter({
    required this.progress,
    required this.petalColor,
    required this.intenseShedding,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final count = intenseShedding ? 16 : 7;
    final paint = Paint()..style = PaintingStyle.fill;

    for (int i = 0; i < count; i++) {
      final seed = i * 1.37;
      final t = (progress + (i / count)) % 1.0;
      final x = ((sin(seed * 3.1) * 0.5 + 0.5) * size.width) +
          sin(t * pi * 2 + seed) * 35;
      final y = t * (size.height + 60) - 30;
      final radius = intenseShedding ? 7.5 : 5.5;

      paint.color = petalColor.withValues(alpha: intenseShedding ? 0.34 : 0.22);

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * pi * 2 + seed);
      final path = Path()
        ..moveTo(0, -radius)
        ..quadraticBezierTo(radius * 1.2, 0, 0, radius)
        ..quadraticBezierTo(-radius * 1.2, 0, 0, -radius);
      canvas.drawPath(path, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant DriftingPetalsPainter oldDelegate) => true;
}