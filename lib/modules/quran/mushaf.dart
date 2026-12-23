import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'reader.dart';

String today() => 'read_${DateTime.now().toString().substring(0, 10)}';
Future<void> addReading(SharedPreferences p, Stopwatch w) => p.setInt(today(), (p.getInt(today()) ?? 0) + w.elapsed.inSeconds);

// Tajweed marks look like [n:12[letters] in the quran-tajweed edition.
final mark = RegExp(r'\[([a-z])(?::\d+)?\[([^\]]*)\]');
Color? tint(String code) => 'nmop'.contains(code)
    ? Colors.red
    : code == 'q'
        ? Colors.blue
        : 'gfciauw'.contains(code)
            ? Colors.green
            : Colors.grey;

List<InlineSpan> tajweed(String t) {
  final out = <InlineSpan>[];
  var at = 0;
  for (final m in mark.allMatches(t)) {
    out.add(TextSpan(text: t.substring(at, m.start)));
    out.add(TextSpan(text: m[2], style: TextStyle(color: tint(m[1]!))));
    at = m.end;
  }
  out.add(TextSpan(text: t.substring(at)));
  return out;
}

class MushafPage extends StatefulWidget {
  const MushafPage({super.key, required this.prefs});
  final SharedPreferences prefs;
  @override
  State<MushafPage> createState() => _MushafState();
}

class _MushafState extends State<MushafPage> {
  final watch = Stopwatch()..start();
  late int page = widget.prefs.getInt('page') ?? 1;
  late final controller = PageController(initialPage: page - 1);
  final loaded = <String, Future<dynamic>>{};

  bool get colours => widget.prefs.getBool('tajweed') ?? false;

  @override
  void dispose() {
    addReading(widget.prefs, watch);
    controller.dispose();
    super.dispose();
  }

  Future<dynamic> fetch(int n) {
    final edition = colours ? 'quran-tajweed' : 'quran-uthmani';
    final key = 'page_${n}_$edition';
    return loaded[key] ??= cached(key, 'https://api.alquran.cloud/v1/page/$n/$edition').catchError((Object e) {
      loaded.remove(key);
      throw e;
    });
  }

  Future<void> goTo() async {
    final box = TextEditingController();
    final n = await showDialog<int>(
        context: context,
        builder: (c) => AlertDialog(
                title: const Text('Go to page (1 to 604)'),
                content: TextField(controller: box, keyboardType: TextInputType.number),
                actions: [TextButton(onPressed: () => Navigator.pop(c, int.tryParse(box.text)), child: const Text('Go'))]));
    if (n != null && n >= 1 && n <= 604) controller.jumpToPage(n - 1);
  }

  @override
  Widget build(BuildContext context) {
    final (paper, ink, _) = themes[widget.prefs.getString('theme') ?? 'Paper']!;
    return Scaffold(
      backgroundColor: paper,
      appBar: AppBar(title: Text('Page $page'), actions: [
        IconButton(tooltip: 'Go to page', icon: const Icon(Icons.search), onPressed: goTo),
        IconButton(
            tooltip: 'Tajweed colours',
            icon: Icon(colours ? Icons.color_lens : Icons.color_lens_outlined),
            onPressed: () => setState(() => widget.prefs.setBool('tajweed', !colours))),
      ]),
      // Right to left, so pages turn like a printed Mushaf.
      body: PageView.builder(
          controller: controller,
          reverse: true,
          itemCount: 604,
          onPageChanged: (k) {
            setState(() => page = k + 1);
            widget.prefs.setInt('page', page);
          },
          itemBuilder: (_, k) => FutureBuilder<dynamic>(
              future: fetch(k + 1),
              builder: (_, s) {
                if (s.hasError) return Center(child: Text('Connect to the internet to load this page.', style: TextStyle(color: ink)));
                if (!s.hasData) return const Center(child: CircularProgressIndicator());
                final ayahs = s.data['data']['ayahs'] as List;
                final spans = <InlineSpan>[];
                for (final a in ayahs) {
                  if (a['numberInSurah'] == 1) spans.add(TextSpan(text: '\n${a['surah']['name']}\n', style: const TextStyle(fontWeight: FontWeight.bold)));
                  spans.addAll(tajweed(a['text']));
                  spans.add(TextSpan(text: ' ﴿${a['numberInSurah']}﴾ '));
                }
                return SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text('Juz ${ayahs.first['juz']}', textAlign: TextAlign.center, style: TextStyle(color: ink)),
                      Text.rich(TextSpan(children: spans), textDirection: TextDirection.rtl, textAlign: TextAlign.justify, style: TextStyle(fontFamily: 'AmiriQuran', color: ink, fontSize: 25, height: 2.2)),
                      if (colours) Text('Red: madd. Blue: qalqalah. Green: ghunnah, ikhfa, idgham, iqlab. Grey: silent or assimilated.', style: TextStyle(color: ink, fontSize: 12)),
                    ]));
              })),
    );
  }
}
