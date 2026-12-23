import 'dart:convert';
import 'dart:math';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'recite.dart';
import 'more.dart';
import 'offline.dart';
import 'reminder.dart';
import 'words.dart';
import 'cloud.dart';
import 'quran.dart';

const version = String.fromEnvironment('VERSION', defaultValue: '2.11.0');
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

  Widget homeTab(List<String> due) {
    final last = prefs?.getString('day');
    final streak = last == day(0) || last == day(1) ? prefs?.getInt('streak') ?? 0 : 0;
    final today = last == day(0) ? prefs?.getInt('today') ?? 0 : 0;
    final goal = prefs?.getInt('goal') ?? 5;
    final colors = Theme.of(context).colorScheme;
    final name = names.length == 114 ? names[surah - 1] : 'Surah $surah';
    return ListView(padding: const EdgeInsets.all(16), children: [
      if (update != null)
        FilledButton.tonal(onPressed: () => launchUrl(Uri.parse(update!), mode: LaunchMode.externalApplication), child: const Text('Update available: download')),
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), gradient: const LinearGradient(colors: [green, Color(0xFF0B3D4F)])),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Assalamu alaikum', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Text(today >= goal ? 'Today’s goal is done' : '$today of $goal ratings today', style: const TextStyle(color: Colors.white)),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: min(today / goal, 1.0), minHeight: 8, color: const Color(0xFFE0B44C), backgroundColor: Colors.white24),
        ]),
      ),
      Row(children: [
        stat(Icons.local_fire_department, '$streak', 'day streak'),
        stat(Icons.menu_book, '${progress.length}', 'ayahs practised'),
        stat(Icons.refresh, '${due.length}', 'due'),
      ]),
      Card(
          color: colors.primaryContainer,
          child: ListTile(leading: const Icon(Icons.play_circle), title: const Text('Continue'), subtitle: Text('$name, ayah ${i + 1}'), onTap: () => setState(() => tab = 1))),
      if (due.isNotEmpty)
        Card(
            child: ListTile(
                leading: const Icon(Icons.notifications_active),
                title: const Text('Review what is due'),
                onTap: () {
                  final p = due.first.split(':');
                  openAt(int.parse(p[0]), int.parse(p[1]) - 1);
                })),
      Card(
          child: ListTile(
              leading: const Icon(Icons.repeat),
              title: const Text('Repeat a range of ayahs'),
              subtitle: Text(name),
              onTap: ayahs.isEmpty ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => RangeRepeat(name: name, ayahs: ayahs))))),
      Card(
          child: ListTile(
              leading: const Icon(Icons.bar_chart),
              title: const Text('My progress and backup'),
              onTap: prefs == null
                  ? null
                  : () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => Progress(prefs: prefs!, names: names)));
                      setState(() => progress = jsonDecode(prefs!.getString('progress') ?? '{}'));
                    })),
      Download(key: ValueKey('$surah:${ayahs.length}'), name: name, ayahs: ayahs),
      Card(
          child: ListTile(
              leading: const Icon(Icons.quiz),
              title: const Text('Meaning quiz'),
              subtitle: Text(name),
              onTap: ayahs.isEmpty ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => Quiz(name: name, ayahs: ayahs))))),
      const Padding(padding: EdgeInsets.all(8), child: Text('Short surahs')),
      Wrap(spacing: 8, children: [
        for (final n in [1, 103, 108, 110, 112, 113, 114])
          ActionChip(label: Text(names.length == 114 ? names[n - 1] : 'Surah $n'), onPressed: () => openAt(n, 0))
      ]),
    ]);
  }

  Widget settingsTab() {
    if (prefs == null) return const Center(child: CircularProgressIndicator());
    final goal = prefs!.getInt('goal') ?? 5;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Arabic text size: ${size.round()}'),
      Slider(value: size, min: 24, max: 48, divisions: 12, onChanged: (v) => setState(() => prefs!.setDouble('size', v))),
      Text('Daily goal: $goal ratings'),
      Slider(value: goal.toDouble(), min: 1, max: 20, divisions: 19, onChanged: (v) => setState(() => prefs!.setInt('goal', v.round()))),
      SwitchListTile(title: const Text('Show translation'), value: prefs!.getBool('showEn') ?? true, onChanged: (v) => setState(() => prefs!.setBool('showEn', v))),
      SwitchListTile(
          title: const Text('Show transliteration'),
          subtitle: const Text('A reading aid. Follow the audio for correct sounds.'),
          value: prefs!.getBool('showTr') ?? false,
          onChanged: (v) => setState(() => prefs!.setBool('showTr', v))),
      SwitchListTile(title: const Text('Swahili translation (Al-Barwani)'), value: prefs!.getBool('showSw') ?? false, onChanged: (v) => setState(() => prefs!.setBool('showSw', v))),
      SwitchListTile(
          title: const Text('Daily reminder'),
          subtitle: const Text('About every 24 hours from when you switch it on'),
          value: prefs!.getBool('remind') ?? false,
          onChanged: (v) async {
            final ok = await setReminder(v);
            if (ok) await prefs!.setBool('remind', v);
            if (!context.mounted) return;
            setState(() {});
            if (!ok) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Allow notifications in your phone settings.')));
          }),
      const Text('Theme'),
      SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(value: ThemeMode.system, label: Text('Phone')),
            ButtonSegment(value: ThemeMode.light, label: Text('Light')),
            ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
          ],
          selected: {themeMode.value},
          onSelectionChanged: (v) => setState(() {
                themeMode.value = v.first;
                prefs!.setInt('theme', v.first.index);
              })),
      const SizedBox(height: 24),
      OutlinedButton(
          onPressed: () async {
            final yes = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(title: const Text('Reset all progress?'), actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                      TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Reset')),
                    ]));
            if (yes != true) return;
            for (final k in ['progress', 'streak', 'day', 'today']) {
              await prefs!.remove(k);
            }
            setState(() => progress = {});
          },
          child: const Text('Reset progress')),
      const Text('Version $version'),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final due = progress.keys.where((k) => progress[k]['due'] <= now).toList();
    final words = ayahs.isEmpty ? <String>[] : (ayahs[i]['ar'] as String).split(' ');
    final head = i == 0 && surah != 1 && surah != 9 && words.length > 4 ? 4 : 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Hifz & Fahm'), actions: [
        IconButton(
            tooltip: 'Quran',
            icon: const Icon(Icons.headphones),
            onPressed: prefs == null
                ? null
                : () async {
                    await quiet();
                    if (!context.mounted) return;
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => QuranPage(prefs: prefs!, names: names)));
                    setState(() {});
                  }),
        IconButton(tooltip: 'Classes', icon: const Icon(Icons.group), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ClassPage(names: names)))),
      ]),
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
      body: tab == 0 ? homeTab(due) : tab == 2 ? settingsTab() : ListView(padding: const EdgeInsets.all(16), children: [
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
          if (head > 0)
            Text(words.take(head).join(' '), textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'AmiriQuran', fontSize: size * .8, color: Theme.of(context).colorScheme.primary)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Wrap(textDirection: TextDirection.rtl, alignment: WrapAlignment.center, spacing: 8, children: [
              for (var w = head; w < words.length; w++)
                GestureDetector(
                    onTap: () => setState(() => hidden.contains(w) ? hidden.remove(w) : hidden.add(w)),
                    child: Text(hidden.contains(w) ? 'ـــــ' : words[w], textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'AmiriQuran', fontSize: size, height: 2.2)))
            ]),
          ),
          if ((prefs!.getBool('showTr') ?? false) && i < translit.length)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(translit[i], style: const TextStyle(fontStyle: FontStyle.italic))),
          if (prefs!.getBool('showEn') ?? true) Text(ayahs[i]['en']),
          if ((prefs!.getBool('showSw') ?? false) && i < swahili.length)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(swahili[i])),
          Words(key: ValueKey('w$surah:$i'), surah: surah, ayah: i),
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
            DropdownButton<int>(value: reps, items: [for (final n in [1, 3, 5, 10]) DropdownMenuItem(value: n, child: Text(n == 1 ? '1 time' : '$n times'))], onChanged: (n) {
              prefs!.setInt('reps', n!);
              setState(() => reps = n);
            }),
          ]),
          SwitchListTile(
              title: const Text('Auto next'),
              subtitle: const Text('After listening, continue to the next ayah and surah'),
              value: prefs!.getBool('auto') ?? false,
              onChanged: (v) => setState(() => prefs!.setBool('auto', v))),
          Wrap(spacing: 8, children: [
            OutlinedButton(
                onPressed: () => setState(() {
                      final open = [for (var w = head; w < words.length; w++) if (!hidden.contains(w)) w]..shuffle();
                      hidden.addAll(open.take((open.length / 2).ceil()));
                    }),
                child: const Text('Hide more words')),
            OutlinedButton(onPressed: () => setState(() => hidden = {}), child: const Text('Show all')),
            OutlinedButton(onPressed: record, child: Text(recording ? 'Stop recording' : 'Record me')),
            if (take != null) OutlinedButton(onPressed: playTake, child: const Text('Play my recitation')),
          ]),
          FilledButton.icon(
              icon: const Icon(Icons.mic),
              label: const Text('Recite whole surah'),
              onPressed: () async {
                await quiet();
                if (!context.mounted) return;
                await Navigator.push(context, MaterialPageRoute(builder: (_) => Recite(surah: surah, name: names.length == 114 ? names[surah - 1] : 'Surah $surah', ayahs: ayahs)));
                setState(() {});
              }),
          const Padding(padding: EdgeInsets.only(top: 16), child: Text('Recite from memory, then rate yourself:')),
          Wrap(spacing: 8, children: [for (final r in ['Easy', 'Shaky', 'Forgot']) FilledButton.tonal(onPressed: () => rate(r), child: Text(r))]),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            TextButton(onPressed: i > 0 ? () => move(i - 1) : null, child: const Text('Previous ayah')),
            TextButton(onPressed: i < ayahs.length - 1 ? () => move(i + 1) : null, child: const Text('Next ayah')),
          ]),
        ],
        const Text('Text, translation (Sahih International) and audio: AlQuran Cloud. Version $version', style: TextStyle(fontSize: 12)),
      ]),
    );
  }
}
