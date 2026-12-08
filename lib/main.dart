import 'dart:math';
import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'database_helper.dart';

void main() {
  runApp(const PeriodTrackerApp());
}

class PeriodTrackerApp extends StatelessWidget {
  const PeriodTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bloom & Cycle',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF7BB39A)),
        useMaterial3: true,
      ),
      home: const CalendarScreen(),
    );
  }
}

class CyclePhaseTheme {
  final String phaseName;
  final String flowerName;
  final String flowerEmoji;
  final String flowerMeaning;
  final Color bgColor;
  final Color cardColor1;
  final Color cardColor2;
  final Color accentColor;

  const CyclePhaseTheme({
    required this.phaseName,
    required this.flowerName,
    required this.flowerEmoji,
    required this.flowerMeaning,
    required this.bgColor,
    required this.cardColor1,
    required this.cardColor2,
    required this.accentColor,
  });
}

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  List<DateTime> _savedDates = [];
  Map<String, Map<String, dynamic>> _dailyLogs = {};
  late String _currentGreeting;

  final List<String> _sweetGreetings = [
    'Hoş geldin çiçeğim 🌸',
    'Nasılsın güneşim ☀️',
    'Bugün harika görünüyorsun 🌿',
    'Işığın parlıyor güzellik 🌼',
    'Kendine nazik davran 🦋',
    'Enerjin bahar gibi 🌷',
  ];

  final List<dynamic> _moodOptions = [
    {'label': 'Mutlu', 'emoji': '😊'},
    {'label': 'Enerjik', 'emoji': '✨'},
    {'label': 'Sakin', 'emoji': '🌿'},
    {'label': 'Yorgun', 'emoji': '😴'},
    {'label': 'Hassas', 'emoji': '🥺'},
    {'label': 'Stresli', 'emoji': '🌪️'},
  ];

  final List<dynamic> _symptomOptions = [
    {'label': 'Kramplar', 'emoji': '💢'},
    {'label': 'Baş Ağrısı', 'emoji': '🤕'},
    {'label': 'Şişkinlik', 'emoji': '🎈'},
    {'label': 'Tatlı İsteği', 'emoji': '🍫'},
    {'label': 'Bel Ağrısı', 'emoji': '🧘‍♀️'},
  ];

  @override
  void initState() {
    super.initState();
    _selectedDay = _normalize(DateTime.now());
    _currentGreeting = _sweetGreetings[Random().nextInt(_sweetGreetings.length)];
    _loadAllData();
  }

  DateTime _normalize(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  Future<void> _loadAllData() async {
    final dates = await DatabaseHelper.instance.getPeriodDates();
    final logs = await DatabaseHelper.instance.getDailyLogs();
    setState(() {
      _savedDates = dates.map(_normalize).toList()..sort();
      _dailyLogs = logs;
    });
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
    final clusters = _getCycleClusters();
    if (clusters.length < 2) return 28;

    List<int> cycleLengths = [];
    for (int i = 1; i < clusters.length; i++) {
      final diff = clusters[i].first.difference(clusters[i - 1].first).inDays;
      if (diff > 0) cycleLengths.add(diff);
    }

    if (cycleLengths.isEmpty) return 28;
    final recentCycles = cycleLengths.length > 6
        ? cycleLengths.sublist(cycleLengths.length - 6)
        : cycleLengths;

    final totalDays = recentCycles.reduce((a, b) => a + b);
    return (totalDays / recentCycles.length).round();
  }

  int _calculateAveragePeriodDuration() {
    final clusters = _getCycleClusters();
    if (clusters.isEmpty) return 5;
    final recentClusters = clusters.length > 6
        ? clusters.sublist(clusters.length - 6)
        : clusters;
    final totalDuration = recentClusters.fold<int>(0, (sum, c) => sum + c.length);
    return (totalDuration / recentClusters.length).round();
  }

  DateTime? _getNextPredictedStart() {
    final clusters = _getCycleClusters();
    if (clusters.isEmpty) return null;
    return clusters.last.first.add(Duration(days: _calculateAverageCycleLength()));
  }

  bool _isPredictedPeriodDay(DateTime day) {
    final nextStart = _getNextPredictedStart();
    if (nextStart == null) return false;
    final duration = _calculateAveragePeriodDuration();
    for (int i = 0; i < duration; i++) {
      if (isSameDay(nextStart.add(Duration(days: i)), day)) return true;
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

  CyclePhaseTheme _getCurrentPhaseTheme() {
    final clusters = _getCycleClusters();
    final today = _normalize(DateTime.now());
    final avgCycle = _calculateAverageCycleLength();
    final avgDuration = _calculateAveragePeriodDuration();

    int cycleDay = 1;
    if (clusters.isNotEmpty) {
      final diff = today.difference(clusters.last.first).inDays;
      cycleDay = diff >= 0 ? (diff % avgCycle) + 1 : 1;
    }

    if (_isPeriodDay(today) || cycleDay <= avgDuration) {
      return const CyclePhaseTheme(
        phaseName: 'Regl Dönemi • Dinlenme & Yenilenme',
        flowerName: 'Kardelen Çiçeği',
        flowerEmoji: '🌷',
        flowerMeaning:
            'Karların altından zarafetle çıkan kardelen gibi; bedeninin dinlendiği, arındığı ve tazelendiği özel günler.',
        bgColor: Color(0xFFFAF5F8),
        cardColor1: Color(0xFFE5989B),
        cardColor2: Color(0xFFB5838D),
        accentColor: Color(0xFFB5838D),
      );
    }

    final ovulationCenter = (avgCycle - 14).clamp(avgDuration + 2, avgCycle - 4);

    if (cycleDay < ovulationCenter - 3) {
      return const CyclePhaseTheme(
        phaseName: 'Foliküler Evre • Tazelenme & Enerji',
        flowerName: 'Bahar Papatyası',
        flowerEmoji: '🌼',
        flowerMeaning:
            'Baharla uyanan taze papatyalar gibi; enerjinin yükseldiği, zihninin berraklaştığı ve yaratıcılığının arttığı dönem.',
        bgColor: Color(0xFFF3FAF7),
        cardColor1: Color(0xFF81B29A),
        cardColor2: Color(0xFF528B74),
        accentColor: Color(0xFF528B74),
      );
    }

    if (cycleDay <= ovulationCenter + 1) {
      return const CyclePhaseTheme(
        phaseName: 'Yumurtlama Evresi • Tam Çiçek Açma',
        flowerName: 'Ayçiçeği',
        flowerEmoji: '🌻',
        flowerMeaning:
            'Yüzünü güneşe dönen bir ayçiçeği gibi; enerjinin, özgüveninin ve ışıltının zirvede olduğu günler.',
        bgColor: Color(0xFFFFFBF0),
        cardColor1: Color(0xFFF2CC8F),
        cardColor2: Color(0xFFE09F3E),
        accentColor: Color(0xFFD48C1C),
      );
    }

    return const CyclePhaseTheme(
      phaseName: 'Luteal Evre • Huzur & İçe Dönüş',
      flowerName: 'Dingin Lavanta',
      flowerEmoji: '🪻',
      flowerMeaning:
          'Huzur veren lavanta bahçeleri gibi; yavaşlama, kendine şefkat gösterme ve içsel dengeni koruma zamanı.',
      bgColor: Color(0xFFF2F7FC),
      cardColor1: Color(0xFF89B0AE),
      cardColor2: Color(0xFF5E8B9E),
      accentColor: Color(0xFF5E8B9E),
    );
  }

  Future<void> _toggleSelectedDate() async {
    if (_selectedDay == null) return;
    if (_isPeriodDay(_selectedDay!)) {
      await DatabaseHelper.instance.deletePeriodDate(_selectedDay!);
    } else {
      await DatabaseHelper.instance.insertPeriodDate(_selectedDay!);
    }
    await _loadAllData();
  }

  Future<void> _logFiveDays() async {
    if (_selectedDay == null) return;
    for (int i = 0; i < 5; i++) {
      await DatabaseHelper.instance.insertPeriodDate(_selectedDay!.add(Duration(days: i)));
    }
    await _loadAllData();
  }

  Future<void> _toggleMood(String moodLabel) async {
    if (_selectedDay == null) return;
    final key = DatabaseHelper.instance.formatDate(_selectedDay!);
    final currentLog = _dailyLogs[key] ?? {'mood': null, 'symptoms': <String>[]};
    final newMood = currentLog['mood'] == moodLabel ? null : moodLabel;
    final symptoms = List<String>.from(currentLog['symptoms'] ?? []);

    await DatabaseHelper.instance.saveDailyLog(_selectedDay!, newMood, symptoms);
    await _loadAllData();
  }

  Future<void> _toggleSymptom(String symptomLabel) async {
    if (_selectedDay == null) return;
    final key = DatabaseHelper.instance.formatDate(_selectedDay!);
    final currentLog = _dailyLogs[key] ?? {'mood': null, 'symptoms': <String>[]};
    final mood = currentLog['mood'] as String?;
    final symptoms = List<String>.from(currentLog['symptoms'] ?? []);

    if (symptoms.contains(symptomLabel)) {
      symptoms.remove(symptomLabel);
    } else {
      symptoms.add(symptomLabel);
    }

    await DatabaseHelper.instance.saveDailyLog(_selectedDay!, mood, symptoms);
    await _loadAllData();
  }

  String _formatReadableDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  String _getCountdownText(DateTime nextDate) {
    final today = _normalize(DateTime.now());
    final diff = nextDate.difference(today).inDays;
    if (diff > 0) return '$diff gün kaldı';
    if (diff == 0) return 'Bugün bekleniyor';
    return '${diff.abs()} gün gecikti';
  }

  @override
  Widget build(BuildContext context) {
    final phaseTheme = _getCurrentPhaseTheme();
    final clusters = _getCycleClusters();
    final nextPredictedStart = _getNextPredictedStart();
    final avgCycle = _calculateAverageCycleLength();
    final avgDuration = _calculateAveragePeriodDuration();
    final isSelectedSaved = _selectedDay != null && _isPeriodDay(_selectedDay!);

    final selectedKey = _selectedDay != null
        ? DatabaseHelper.instance.formatDate(_selectedDay!)
        : '';
    final selectedLog = _dailyLogs[selectedKey] ?? {'mood': null, 'symptoms': <String>[]};
    final selectedMood = selectedLog['mood'] as String?;
    final selectedSymptoms = List<String>.from(selectedLog['symptoms'] ?? []);

    return Scaffold(
      backgroundColor: phaseTheme.bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Row(
          children: [
            Icon(Icons.spa, color: phaseTheme.accentColor, size: 24),
            const SizedBox(width: 8),
            const Text(
              'Bloom & Cycle',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: InkWell(
              onTap: () {
                setState(() {
                  _currentGreeting =
                      _sweetGreetings[Random().nextInt(_sweetGreetings.length)];
                });
              },
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: phaseTheme.accentColor.withValues(alpha: 0.3),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: phaseTheme.accentColor.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  _currentGreeting,
                  style: TextStyle(
                    color: phaseTheme.accentColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [phaseTheme.cardColor1, phaseTheme.cardColor2],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: phaseTheme.cardColor2.withValues(alpha: 0.25),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                phaseTheme.phaseName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              phaseTheme.flowerName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              phaseTheme.flowerMeaning,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.25),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          phaseTheme.flowerEmoji,
                          style: const TextStyle(fontSize: 36),
                        ),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(color: Colors.white24, height: 1),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Sonraki Tahmini Regl',
                            style: TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                          Text(
                            nextPredictedStart != null
                                ? _formatReadableDate(nextPredictedStart)
                                : 'Henüz kayıt yok',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      if (nextPredictedStart != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _getCountdownText(nextPredictedStart),
                            style: TextStyle(
                              color: phaseTheme.accentColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    icon: Icons.loop,
                    iconColor: const Color(0xFF528B74),
                    bgColor: const Color(0xFFE8F5EF),
                    title: 'Ortalama Döngü',
                    value: '$avgCycle Gün',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    icon: Icons.water_drop_outlined,
                    iconColor: const Color(0xFFB5838D),
                    bgColor: const Color(0xFFF8ECEF),
                    title: 'Ortalama Süre',
                    value: '$avgDuration Gün',
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            Container(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: phaseTheme.accentColor.withValues(alpha: 0.2),
                ),
              ),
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
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                    onDaySelected: (selectedDay, focusedDay) {
                      setState(() {
                        _selectedDay = _normalize(selectedDay);
                        _focusedDay = focusedDay;
                      });
                    },
                    calendarBuilders: CalendarBuilders(
                      defaultBuilder: (context, day, focusedDay) {
                        final hasLog = _dailyLogs.containsKey(
                          DatabaseHelper.instance.formatDate(day),
                        );

                        if (_isPeriodDay(day)) {
                          return _buildDayCircle(
                            day.day,
                            const Color(0xFFE5989B),
                            Colors.white,
                            null,
                            hasLog,
                          );
                        }
                        if (_isPredictedPeriodDay(day)) {
                          return _buildDayCircle(
                            day.day,
                            const Color(0xFFFFF0F3),
                            const Color(0xFFB5838D),
                            Border.all(
                              color: const Color(0xFFE5989B),
                              width: 1.5,
                            ),
                            hasLog,
                          );
                        }
                        if (_isFertileDay(day)) {
                          return _buildDayCircle(
                            day.day,
                            const Color(0xFFFFF3D6),
                            const Color(0xFFD48C1C),
                            null,
                            hasLog,
                          );
                        }
                        if (hasLog) {
                          return _buildDayCircle(
                            day.day,
                            const Color(0xFFE8F5EF),
                            const Color(0xFF528B74),
                            null,
                            true,
                          );
                        }
                        return null;
                      },
                    ),
                  ),
                  const Divider(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildLegendItem(const Color(0xFFE5989B), null, 'Regl'),
                      _buildLegendItem(
                        const Color(0xFFFFF0F3),
                        Border.all(color: const Color(0xFFE5989B), width: 1.5),
                        'Tahmini',
                      ),
                      _buildLegendItem(const Color(0xFFFFF3D6), null, 'Yumurtlama'),
                      _buildLegendItem(const Color(0xFFE8F5EF), null, 'Notlu Gün'),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: _toggleSelectedDate,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isSelectedSaved
                            ? Colors.grey.shade300
                            : phaseTheme.accentColor,
                        foregroundColor:
                            isSelectedSaved ? Colors.black87 : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: Icon(
                        isSelectedSaved
                            ? Icons.delete_outline
                            : Icons.check_circle_outline,
                      ),
                      label: Text(
                        isSelectedSaved ? 'Günü Kaldır' : 'Regl Günü İşaretle',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
                if (!isSelectedSaved) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 1,
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: _logFiveDays,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: phaseTheme.accentColor,
                          side: BorderSide(
                            color: phaseTheme.accentColor,
                            width: 1.5,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          '+5 Gün',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),

            const SizedBox(height: 16),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: phaseTheme.accentColor.withValues(alpha: 0.2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Bugün Nasıl Hissediyorsun?',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      if (_selectedDay != null)
                        Text(
                          _formatReadableDate(_selectedDay!),
                          style: TextStyle(
                            color: phaseTheme.accentColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _moodOptions.map((mood) {
                      final isSelected = selectedMood == mood['label'];
                      return ChoiceChip(
                        label: Text('${mood['emoji']} ${mood['label']}'),
                        selected: isSelected,
                        selectedColor: const Color(0xFFFFF3D6),
                        backgroundColor: const Color(0xFFF7F9FA),
                        onSelected: (_) => _toggleMood(mood['label']!),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Belirtiler & Semptomlar',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _symptomOptions.map((symptom) {
                      final isSelected =
                          selectedSymptoms.contains(symptom['label']);
                      return FilterChip(
                        label: Text('${symptom['emoji']} ${symptom['label']}'),
                        selected: isSelected,
                        selectedColor: const Color(0xFFE8F5EF),
                        backgroundColor: const Color(0xFFF7F9FA),
                        onSelected: (_) => _toggleSymptom(symptom['label']!),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),

            if (clusters.isNotEmpty) ...[
              const SizedBox(height: 22),
              const Text(
                'Döngü Geçmişi',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ...clusters.reversed.toList().asMap().entries.map((entry) {
                final index = entry.key;
                final cluster = entry.value;
                final reversedClusters = clusters.reversed.toList();
                int? cycleDiff;
                if (index + 1 < reversedClusters.length) {
                  cycleDiff = cluster.first
                      .difference(reversedClusters[index + 1].first)
                      .inDays;
                }

                return Card(
                  color: Colors.white,
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: Colors.grey.shade200),
                  ),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFF8ECEF),
                      child: Text('🌸', style: TextStyle(fontSize: 18)),
                    ),
                    title: Text(
                      'Başlangıç: ${_formatReadableDate(cluster.first)}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text('Süre: ${cluster.length} gün'),
                    trailing: cycleDiff != null
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F5EF),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '$cycleDiff günlük döngü',
                              style: const TextStyle(
                                color: Color(0xFF528B74),
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          )
                        : const Text(
                            'İlk kayıt',
                            style: TextStyle(color: Colors.grey, fontSize: 12),
                          ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String title,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: iconColor.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDayCircle(
    int day,
    Color bg,
    Color textColor,
    BoxBorder? border,
    bool hasDot,
  ) {
    return Container(
      margin: const EdgeInsets.all(5.0),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        border: border,
        shape: BoxShape.circle,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$day',
            style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
          ),
          if (hasDot)
            Container(
              width: 4,
              height: 4,
              margin: const EdgeInsets.only(top: 1),
              decoration: BoxDecoration(
                color: textColor,
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(Color color, BoxBorder? border, String label) {
    return Row(
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            border: border,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
        ),
      ],
    );
  }
}