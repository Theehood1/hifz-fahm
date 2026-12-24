import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../quran/reader.dart';

const path = [(1, 'Al-Faatiha'), (112, 'Al-Ikhlaas'), (114, 'An-Naas'), (113, 'Al-Falaq'), (108, 'Al-Kawthar'), (103, "Al-'Asr")];

// One ayah per lesson: hear and learn each word, then prove it.
class LessonPage extends StatefulWidget {
  const LessonPage({super.key, required this.prefs});
  final SharedPreferences prefs;
  @override
  State<LessonPage> createState() => _LessonState();
}

class _LessonState extends State<LessonPage> {
  final player = AudioPlayer();
  List verses = [];
  List words = [], queue = [];
  List<String> choices = [], pool = [];
  String? picked;
  String error = '';
  int at = 0, ayah = 0, step = 0, i = 0; // step: 0 learn, 1 test, 2 done

  int get done => widget.prefs.getInt('lessons') ?? 0;
  String meaning(dynamic w) => '${w['translation']['text']}';

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  Future<void> load() async {
    // Find which surah and ayah the finished lesson count has reached.
    var left = done;
    try {
      for (at = 0; at < path.length; at++) {
        final s = path[at].$1;
        final j = await cached('wbw_$s', 'https://api.quran.com/api/v4/verses/by_chapter/$s?words=true&word_fields=text_uthmani&per_page=50');
        verses = j['verses'];
        if (left < verses.length) break;
        left -= verses.length;
      }
      if (at == path.length) {
        setState(() => error = 'You finished every lesson. Well done!');
        return;
      }
      ayah = left;
      words = [for (final w in verses[ayah]['words']) if (w['char_type_name'] == 'word') w];
      pool = {for (final v in verses) for (final w in v['words']) if (w['char_type_name'] == 'word') meaning(w)}.toList();
      if (mounted) {
        setState(() {
          step = 0;
          i = 0;
        });
      }
    } catch (_) {
      if (mounted) setState(() => error = 'Connect to the internet to load this lesson.');
    }
  }

  Future<void> say(dynamic w) async {
    try {
      await player.play(UrlSource('https://audio.qurancdn.com/${w['audio_url']}'));
    } catch (_) {}
  }

  void deal() {
    picked = null;
    final right = meaning(queue.first);
    choices = [right, ...(pool.where((m) => m != right).toList()..shuffle()).take(3)]..shuffle();
  }

  void next() => setState(() {
        if (step == 0) {
          if (i < words.length - 1) {
            i++;
          } else {
            step = 1;
            queue = [...words]..shuffle();
            deal();
          }
          return;
        }
        final w = queue.removeAt(0);
        if (picked != meaning(w)) queue.add(w);
        if (queue.isEmpty) {
          step = 2;
          widget.prefs.setInt('lessons', done + 1);
        } else {
          deal();
        }
      });

  Widget arabic(String t, [double size = 48]) => Text(t, textDirection: TextDirection.rtl, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'AmiriQuran', fontSize: size, height: 2.4));

  List<Widget> content() {
    if (step == 2) {
      return [
        const Text('You now understand this ayah:', textAlign: TextAlign.center, style: TextStyle(fontSize: 20)),
        arabic(words.map((w) => w['text_uthmani']).join(' '), 30),
        for (final w in words) ListTile(onTap: () => say(w), leading: const Icon(Icons.volume_up), title: Text(meaning(w)), trailing: Text('${w['text_uthmani']}', style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 22))),
        FilledButton(onPressed: load, child: const Text('Next lesson')),
      ];
    }
    final w = step == 0 ? words[i] : queue.first;
    return [
      Text(step == 0 ? 'Learn word ${i + 1} of ${words.length}' : 'Your turn: ${queue.length} left', textAlign: TextAlign.center),
      arabic('${w['text_uthmani']}'),
      IconButton.filledTonal(onPressed: () => say(w), iconSize: 36, icon: const Icon(Icons.volume_up)),
      const SizedBox(height: 16),
      if (step == 0) ...[
        Text('${w['transliteration']?['text'] ?? ''}', textAlign: TextAlign.center, style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 18)),
        Text(meaning(w), textAlign: TextAlign.center, style: const TextStyle(fontSize: 24)),
        const SizedBox(height: 24),
        FilledButton(onPressed: next, child: Text(i < words.length - 1 ? 'Next word' : 'Test me')),
      ] else ...[
        for (final c in choices)
          Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.all(14),
                      backgroundColor: picked == null
                          ? null
                          : c == meaning(w)
                              ? Colors.green.withAlpha(90)
                              : c == picked
                                  ? Colors.red.withAlpha(90)
                                  : null),
                  onPressed: () {
                    if (picked == null) setState(() => picked = c);
                  },
                  child: Text(c))),
        if (picked != null) FilledButton(onPressed: next, child: const Text('Continue')),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(at < path.length ? '${path[at].$2} · ayah ${ayah + 1}' : 'Lessons')),
        body: SafeArea(
            child: error.isNotEmpty || words.isEmpty
                ? Center(child: Text(error.isEmpty ? 'Loading…' : error))
                : ListView(padding: const EdgeInsets.all(16), children: content())),
      );
}
