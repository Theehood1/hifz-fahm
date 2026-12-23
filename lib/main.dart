import 'dart:convert';
import 'dart:math';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const version = String.fromEnvironment('VERSION', defaultValue: '2.2.0');
const repo = String.fromEnvironment('REPO');
const gaps = [1, 3, 7, 14, 30];
const green = Color(0xFF14664F);

void main() => runApp(MaterialApp(
      title: 'Hifz & Fahm',
      theme: ThemeData(colorSchemeSeed: green),
      darkTheme: ThemeData(colorSchemeSeed: green, brightness: Brightness.dark),
      home: const Home(),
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
  Set<int> hidden = {};
  int surah = 1, i = 0, left = 0, reps = 5;
  bool recording = false;
  String? take, update;
  String message = 'Loading…';

  @override
  void initState() {
    super.initState();
    player.onPlayerComplete.listen((_) {
      if (--left > 0) {
        playAyah();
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
    checkUpdate();
    loadNames();
    await load(1);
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
      message = 'Loading…';
    });
    loadTafsir(n);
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
    setState(() {
      i = to;
      hidden = {};
      message = '';
    });
  }

  Future<void> playAyah() async {
    try {
      await player.play(UrlSource(ayahs[i]['au']));
    } catch (_) {
      setState(() {
        left = 0;
        message = 'Audio needs an internet connection.';
      });
    }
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
    setState(() => message = 'Saved. Review again in ${gaps[stage]} day(s).');
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final due = progress.keys.where((k) => progress[k]['due'] <= now).toList();
    final words = ayahs.isEmpty ? <String>[] : (ayahs[i]['ar'] as String).split(' ');
    return Scaffold(
      appBar: AppBar(title: const Text('Hifz & Fahm')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (update != null)
          FilledButton.tonal(
              onPressed: () => launchUrl(Uri.parse(update!), mode: LaunchMode.externalApplication),
              child: const Text('Update available: download')),
        if (due.isNotEmpty)
          TextButton(
              onPressed: () {
                final p = due.first.split(':');
                load(int.parse(p[0]), int.parse(p[1]) - 1);
              },
              child: Text('${due.length} ayahs due: review now')),
        DropdownButton<int>(
            isExpanded: true,
            value: surah,
            items: [for (var n = 1; n <= 114; n++) DropdownMenuItem(value: n, child: Text(names.length == 114 ? '$n. ${names[n - 1]}' : 'Surah $n'))],
            onChanged: prefs == null ? null : (n) => load(n!)),
        if (message.isNotEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(message)),
        if (ayahs.isEmpty && prefs != null) TextButton(onPressed: () => load(surah), child: const Text('Retry')),
        if (ayahs.isNotEmpty) ...[
          Row(children: [
            const Text('Ayah '),
            DropdownButton<int>(value: i, items: [for (var k = 0; k < ayahs.length; k++) DropdownMenuItem(value: k, child: Text('${k + 1}'))], onChanged: (k) => move(k!)),
            Text(' of ${ayahs.length}'),
          ]),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Wrap(textDirection: TextDirection.rtl, alignment: WrapAlignment.center, spacing: 8, children: [
              for (var w = 0; w < words.length; w++)
                GestureDetector(
                    onTap: () => setState(() => hidden.contains(w) ? hidden.remove(w) : hidden.add(w)),
                    child: Text(hidden.contains(w) ? 'ـــــ' : words[w], textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 30, height: 2.2)))
            ]),
          ),
          Text(ayahs[i]['en']),
          ExpansionTile(
            key: ValueKey('$surah:$i'),
            title: const Text('Tafsir: Al-Mukhtasar'),
            childrenPadding: const EdgeInsets.all(8),
            children: [Text(tafsir[i + 1] ?? 'Not available. Check your internet and choose the surah again.')],
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: FilledButton(onPressed: listen, child: Text(left > 0 ? 'Stop' : 'Listen'))),
            const SizedBox(width: 12),
            DropdownButton<int>(value: reps, items: [for (final n in [3, 5, 10]) DropdownMenuItem(value: n, child: Text('$n times'))], onChanged: (n) => setState(() => reps = n!)),
          ]),
          Wrap(spacing: 8, children: [
            OutlinedButton(
                onPressed: () => setState(() {
                      final open = [for (var w = 0; w < words.length; w++) if (!hidden.contains(w)) w]..shuffle();
                      hidden.addAll(open.take((open.length / 2).ceil()));
                    }),
                child: const Text('Hide more words')),
            OutlinedButton(onPressed: () => setState(() => hidden = {}), child: const Text('Show all')),
            OutlinedButton(onPressed: record, child: Text(recording ? 'Stop recording' : 'Record me')),
            if (take != null) OutlinedButton(onPressed: playTake, child: const Text('Play my recitation')),
          ]),
          const Padding(padding: EdgeInsets.only(top: 16), child: Text('Recite from memory, then rate yourself:')),
          Wrap(spacing: 8, children: [for (final r in ['Easy', 'Shaky', 'Forgot']) FilledButton.tonal(onPressed: () => rate(r), child: Text(r))]),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            TextButton(onPressed: i > 0 ? () => move(i - 1) : null, child: const Text('Previous ayah')),
            TextButton(onPressed: i < ayahs.length - 1 ? () => move(i + 1) : null, child: const Text('Next ayah')),
          ]),
        ],
        const Text('Text, translation (Sahih International) and audio (Alafasy): AlQuran Cloud. Version $version', style: TextStyle(fontSize: 12)),
      ]),
    );
  }
}
