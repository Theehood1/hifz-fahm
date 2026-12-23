import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'offline.dart';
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

  String get theme => widget.prefs.getString('theme') ?? 'Paper';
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
      var now = 0;
      for (final t in times) {
        if (at.inMilliseconds >= t['start_time']) now = t['ayah'];
      }
      if (now == current || !mounted) return;
      setState(() => current = now);
      if (now > 0 && now <= keys.length && keys[now - 1].currentContext != null) {
        Scrollable.ensureVisible(keys[now - 1].currentContext!, alignment: 0.2, duration: const Duration(milliseconds: 300));
      }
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
      message = 'Loading…';
    });
    try {
      final j = await cached('text_${s}_$language', 'https://api.alquran.cloud/v1/surah/$s/editions/quran-uthmani,en.transliteration,$language');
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
    try {
      final reads = await cached('timing_reads', 'https://mp3quran.net/api/v3/ayat_timing/reads') as List;
      final read = reads.firstWhere((r) => '${r['folder_url']}'.replaceAll(RegExp(r'^https?://|/$'), '') == widget.server);
      final t = await cached('timing_${read['id']}_$s', 'https://mp3quran.net/api/v3/ayat_timing?surah=$s&read=${read['id']}') as List;
      if (mounted && s == surah) setState(() => times = t);
    } catch (_) {
      if (mounted) setState(() => message = 'Ayah highlighting is not available for this reciter or surah.');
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
      appBar: AppBar(title: Text(widget.names.length == 114 ? widget.names[surah - 1] : 'Surah $surah'), actions: [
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (message.isNotEmpty) Text(message, style: TextStyle(color: ink)),
          if (text.isNotEmpty)
            for (var k = 0; k < keys.length; k++)
              Container(
                key: keys[k],
                padding: const EdgeInsets.all(12),
                color: current == k + 1 ? mark : null,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('${text[0]['ayahs'][k]['text']} ﴿${k + 1}﴾', textDirection: TextDirection.rtl, style: TextStyle(color: ink, fontSize: 28, height: 2)),
                  Text(text[1]['ayahs'][k]['text'], style: TextStyle(color: ink.withAlpha(170), fontStyle: FontStyle.italic)),
                  const SizedBox(height: 6),
                  Text(text[2]['ayahs'][k]['text'], style: TextStyle(color: ink, fontSize: 16)),
                ]),
              ),
        ]),
      ),
      bottomNavigationBar: SafeArea(
          child: Container(
        color: mark,
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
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
      )),
    );
  }
}
