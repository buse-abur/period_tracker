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

  Future<void> _loadSavedDates() async {
    final dates = await DatabaseHelper.instance.getPeriodDates();
    setState(() {
      _savedDates = dates;
    });
  }

  bool _isPeriodDay(DateTime day) {
    return _savedDates.any((savedDate) => isSameDay(savedDate, day));
  }

  // Son 6 döngüye kadar olan aralıkların ortalamasını hesaplar
  int _calculateAverageCycleLength() {
    if (_savedDates.length < 2) {
      return 28; // Yeterli veri yoksa standart 28 gün
    }

    List<int> cycleLengths = [];
    for (int i = 1; i < _savedDates.length; i++) {
      final difference = _savedDates[i].difference(_savedDates[i - 1]).inDays;
      if (difference > 0) {
        cycleLengths.add(difference);
      }
    }

    if (cycleLengths.isEmpty) return 28;

    // 6'dan fazla döngü varsa sadece son 6 döngüyü al
    final recentCycles = cycleLengths.length > 6
        ? cycleLengths.sublist(cycleLengths.length - 6)
        : cycleLengths;

    final totalDays = recentCycles.reduce((a, b) => a + b);
    return (totalDays / recentCycles.length).round();
  }

  DateTime? _getNextPredictedDate() {
    if (_savedDates.isEmpty) return null;
    final avgCycle = _calculateAverageCycleLength();
    return _savedDates.last.add(Duration(days: avgCycle));
  }

  String _getPredictionSubtitle(DateTime predictedDate) {
    final formattedDate = _formatReadableDate(predictedDate);
    if (_savedDates.length < 2) {
      return '$formattedDate (Standard 28-day cycle)';
    }

    final cycleCount = (_savedDates.length - 1) > 6 ? 6 : (_savedDates.length - 1);
    final avgDays = _calculateAverageCycleLength();
    return '$formattedDate ($avgDays-day avg from last $cycleCount ${cycleCount == 1 ? 'cycle' : 'cycles'})';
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

  String _formatReadableDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final nextPredictedDate = _getNextPredictedDate();
    final isSelectedSaved = _selectedDay != null && _isPeriodDay(_selectedDay!);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Period Tracker'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Tahmin Bilgi Kartı
            Card(
              color: Colors.pink.shade50,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    const Icon(Icons.auto_graph, color: Colors.pink, size: 32),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Next Predicted Period',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            nextPredictedDate != null
                                ? _getPredictionSubtitle(nextPredictedDate)
                                : 'Log your period start dates to see prediction',
                            style: TextStyle(color: Colors.grey.shade800),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Takvim
            TableCalendar(
              firstDay: DateTime.utc(2020, 1, 1),
              lastDay: DateTime.utc(2030, 12, 31),
              focusedDay: _focusedDay,
              selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
              onDaySelected: (selectedDay, focusedDay) {
                setState(() {
                  _selectedDay = selectedDay;
                  _focusedDay = focusedDay;
                });
              },
              calendarBuilders: CalendarBuilders(
                defaultBuilder: (context, day, focusedDay) {
                  // 1. Kaydedilmiş regl günleri (Koyu Pembe)
                  if (_isPeriodDay(day)) {
                    return Container(
                      margin: const EdgeInsets.all(6.0),
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Colors.pink,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${day.day}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    );
                  }
                  // 2. Tahmini sonraki regl günü (Açık Pembe Çerçeveli)
                  if (nextPredictedDate != null && isSameDay(nextPredictedDate, day)) {
                    return Container(
                      margin: const EdgeInsets.all(6.0),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.pink.shade50,
                        border: Border.all(color: Colors.pink, width: 2),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${day.day}',
                        style: const TextStyle(color: Colors.pink, fontWeight: FontWeight.bold),
                      ),
                    );
                  }
                  return null;
                },
              ),
            ),
            const Spacer(),
            // Kaydet / Sil Butonu
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _toggleSelectedDate,
                style: ElevatedButton.styleFrom(
                  backgroundColor: isSelectedSaved ? Colors.grey.shade300 : Colors.pink,
                  foregroundColor: isSelectedSaved ? Colors.black87 : Colors.white,
                ),
                icon: Icon(isSelectedSaved ? Icons.delete_outline : Icons.check),
                label: Text(
                  isSelectedSaved ? 'Remove Period Start Date' : 'Log Period Start Date',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}