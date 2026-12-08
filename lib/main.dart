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
      title: 'Period Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.pink),
        scaffoldBackgroundColor: const Color(0xFFFFF8FA),
        useMaterial3: true,
      ),
      home: const CalendarScreen(),
    );
  }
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

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
    _loadSavedDates();
  }

  DateTime _normalize(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  Future<void> _loadSavedDates() async {
    final dates = await DatabaseHelper.instance.getPeriodDates();
    setState(() {
      _savedDates = dates.map(_normalize).toList()..sort();
    });
  }

  bool _isPeriodDay(DateTime day) {
    return _savedDates.any((savedDate) => isSameDay(savedDate, day));
  }

  // Ardışık işaretlenen günleri tek bir regl döngüsü (kümesi) olarak gruplar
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

  // Son 6 döngüye kadar olan başlangıç tarihleri arasındaki ortalama süreyi hesaplar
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

  // Ortalama kanama (regl) süresini hesaplar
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
    final avgCycle = _calculateAverageCycleLength();
    return clusters.last.first.add(Duration(days: avgCycle));
  }

  bool _isPredictedPeriodDay(DateTime day) {
    final nextStart = _getNextPredictedStart();
    if (nextStart == null) return false;
    final duration = _calculateAveragePeriodDuration();

    for (int i = 0; i < duration; i++) {
      if (isSameDay(nextStart.add(Duration(days: i)), day)) {
        return true;
      }
    }
    return false;
  }

  // Tahmini reglden ~14 gün önceki doğurganlık penceresini kontrol eder
  bool _isFertileDay(DateTime day) {
    final nextStart = _getNextPredictedStart();
    if (nextStart == null) return false;
    final ovulationDay = nextStart.subtract(const Duration(days: 14));

    for (int i = -3; i <= 1; i++) {
      if (isSameDay(ovulationDay.add(Duration(days: i)), day)) {
        return true;
      }
    }
    return false;
  }

  Future<void> _toggleSelectedDate() async {
    if (_selectedDay == null) return;

    if (_isPeriodDay(_selectedDay!)) {
      await DatabaseHelper.instance.deletePeriodDate(_selectedDay!);
    } else {
      await DatabaseHelper.instance.insertPeriodDate(_selectedDay!);
    }
    await _loadSavedDates();
  }

  Future<void> _logFiveDays() async {
    if (_selectedDay == null) return;
    for (int i = 0; i < 5; i++) {
      await DatabaseHelper.instance.insertPeriodDate(_selectedDay!.add(Duration(days: i)));
    }
    await _loadSavedDates();
  }

  String _formatReadableDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  String _getCountdownText(DateTime nextDate) {
    final today = _normalize(DateTime.now());
    final diff = nextDate.difference(today).inDays;
    if (diff > 0) return 'In $diff ${diff == 1 ? 'day' : 'days'}';
    if (diff == 0) return 'Expected today';
    return '${diff.abs()} ${diff.abs() == 1 ? 'day' : 'days'} late';
  }

  @override
  Widget build(BuildContext context) {
    final clusters = _getCycleClusters();
    final nextPredictedStart = _getNextPredictedStart();
    final avgCycle = _calculateAverageCycleLength();
    final avgDuration = _calculateAveragePeriodDuration();
    final isSelectedSaved = _selectedDay != null && _isPeriodDay(_selectedDay!);

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.favorite, color: Colors.pink, size: 22),
            SizedBox(width: 8),
            Text('Period Tracker', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Üst Geri Sayım ve Tahmin Kartı (Gradient)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.pink.shade400, Colors.pink.shade700],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.pink.withValues(alpha: 0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'NEXT PREDICTED PERIOD',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.1,
                        ),
                      ),
                      if (nextPredictedStart != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _getCountdownText(nextPredictedStart),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    nextPredictedStart != null
                        ? _formatReadableDate(nextPredictedStart)
                        : 'No records yet',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    clusters.length < 2
                        ? 'Using standard 28-day cycle reference'
                        : 'Based on last ${(clusters.length - 1) > 6 ? 6 : (clusters.length - 1)} recorded cycles',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 2. İstatistik Kartları
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    icon: Icons.loop,
                    iconColor: Colors.pink,
                    title: 'Avg Cycle',
                    value: '$avgCycle Days',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    icon: Icons.water_drop,
                    iconColor: Colors.redAccent,
                    title: 'Avg Period',
                    value: '$avgDuration ${avgDuration == 1 ? 'Day' : 'Days'}',
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // 3. Takvim Kartı ve Renk Açıklaması
            Container(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.pink.shade100),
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
                      titleTextStyle: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                    onDaySelected: (selectedDay, focusedDay) {
                      setState(() {
                        _selectedDay = selectedDay;
                        _focusedDay = focusedDay;
                      });
                    },
                    calendarBuilders: CalendarBuilders(
                      defaultBuilder: (context, day, focusedDay) {
                        if (_isPeriodDay(day)) {
                          return _buildDayCircle(day.day, Colors.pink, Colors.white, null);
                        }
                        if (_isPredictedPeriodDay(day)) {
                          return _buildDayCircle(
                            day.day,
                            Colors.pink.shade50,
                            Colors.pink,
                            Border.all(color: Colors.pink, width: 1.5),
                          );
                        }
                        if (_isFertileDay(day)) {
                          return _buildDayCircle(
                            day.day,
                            Colors.purple.shade50,
                            Colors.purple.shade700,
                            null,
                          );
                        }
                        return null;
                      },
                    ),
                  ),
                  const Divider(height: 20),
                  // Renk Açıklaması (Legend)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildLegendItem(Colors.pink, null, 'Period'),
                      _buildLegendItem(
                        Colors.pink.shade50,
                        Border.all(color: Colors.pink, width: 1.5),
                        'Predicted',
                      ),
                      _buildLegendItem(Colors.purple.shade100, null, 'Fertile Window'),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 4. Gün İşaretleme Butonları
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: _toggleSelectedDate,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isSelectedSaved ? Colors.grey.shade300 : Colors.pink,
                        foregroundColor: isSelectedSaved ? Colors.black87 : Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: Icon(isSelectedSaved ? Icons.delete_outline : Icons.check_circle_outline),
                      label: Text(
                        isSelectedSaved ? 'Remove Day' : 'Log Period Day',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
                if (!isSelectedSaved) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 1,
                    child: SizedBox(
                      height: 50,
                      child: OutlinedButton(
                        onPressed: _logFiveDays,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.pink,
                          side: const BorderSide(color: Colors.pink, width: 1.5),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        child: const Text(
                          '+5 Days',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),

            // 5. Geçmiş Döngüler Listesi
            if (clusters.isNotEmpty) ...[
              const SizedBox(height: 24),
              const Text(
                'Cycle History',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ...clusters.reversed.toList().asMap().entries.map((entry) {
                final index = entry.key;
                final cluster = entry.value;
                final reversedClusters = clusters.reversed.toList();
                int? cycleDiff;
                if (index + 1 < reversedClusters.length) {
                  cycleDiff = cluster.first.difference(reversedClusters[index + 1].first).inDays;
                }

                return Card(
                  color: Colors.white,
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.grey.shade200),
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.pink.shade50,
                      child: const Icon(Icons.water_drop, color: Colors.pink, size: 20),
                    ),
                    title: Text(
                      'Started: ${_formatReadableDate(cluster.first)}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Duration: ${cluster.length} ${cluster.length == 1 ? 'day' : 'days'}',
                    ),
                    trailing: cycleDiff != null
                        ? Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.pink.shade50,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '$cycleDiff-day cycle',
                              style: const TextStyle(
                                color: Colors.pink,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          )
                        : const Text('First log', style: TextStyle(color: Colors.grey, fontSize: 12)),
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
    required String title,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.pink.shade100),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
              Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDayCircle(int day, Color bg, Color textColor, BoxBorder? border) {
    return Container(
      margin: const EdgeInsets.all(6.0),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        border: border,
        shape: BoxShape.circle,
      ),
      child: Text(
        '$day',
        style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildLegendItem(Color color, BoxBorder? border, String label) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, border: border, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
      ],
    );
  }
}