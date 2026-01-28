import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:csv/csv.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'azan_scheduler.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/services.dart';

const platform = MethodChannel('azan_channel');
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initAzanNotifications(); // 🔔 WICHTIG
  runApp(const MyApp());
}

const Map<String, String> prayerArabic = {
  'Fajr': 'الفجر',
  'Shuruq': 'الشروق',
  'Zuhr': 'الظهر',
  'Asr': 'العصر',
  'Maghrib': 'المغرب',
  'Isha': 'العشاء',
};

const Map<String, int> prayerIds = {
  'Fajr': 1,
  'Shuruq': 2,
  'Zuhr': 3,
  'Asr': 4,
  'Maghrib': 5,
  'Isha': 6,
};

/// ================= APP ROOT =================
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AzanLu',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.teal),
      home: const HomePage(),
    );
  }
}

/// ================= HOME =================
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final AudioPlayer _player = AudioPlayer();

  String nextPrayer = '';
  Duration remaining = Duration.zero;
  Timer? clockTimer;

  bool loading = true;
  bool showMoreDays = false;

  List<Map<String, String>> allDays = [];
  Map<String, String>? today;
  Map<String, String>? tomorrow;
  List<Map<String, String>> laterDays = [];

  Map<String, bool> azanEnabled = {};

  //Timer? azanTimer;

  @override
  void initState() {
    super.initState();
    requestNotificationPermission();
    init();
  }

  @override
  void dispose() {
    // azanTimer?.cancel();
    super.dispose();
  }

  /// ================= INIT =================
  Future<void> init() async {
    try {
      await loadAzanSettings();
      await loadCsvAndDays();
      // startAzanChecker();
      setState(() => loading = false);
      startClock();
    } catch (e, st) {
      print('Init failed: $e\n$st'); // für Logcat sichtbar
      setState(() => loading = false); // immer App anzeigen
    }
  }

  Future<void> requestNotificationPermission() async {
    if (await Permission.notification.isDenied) {
      await Permission.notification.request();
    }
  }

  Future<void> cancelNativeAzanAlarm(String prayer) async {
    await platform.invokeMethod('cancelAzanAlarm', {'id': prayerIds[prayer]});
  }

  void startClock() {
    clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      calculateNextPrayer();
    });
  }

  void calculateNextPrayer() {
    if (today == null || today!.isEmpty) return;

    final now = DateTime.now();

    for (final e in today!.entries) {
      if (e.key == 'Datum') continue;

      final t = e.value.split(':');
      final prayerTime = DateTime(
        now.year,
        now.month,
        now.day,
        int.parse(t[0]),
        int.parse(t[1]),
      );

      if (prayerTime.isAfter(now)) {
        setState(() {
          nextPrayer = '${prayerArabic[e.key]} – ${e.value}';
          remaining = prayerTime.difference(now);
        });
        return;
      }
    }

    // 🔹 Wenn alle Gebete vorbei → morgen Fajr
    if (tomorrow != null && tomorrow!.isNotEmpty) {
      final t = tomorrow!['Fajr']!.split(':');
      final fajrTomorrow = DateTime(
        now.year,
        now.month,
        now.day + 1,
        int.parse(t[0]),
        int.parse(t[1]),
      );

      setState(() {
        nextPrayer = 'Fajr um ${tomorrow!['Fajr']}';
        remaining = fajrTomorrow.difference(now);
      });
    }
  }

  /// ================= PERSISTENCE =================
  Future<void> loadAzanSettings() async {
    final prefs = await SharedPreferences.getInstance();
    for (final p in ['Fajr', 'Shuruq', 'Zuhr', 'Asr', 'Maghrib', 'Isha']) {
      azanEnabled[p] = prefs.getBool(p) ?? true;
    }
  }

  Future<void> saveAzan(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  /// ================= CSV =================
  Future<void> loadCsvAndDays() async {
    final url = Uri.parse(
      'https://raw.githubusercontent.com/Jalal-Sarokhan/csv/refs/heads/main/gebetszeiten_2026.csv',
    );

    final response = await http.get(url);
    final clean = utf8
        .decode(response.bodyBytes)
        .replaceAll('´', '')
        .replaceAll('\r\n', '\n');

    final rows = const CsvToListConverter(
      fieldDelimiter: ';',
      eol: '\n',
    ).convert(clean);

    final header = rows.first.map((e) => e.toString()).toList();
    allDays = rows.skip(1).map((r) {
      final m = <String, String>{};
      for (int i = 0; i < header.length; i++) {
        m[header[i]] = r[i].toString();
      }
      return m;
    }).toList();

    final now = DateTime.now();

    today = findDay(now);
    tomorrow = findDay(now.add(const Duration(days: 1)));

    final todayIndex = allDays.indexWhere(
      (e) => parseDate(e['Datum']!) == DateTime(now.year, now.month, now.day),
    );

    if (todayIndex != -1) {
      laterDays = allDays.skip(todayIndex + 2).take(28).toList();
    }
    for (final entry in today!.entries) {
      if (entry.key == 'Datum') continue;
      if (azanEnabled[entry.key] != true) continue;

      final t = entry.value.split(':');
      final now = DateTime.now();

      final time = DateTime(
        now.year,
        now.month,
        now.day,
        int.parse(t[0]),
        int.parse(t[1]),
      );

      if (time.isAfter(now)) {
        await setNativeAzanAlarm(entry.key, time);
      }
    }
  }

  DateTime parseDate(String s) {
    final p = s.split('.');
    return DateTime(int.parse(p[2]), int.parse(p[1]), int.parse(p[0]));
  }

  Map<String, String>? findDay(DateTime d) {
    return allDays.firstWhere((e) {
      final date = parseDate(e['Datum']!);
      return date.year == d.year && date.month == d.month && date.day == d.day;
    }, orElse: () => {});
  }

  /// ================= AZAN =================
  /*void startAzanChecker() {
    azanTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      if (today == null) return;
      final now = DateTime.now();

      for (final e in today!.entries) {
        if (e.key == 'Datum') continue;
        if (azanEnabled[e.key] != true) continue;

        final t = e.value.split(':');
        if (now.hour == int.parse(t[0]) &&
            now.minute == int.parse(t[1]) &&
            now.second < 5) {
          await _player.play(AssetSource('assets/azan.mp3'));
        }
      }
    });
  }
*/
  /// ================= UI =================
  ///

  Widget headerCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text('الوقت الحالي: ${TimeOfDay.now().format(context)}'),
            const SizedBox(height: 8),
            Text('الصلاة القادمة: $nextPrayer'),
            const SizedBox(height: 8),
            Text(
              'الوقت المتبقي: '
              '${remaining.inHours.toString().padLeft(2, '0')}:'
              '${(remaining.inMinutes % 60).toString().padLeft(2, '0')}:'
              '${(remaining.inSeconds % 60).toString().padLeft(2, '0')}',
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          'AzanLu',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),

      body: GestureDetector(
        onTap: () => setState(() => showMoreDays = false),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            headerCard(),
            const SizedBox(height: 16),
            prayerTable(),
            const SizedBox(height: 16),

            // 🔔 TEST-BUTTON (NUR ZUM TESTEN)
            ElevatedButton(
              onPressed: () async {
                await platform.invokeMethod('playAzan');
              },
              child: const Text('اختبار الأذان'),
            ),
            ElevatedButton(
              onPressed: () async {
                await platform.invokeMethod('stopAzan');
              },
              child: const Text('إيقاف الأذان'),
            ),

            const SizedBox(height: 16),

            // 👇 dein bestehender Button bleibt
            if (!showMoreDays)
              ElevatedButton(
                onPressed: () => setState(() => showMoreDays = true),
                child: const Text('عرض جميع الأوقات'),
              ),

            if (showMoreDays) ...laterDays.map((d) => dayRow(d)),
          ],
        ),
      ),
    );
  }

  Widget prayerTable() {
    return Card(
      child: Column(
        children: [
          headerRow(),
          prayerRow('Fajr'),
          prayerRow('Shuruq'),
          prayerRow('Zuhr'),
          prayerRow('Asr'),
          prayerRow('Maghrib'),
          prayerRow('Isha'),
        ],
      ),
    );
  }

  Widget headerRow() {
    return const Padding(
      padding: EdgeInsets.all(8),
      child: Row(
        children: [
          Expanded(child: Text('الصلاة')),
          Expanded(child: Text('اليوم', textAlign: TextAlign.center)),
          Expanded(child: Text('غداً', textAlign: TextAlign.center)),
          SizedBox(width: 60, child: Text('الأذان')),
        ],
      ),
    );
  }

  Widget prayerRow(String p) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      child: Row(
        children: [
          Expanded(child: Text(prayerArabic[p] ?? p)),
          Expanded(child: Text(today?[p] ?? '', textAlign: TextAlign.center)),
          Expanded(
            child: Text(tomorrow?[p] ?? '', textAlign: TextAlign.center),
          ),
          Switch(
            value: azanEnabled[p] ?? true,
            onChanged: (v) async {
              setState(() => azanEnabled[p] = v);
              await saveAzan(p, v);

              final t = today?[p]?.split(':');
              if (t == null) return;

              final now = DateTime.now();
              final time = DateTime(
                now.year,
                now.month,
                now.day,
                int.parse(t[0]),
                int.parse(t[1]),
              );

              if (!v) {
                await cancelNativeAzanAlarm(p);
              } else if (time.isAfter(now)) {
                await setNativeAzanAlarm(p, time);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget dayRow(Map<String, String> d) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              d['Datum']!,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const Divider(),
            ...d.entries
                .where((e) => e.key != 'Datum')
                .map((e) => Text('${e.key}: ${e.value}')),
          ],
        ),
      ),
    );
  }

  Future<void> setNativeAzanAlarm(String prayer, DateTime time) async {
    await platform.invokeMethod('setAzanAlarm', {
      'id': prayerIds[prayer],
      'timestamp': time.millisecondsSinceEpoch,
      'prayer': prayer, // 👈 WICHTIG
    });
  }
}
