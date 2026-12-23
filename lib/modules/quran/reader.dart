import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared/offline.dart';
import 'mushaf.dart';

// Fetches once, then reads the saved copy when offline.
Future<dynamic> cached(String key, String url) async {
  final f = File('$audioDir/$key.json');
  if (f.existsSync()) return jsonDecode(await f.readAsString());
  final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 30));
  if (r.statusCode != 200) throw 'Failed';
  final text = utf8.decode(r.bodyBytes);
  final data = jsonDecode(text);
  await f.writeAsString(text);
  return data;
}

const themes = {
  'Modern': (Color(0xFFF4F4F4), Color(0xFF111111), Color(0xFFD5EFE3)),
  'Paper': (Color(0xFFFDF6E0), Color(0xFF222222), Color(0xFFF5E3AC)),
  'Dark': (Color(0xFF121212), Color(0xFFEEEEEE), Color(0xFF1F4A3A)),
};

class ReaderPage extends StatefulWidget {
  const ReaderPage({super.key, required this.player, required this.first, required this.prefs, required this.names, required this.server});
  final AudioPlayer player;
  final int first;
  final SharedPreferences prefs;
  final List<dynamic> names;
  final String server;
  @override
  State<ReaderPage> createState() => _ReaderState();
}

class _ReaderState extends State<ReaderPage> {
  final watch = Stopwatch()..start();
  final subs = <StreamSubscription>[];
  late int surah = widget.first;
  List<dynamic> text = [], times = [];
  List<GlobalKey> keys = [];
  int current = 0;
  String message = '';
  bool estimated = false, follow = true;
  int word = 0;

  // Ayah text with the word being recited coloured.
  List<InlineSpan> words(int k) {
    final t = text[0]['ayahs'][k]['text'] as String;
    if (current != k + 1 || word == 0 || colours) return tajweed(t);
    var n = k == 0 && surah != 1 && surah != 9 ? -4 : 0; // skip the bismillah
    return [
      for (final w in t.split(' '))
        TextSpan(text: '$w ', style: RegExp(r'[\u0621-\u064A\u0671]').hasMatch(w) && ++n == word ? const TextStyle(color: Colors.teal) : null)
    ];
  }

  // No timing data: estimate from the text, corrected by the ayahs the reader taps.
  List<int>? sizes;
  String get syncKey => 'sync_${widget.server}_$surah';
  Map<String, dynamic> get marks => jsonDecode(widget.prefs.getString(syncKey) ?? '{}');

  List<dynamic> estimate(Duration? total) {
    if (total == null || text.isEmpty) return [];
    // Letters, plus extra for long madd and for the pause after each ayah.
    sizes ??= [
      for (final a in text[0]['ayahs'])
        () {
          final t = (a['text'] as String).replaceAllMapped(mark, (m) => m[2]!);
          return t.replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED ]'), '').length + 5 * '\u0653'.allMatches(t).length + 8;
        }()
    ];
    const lead = 20; // most recordings open with a few words before ayah 1
    final at = <int>[lead];
    for (final n in sizes!) {
      at.add(at.last + n);
    }
    final points = <(int, int)>[(0, 0)];
    final saved = marks;
    for (var k = 0; k < sizes!.length; k++) {
      final ms = saved['${k + 1}'] as int?;
      if (ms != null && ms > points.last.$2 && ms < total.inMilliseconds) points.add((at[k], ms));
    }
    points.add((at.last, total.inMilliseconds));
    var p = 0;
    return [
      for (var k = 0; k < sizes!.length; k++)
        () {
          while (points[p + 1].$1 < at[k]) {
            p++;
          }
          final (w0, t0) = points[p];
          final (w1, t1) = points[p + 1];
          return {'ayah': k + 1, 'start_time': t0 + (t1 - t0) * (at[k] - w0) ~/ (w1 - w0)};
        }()
    ];
  }

  // Tap an ayah as it starts, to line the scrolling up with the voice.
  void sync(int n) {
    final ms = widget.player.position.inMilliseconds;
    final saved = marks..removeWhere((k, v) => (int.parse(k) < n && v >= ms) || (int.parse(k) > n && v <= ms));
    saved['$n'] = ms;
    widget.prefs.setString(syncKey, jsonEncode(saved));
    setState(() {
      current = n;
      follow = true;
      times = estimate(widget.player.duration);
    });
    reveal();
  }

  void reveal() {
    if (current > 0 && current <= keys.length && keys[current - 1].currentContext != null) {
      Scrollable.ensureVisible(keys[current - 1].currentContext!, alignment: 0.2, duration: const Duration(milliseconds: 400));
    }
  }

  String get theme => widget.prefs.getString('theme') ?? 'Paper';
  bool get colours => widget.prefs.getBool('tajweed') ?? false;
  String get language => widget.prefs.getString('readLang') ?? 'en.sahih';

  @override
  void initState() {
    super.initState();
    load();
    subs.add(widget.player.currentIndexStream.listen((k) {
      if (k != null && widget.first + k <= 114 && widget.first + k != surah) {
        surah = widget.first + k;
        load();
      }
    }));
    subs.add(widget.player.positionStream.listen((at) {
      if (estimated) times = estimate(widget.player.duration);
      var now = 0;
      for (final t in times) {
        if (at.inMilliseconds >= t['start_time']) now = t['ayah'];
      }
      var w = 0;
      if (now > 0 && now <= times.length) {
        for (final g in (times[now - 1]['seg'] as List?) ?? []) {
          if (g.length == 3 && at.inMilliseconds >= g[1]) w = (g[0] as num).toInt();
        }
      }
      if (!mounted || (now == current && w == word)) return;
      final moved = now != current;
      setState(() {
        current = now;
        word = w;
      });
      if (moved && follow) reveal();
    }));
  }

  @override
  void dispose() {
    addReading(widget.prefs, watch);
    for (final s in subs) {
      s.cancel();
    }
    super.dispose();
  }

  Future<void> load() async {
    final s = surah;
    setState(() {
      text = [];
      times = [];
      current = 0;
      word = 0;
      estimated = false;
      sizes = null;
      follow = true;
      message = 'Loading…';
    });
    try {
      final j = await cached('text_${s}_${language}_$colours', 'https://api.alquran.cloud/v1/surah/$s/editions/${colours ? 'quran-tajweed' : 'quran-uthmani'},en.transliteration,$language');
      if (!mounted || s != surah) return;
      setState(() {
        text = j['data'];
        keys = List.generate(text[0]['ayahs'].length, (_) => GlobalKey());
        message = '';
      });
    } catch (_) {
      if (mounted) setState(() => message = 'Could not load the text. Connect to the internet once for this surah.');
      return;
    }
    if (qdcTemplate != null) {
      try {
        final j = await cached('qdc_${reciter}_$s', timingUrl(s));
        final t = [for (final v in j['audio_file']['timestamps']) {'ayah': int.parse('${v['verse_key']}'.split(':')[1]), 'start_time': (v['timestamp_from'] as num).toInt(), 'seg': v['segments']}];
        if (mounted && s == surah) setState(() => times = t);
        return;
      } catch (_) {}
    }
    try {
      if (qdcTemplate != null) throw 'Different recording';
      final reads = await cached('timing_reads', 'https://mp3quran.net/api/v3/ayat_timing/reads') as List;
      final read = reads.firstWhere((r) => '${r['folder_url']}'.replaceAll(RegExp(r'^https?://|/$'), '') == widget.server);
      final t = await cached('timing_${read['id']}_$s', 'https://mp3quran.net/api/v3/ayat_timing?surah=$s&read=${read['id']}') as List;
      if (t.isEmpty) throw 'No timing';
      if (mounted && s == surah) setState(() => times = t);
    } catch (_) {
      if (mounted && s == surah) {
        setState(() {
          estimated = true;
          message = 'No exact timing here. While it plays, tap each ayah as it starts if the scrolling is off. Your taps are saved.';
        });
      }
    }
  }

  void jump(int step) {
    final want = (current + step).clamp(1, keys.length);
    for (final t in times) {
      if (t['ayah'] == want) widget.player.seek(Duration(milliseconds: t['start_time']));
    }
  }

  @override
  Widget build(BuildContext context) {
    final (paper, ink, mark) = themes[theme]!;
    final p = widget.player;
    return Scaffold(
      backgroundColor: paper,
      appBar: AppBar(title: PopupMenuButton<int>(
          tooltip: 'Change surah',
          onSelected: (s) => Navigator.pop(context, s),
          itemBuilder: (_) => [for (var s = 1; s <= 114; s++) PopupMenuItem(value: s, child: Text('$s. ${widget.names.length == 114 ? widget.names[s - 1] : 'Surah'}'))],
          child: Text('${widget.names.length == 114 ? widget.names[surah - 1] : 'Surah $surah'} ▾', overflow: TextOverflow.ellipsis)), actions: [
        IconButton(
            tooltip: 'Tajweed colours',
            icon: Icon(colours ? Icons.color_lens : Icons.color_lens_outlined),
            onPressed: () async {
              await widget.prefs.setBool('tajweed', !colours);
              load();
            }),
        PopupMenuButton<int>(
            tooltip: 'Go to ayah',
            icon: const Icon(Icons.format_list_numbered),
            onSelected: (n) {
              setState(() {
                current = n;
                follow = true;
              });
              reveal();
              for (final t in times) {
                if (t['ayah'] == n) widget.player.seek(Duration(milliseconds: t['start_time']));
              }
            },
            itemBuilder: (_) => [for (var n = 1; n <= keys.length; n++) PopupMenuItem(value: n, child: Text('Ayah $surah:$n'))]),
        PopupMenuButton<String>(
            icon: const Icon(Icons.palette),
            onSelected: (v) => setState(() => widget.prefs.setString('theme', v)),
            itemBuilder: (_) => [for (final t in themes.keys) PopupMenuItem(value: t, child: Text(t))]),
        PopupMenuButton<String>(
            icon: const Icon(Icons.translate),
            onSelected: (v) async {
              await widget.prefs.setString('readLang', v);
              load();
            },
            itemBuilder: (_) => const [PopupMenuItem(value: 'en.sahih', child: Text('English')), PopupMenuItem(value: 'sw.barwani', child: Text('Kiswahili'))]),
      ]),
      floatingActionButton: follow
          ? null
          : FloatingActionButton.extended(
              onPressed: () {
                setState(() => follow = true);
                reveal();
              },
              icon: const Icon(Icons.my_location),
              label: const Text('Follow audio')),
      body: NotificationListener<UserScrollNotification>(
        onNotification: (_) {
          if (follow && p.playing) setState(() => follow = false);
          return false;
        },
        child: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (message.isNotEmpty) Text(message, style: TextStyle(color: ink)),
          if (text.isNotEmpty)
            for (var k = 0; k < keys.length; k++)
              GestureDetector(
                onTap: estimated && p.playing ? () => sync(k + 1) : null,
                child: Container(
                key: keys[k],
                padding: const EdgeInsets.all(12),
                color: current == k + 1 ? mark : null,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text.rich(TextSpan(children: [...words(k), TextSpan(text: ' ﴿${k + 1}﴾')]), textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'AmiriQuran', color: ink, fontSize: 28, height: 2)),
                  Text(text[1]['ayahs'][k]['text'], style: TextStyle(color: ink.withAlpha(170), fontStyle: FontStyle.italic)),
                  const SizedBox(height: 6),
                  Text(text[2]['ayahs'][k]['text'], style: TextStyle(color: ink, fontSize: 16)),
                ]),
              ),
              ),
        ]),
      ),
      ),
      bottomNavigationBar: SafeArea(
          child: Container(
        color: mark,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${reciters[reciter]!.$1} · Reading ${((widget.prefs.getInt(today()) ?? 0) + watch.elapsed.inSeconds) ~/ 60}/${widget.prefs.getInt('goal') ?? 5} mins', style: TextStyle(color: ink, fontSize: 12)),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          TextButton(
              onPressed: () async {
                await p.setSpeed(p.speed == 1 ? 1.25 : p.speed > 1 ? 0.75 : 1);
                if (mounted) setState(() {});
              },
              child: Text('${p.speed}x', style: TextStyle(color: ink))),
          IconButton(color: ink, icon: const Icon(Icons.skip_previous), onPressed: times.isEmpty ? null : () => jump(-1)),
          StreamBuilder<bool>(
              stream: p.playingStream,
              builder: (_, snap) => IconButton(color: ink, iconSize: 40, icon: Icon(snap.data == true ? Icons.pause_circle : Icons.play_circle), onPressed: () => p.playing ? p.pause() : p.play())),
          IconButton(color: ink, icon: const Icon(Icons.skip_next), onPressed: times.isEmpty ? null : () => jump(1)),
          ]),
        ]),
      )),
    );
  }
}
