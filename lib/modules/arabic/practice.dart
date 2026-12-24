import 'dart:math';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../quran/reader.dart';
import 'arabic.dart';
import 'vocab.dart';

// Call whenever something is practised, to keep the daily streak.
void practised(SharedPreferences p) {
  String day(int back) => DateTime.now().subtract(Duration(days: back)).toIso8601String().substring(0, 10);
  if (p.getString('ar_day') == day(0)) return;
  p.setInt('ar_streak', p.getString('ar_day') == day(1) ? (p.getInt('ar_streak') ?? 0) + 1 : 1);
  p.setString('ar_day', day(0));
}

// Title, explanation, then items as arabic=answer separated by semicolons.
const stages = [
  ('Fatha', 'Fatha (َ) gives a short a sound.', 'بَ=ba;تَ=ta;مَ=ma;كَ=ka;سَ=sa'),
  ('Kasra', 'Kasra (ِ) gives a short i sound.', 'بِ=bi;تِ=ti;مِ=mi;كِ=ki;سِ=si'),
  ('Damma', 'Damma (ُ) gives a short u sound.', 'بُ=bu;تُ=tu;مُ=mu;كُ=ku;سُ=su'),
  ('Sukoon', 'A small circle: the letter has no vowel.', 'مِنْ=min;قُلْ=qul;هَلْ=hal;لَمْ=lam;عَنْ=an'),
  ('Shadda', 'Say the letter twice.', 'رَبِّ=rabbi;إِنَّ=inna;ثُمَّ=thumma;كُلُّ=kullu;حَقُّ=haqqu'),
  ('Tanween', 'A doubled mark adds an n sound.', 'أَحَدٌ=ahadun;كِتَابٍ=kitaabin;عِلْمًا=ilman;نُورٌ=noorun'),
  ('Long vowels', 'Alif, waw and ya stretch the sound.', 'قَالَ=qaala;يَقُولُ=yaqoolu;قِيلَ=qeela;نَار=naar;دِين=deen'),
  ('Hamza', 'A short catch in the throat, on its own or carried by another letter.', 'أَمْر=amr (command);إِنْسَان=insaan (human);مُؤْمِن=mu’min (believer);سَمَاء=samaa’ (sky);بِئْر=bi’r (well)'),
  ('Sun and moon letters', 'Before a sun letter the l of al is silent and the letter doubles.', 'ٱلشَّمْس=ash-shams (sun);ٱلنَّاس=an-naas (people);ٱلرَّحِيم=ar-raheem (the merciful);ٱلْقَمَر=al-qamar (moon);ٱلْكِتَاب=al-kitaab (book)'),
  ('Masculine and feminine', 'Feminine words often end in ة.', 'مُعَلِّم=teacher (man);مُعَلِّمَة=teacher (woman);طَالِب=student (man);طَالِبَة=student (woman)'),
  ('One, two, many', 'Arabic has a special form for two.', 'كِتَاب=one book;كِتَابَانِ=two books;كُتُب=books;مُسْلِم=one Muslim;مُسْلِمُونَ=many Muslims'),
  ('Sentences', 'Arabic often leaves out is and are.', 'ٱللَّهُ أَكْبَرُ=Allah is the Greatest;ٱلْبَيْتُ كَبِيرٌ=the house is big;هَٰذَا قَلَمٌ=this is a pen;أَنَا طَالِبٌ=I am a student'),
  ('A short story', 'Read each line, then choose what it says.', 'ذَهَبَ أَحْمَدُ إِلَى ٱلسُّوقِ=Ahmad went to the market;ٱشْتَرَىٰ خُبْزًا وَحَلِيبًا=He bought bread and milk;ثُمَّ رَجَعَ إِلَى ٱلْبَيْتِ=Then he returned home;فَرِحَتْ أُمُّهُ=His mother was happy'),
];

List<(String, String)> items(String s) => [for (final e in s.split(';')) (e.split('=')[0], e.split('=')[1])];

// Each stage opens after every item in the one before has been answered correctly.
class ReadingPage extends StatefulWidget {
  const ReadingPage({super.key, required this.prefs});
  final SharedPreferences prefs;
  @override
  State<ReadingPage> createState() => _ReadingState();
}

class _ReadingState extends State<ReadingPage> {
  bool passed(int i) => items(stages[i].$3).every((w) => (widget.prefs.getInt('ar_${w.$1}') ?? 0) > 0);

  @override
  Widget build(BuildContext context) {
    var open = 1;
    // Passing a later stage also keeps earlier progress open after new stages are added.
    for (var i = 0; i < stages.length; i++) {
      if (passed(i) && i + 2 > open) open = i + 2;
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Reading stages')),
      body: SafeArea(
          child: ListView(children: [
        for (var i = 0; i < stages.length; i++)
          ListTile(
              enabled: i < open,
              leading: Icon(i >= open ? Icons.lock : passed(i) ? Icons.check_circle : Icons.play_circle),
              title: Text(stages[i].$1),
              subtitle: Text(stages[i].$2),
              onTap: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => TopicPage(prefs: widget.prefs, title: stages[i].$1, words: items(stages[i].$3))));
                if (mounted) setState(() {});
              }),
      ])),
    );
  }
}

class WritingPage extends StatefulWidget {
  const WritingPage({super.key, required this.prefs});
  final SharedPreferences prefs;
  @override
  State<WritingPage> createState() => _WritingState();
}

class _WritingState extends State<WritingPage> {
  final list = [...pairs(letters), ('مِنْ', 'from'), ('قُلْ', 'say'), ('رَبّ', 'Lord'), ('كِتَاب', 'book'), ('نُور', 'light'), ('قَلْب', 'heart')];
  final strokes = <List<Offset>>[];
  int i = 0;
  bool guide = true;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Write: ${list[i].$2}'), actions: [IconButton(tooltip: 'Guide', icon: Icon(guide ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => guide = !guide))]),
        body: SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(children: [
                  Text(guide ? 'Trace from right to left' : 'Write it from memory'),
                  const SizedBox(height: 8),
                  Expanded(
                      child: ClipRect(
                          child: GestureDetector(
                              onPanStart: (d) => setState(() => strokes.add([d.localPosition])),
                              onPanUpdate: (d) => setState(() => strokes.last.add(d.localPosition)),
                              child: Container(
                                  width: double.infinity,
                                  color: Colors.white,
                                  child: CustomPaint(
                                      foregroundPainter: Ink2(strokes),
                                      child: Center(child: guide ? Text(list[i].$1, textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 130, color: Color(0x33000000))) : null)))))),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    TextButton(onPressed: () => setState(() => strokes.isEmpty ? null : strokes.removeLast()), child: const Text('Undo')),
                    TextButton(onPressed: () => setState(strokes.clear), child: const Text('Clear')),
                    FilledButton(
                        onPressed: () => setState(() {
                              if (strokes.isNotEmpty) practised(widget.prefs);
                              strokes.clear();
                              i = (i + 1) % list.length;
                            }),
                        child: const Text('Next')),
                  ]),
                ]))),
      );
}

class Ink2 extends CustomPainter {
  Ink2(this.strokes);
  final List<List<Offset>> strokes;
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = Colors.black
      ..strokeWidth = 7
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final s in strokes) {
      final path = Path()..moveTo(s.first.dx, s.first.dy);
      for (final p in s) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, pen);
    }
  }

  @override
  bool shouldRepaint(Ink2 old) => true;
}

class ListeningPage extends StatefulWidget {
  const ListeningPage({super.key, required this.prefs});
  final SharedPreferences prefs;
  @override
  State<ListeningPage> createState() => _ListeningState();
}

class _ListeningState extends State<ListeningPage> {
  final player = AudioPlayer();
  List words = [], choices = [];
  dynamic right, picked;
  String status = 'Loading…';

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
    try {
      final s = [1, 112, 113, 114][Random().nextInt(4)];
      final j = await cached('wbw_$s', 'https://api.quran.com/api/v4/verses/by_chapter/$s?words=true&word_fields=text_uthmani&per_page=50');
      final seen = <String>{};
      words = [for (final v in j['verses']) for (final w in v['words']) if (w['char_type_name'] == 'word' && seen.add('${w['text_uthmani']}')) w];
      if (mounted) setState(deal);
    } catch (_) {
      if (mounted) setState(() => status = 'Connect to the internet for listening practice.');
    }
  }

  void deal() {
    picked = null;
    choices = ([...words]..shuffle()).take(4).toList();
    right = choices[Random().nextInt(choices.length)];
    play();
  }

  Future<void> play() async {
    try {
      await player.play(UrlSource('https://audio.qurancdn.com/${right['audio_url']}'));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Listening test')),
        body: SafeArea(
            child: words.isEmpty
                ? Center(child: Text(status))
                : ListView(padding: const EdgeInsets.all(16), children: [
                    const Text('Which word did you hear?', textAlign: TextAlign.center),
                    IconButton.filledTonal(iconSize: 48, onPressed: play, icon: const Icon(Icons.volume_up)),
                    for (final c in choices)
                      Card(
                          color: picked == null ? null : c == right ? Colors.green.withAlpha(90) : c == picked ? Colors.red.withAlpha(90) : null,
                          child: ListTile(
                              title: Text('${c['text_uthmani']}', textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 30, height: 2.2)),
                              onTap: () {
                                if (picked != null) return;
                                practised(widget.prefs);
                                setState(() => picked = c);
                              })),
                    if (picked != null) FilledButton(onPressed: () => setState(deal), child: const Text('Next')),
                  ])),
      );
}

// Everything answered wrongly and not yet put right.
List<(String, String)> weak(SharedPreferences p) {
  final all = <String, String>{
    for (final w in [...pairs(letters), ...pairs(common), for (final t in vocab.values) ...deck(t), for (final t in talk.values) ...deck(t), for (final s in stages) ...items(s.$3)]) w.$1: w.$2
  };
  return [for (final e in all.entries) if (p.getInt('ar_${e.key}') == 0) (e.key, e.value)];
}
