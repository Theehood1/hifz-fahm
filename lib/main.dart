import 'dart:convert';
import 'dart:math';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'modules/memorise/recite.dart';
import 'modules/memorise/more.dart';
import 'shared/offline.dart';
import 'modules/settings/reminder.dart';
import 'modules/memorise/words.dart';
import 'shared/cloud.dart';
import 'modules/quran/quran.dart';
import 'modules/quran/duas.dart';

import 'modules/arabic/arabic.dart';

part 'modules/home/home_tab.dart';
part 'modules/home/tools_page.dart';
part 'modules/memorise/learn_tab.dart';
part 'modules/settings/settings_tab.dart';

const version = String.fromEnvironment('VERSION', defaultValue: '2.22.0');
const repo = String.fromEnvironment('REPO');
const gaps = [1, 3, 7, 14, 30];
const green = Color(0xFF14664F);

final themeMode = ValueNotifier(ThemeMode.system);

void main() => runApp(ValueListenableBuilder(
      valueListenable: themeMode,
      builder: (_, mode, __) => MaterialApp(
        title: 'Hifz & Fahm',
        themeMode: mode,
        theme: ThemeData(colorSchemeSeed: green),
        darkTheme: ThemeData(colorSchemeSeed: green, brightness: Brightness.dark),
        home: const Home(),
      ),
    ));

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final player = AudioPlayer();
  final recorder = AudioRecorder();
  SharedPreferences? prefs;
  Map<String, dynamic> progress = {};
  List<dynamic> ayahs = [];
  List<dynamic> names = [];
  Map<int, String> tafsir = {};
  List<dynamic> translit = [];
  List<dynamic> swahili = [];
  Set<int> hidden = {};
  int surah = 1, i = 0, left = 0, reps = 5, tab = 0;
  bool recording = false;
  String? take, update;
  String message = 'Loading…';

  @override
  void initState() {
    super.initState();
    player.onPlayerComplete.listen((_) {
      if (--left > 0) {
        playAyah();
      } else if (prefs?.getBool('auto') ?? false) {
        advance();
      } else {
        setState(() => left = 0);
      }
    });
    start();
  }

  @override
  void dispose() {
    player.dispose();
    recorder.dispose();
    super.dispose();
  }

  Future<void> start() async {
    prefs = await SharedPreferences.getInstance();
    progress = jsonDecode(prefs!.getString('progress') ?? '{}');
    reps = prefs!.getInt('reps') ?? 5;
    themeMode.value = ThemeMode.values[prefs!.getInt('theme') ?? 0];
    await initAudio();
    (prefs!.getStringList('extra') ?? []).forEach(addReciter);
    reciter = prefs!.getString('reciter') ?? reciter;
    checkUpdate();
    loadNames();
    final last = (prefs!.getString('last') ?? '1:0').split(':');
    await load(int.parse(last[0]), int.parse(last[1]));
  }

  Future<void> checkUpdate() async {
    if (repo.isEmpty) return;
    try {
      final r = await http.get(Uri.parse('https://api.github.com/repos/$repo/releases/latest'));
      final j = jsonDecode(r.body);
      final tag = j['tag_name'];
      final assets = j['assets'] as List;
      if (tag != 'v$version' && assets.isNotEmpty && mounted) {
        setState(() => update = assets.first['browser_download_url']);
      }
    } catch (_) {}
  }

  Future<void> loadNames() async {
    try {
      var saved = prefs!.getString('names');
      if (saved == null) {
        final r = await http.get(Uri.parse('https://api.alquran.cloud/v1/surah'));
        saved = jsonEncode([for (final x in jsonDecode(r.body)['data']) x['englishName']]);
        await prefs!.setString('names', saved);
      }
      if (mounted) setState(() => names = jsonDecode(saved!));
    } catch (_) {}
  }

  Future<void> loadTranslit(int n) async {
    try {
      var saved = prefs!.getString('r$n');
      if (saved == null) {
        final r = await http.get(Uri.parse('https://api.alquran.cloud/v1/surah/$n/en.transliteration'));
        if (r.statusCode != 200) return;
        saved = jsonEncode([for (final a in jsonDecode(utf8.decode(r.bodyBytes))['data']['ayahs']) (a['text'] as String).replaceAll(RegExp(r'<[^>]*>'), '')]);
        await prefs!.setString('r$n', saved);
      }
      if (mounted && surah == n) setState(() => translit = jsonDecode(saved!));
    } catch (_) {}
  }

  Future<void> loadSwahili(int n) async {
    try {
      var saved = prefs!.getString('w$n');
      if (saved == null) {
        final r = await http.get(Uri.parse('https://api.alquran.cloud/v1/surah/$n/sw.barwani'));
        if (r.statusCode != 200) return;
        saved = jsonEncode([for (final a in jsonDecode(utf8.decode(r.bodyBytes))['data']['ayahs']) a['text']]);
        await prefs!.setString('w$n', saved);
      }
      if (mounted && surah == n) setState(() => swahili = jsonDecode(saved!));
    } catch (_) {}
  }

  Future<void> loadTafsir(int n) async {
    try {
      var saved = prefs!.getString('t$n');
      final fresh = saved == null;
      if (fresh) {
        final r = await http.get(Uri.parse('https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/tafsir/en-tafsir-al-mukhtasar/$n.json'));
        if (r.statusCode != 200) return;
        saved = utf8.decode(r.bodyBytes);
      }
      final j = jsonDecode(saved!);
      final List list = j is List ? j : j['ayahs'];
      final map = <int, String>{for (final a in list) a['ayah'] as int: '${a['text']}'};
      if (fresh) await prefs!.setString('t$n', saved);
      if (mounted && surah == n) setState(() => tafsir = map);
    } catch (_) {}
  }

  Future<void> load(int n, [int at = 0]) async {
    await quiet();
    setState(() {
      surah = n;
      ayahs = [];
      tafsir = {};
      translit = [];
      swahili = [];
      message = 'Loading…';
    });
    loadTafsir(n);
    loadTranslit(n);
    loadSwahili(n);
    try {
      var saved = prefs!.getString('s$n');
      if (saved == null) {
        final r = await http.get(Uri.parse('https://api.alquran.cloud/v1/surah/$n/editions/quran-uthmani,en.sahih,ar.alafasy'));
        final d = jsonDecode(r.body)['data'];
        saved = jsonEncode([
          for (var k = 0; k < (d[0]['ayahs'] as List).length; k++)
            {'ar': d[0]['ayahs'][k]['text'], 'en': d[1]['ayahs'][k]['text'], 'au': d[2]['ayahs'][k]['audio']}
        ]);
        await prefs!.setString('s$n', saved);
      }
      if (!mounted || surah != n) return;
      setState(() {
        ayahs = jsonDecode(saved!);
        i = at;
        hidden = {};
        message = '';
      });
      prefs!.setString('last', '$n:$at');
    } catch (_) {
      if (mounted) setState(() => message = 'Could not load. Check your internet and tap retry.');
    }
  }

  Future<void> quiet() async {
    left = 0;
    await player.stop();
    if (recording) await recorder.stop();
    recording = false;
    take = null;
  }

  Future<void> move(int to) async {
    await quiet();
    prefs!.setString('last', '$surah:$to');
    setState(() {
      i = to;
      hidden = {};
      message = '';
    });
  }

  Future<void> playAyah() async {
    try {
      await player.play(audioSource(ayahs[i]['au']));
    } catch (_) {
      setState(() {
        left = 0;
        message = 'Audio needs an internet connection.';
      });
    }
  }

  // Auto mode: go to the next ayah, then on to the next surah.
  Future<void> advance() async {
    if (i < ayahs.length - 1) {
      await move(i + 1);
    } else if (surah < 114) {
      final next = surah + 1;
      await load(next);
      if (!mounted || tab != 1 || surah != next || ayahs.isEmpty || left != 0) return;
    } else {
      setState(() => left = 0);
      return;
    }
    left = reps;
    await playAyah();
    if (mounted) setState(() {});
  }

  Future<void> listen() async {
    if (recording) return;
    if (left > 0) {
      left = 0;
      await player.stop();
    } else {
      left = reps;
      await playAyah();
    }
    setState(() {});
  }

  Future<void> record() async {
    if (recording) {
      final path = await recorder.stop();
      setState(() {
        recording = false;
        take = path;
      });
      return;
    }
    left = 0;
    await player.stop();
    if (!await recorder.hasPermission()) {
      setState(() => message = 'Allow the microphone to record.');
      return;
    }
    final dir = await getTemporaryDirectory();
    await recorder.start(const RecordConfig(), path: '${dir.path}/take.m4a');
    setState(() => recording = true);
  }

  Future<void> playTake() async {
    left = 0;
    await player.stop();
    await player.play(DeviceFileSource(take!));
    setState(() {});
  }

  void rate(String r) {
    final key = '$surah:${i + 1}';
    final old = progress[key];
    final int stage = old == null || r == 'Forgot' ? 0 : r == 'Easy' ? min((old['stage'] as int) + 1, 4) : old['stage'];
    progress[key] = {'stage': stage, 'due': DateTime.now().add(Duration(days: gaps[stage])).millisecondsSinceEpoch};
    prefs!.setString('progress', jsonEncode(progress));
    final last = prefs!.getString('day');
    if (last != day(0)) {
      prefs!.setInt('streak', last == day(1) ? (prefs!.getInt('streak') ?? 0) + 1 : 1);
      prefs!.setString('day', day(0));
      prefs!.setInt('today', 0);
    }
    prefs!.setInt('today', (prefs!.getInt('today') ?? 0) + 1);
    setState(() => message = 'Saved. Review again in ${gaps[stage]} day(s).');
  }

  String day(int ago) {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day - ago).toIso8601String().substring(0, 10);
  }

  double get size => prefs?.getDouble('size') ?? 30;

  Future<void> openAt(int n, int at) async {
    setState(() => tab = 1);
    await load(n, at);
  }

  Widget stat(IconData icon, String value, String label) => Expanded(
      child: Card(
          child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [Icon(icon), Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)), Text(label, textAlign: TextAlign.center)]))));

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final due = progress.keys.where((k) => progress[k]['due'] <= now).toList();
    final words = ayahs.isEmpty ? <String>[] : (ayahs[i]['ar'] as String).split(' ');
    final head = i == 0 && surah != 1 && surah != 9 && words.length > 4 ? 4 : 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Hifz & Fahm')),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (t) async {
          await quiet();
          setState(() => tab = t);
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.menu_book), label: 'Learn'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
      body: tab == 0 ? homeTab(due) : tab == 2 ? settingsTab() : learnTab(words, head),
    );
  }
}
