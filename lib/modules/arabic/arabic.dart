import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../quran/reader.dart';
import 'lesson.dart';
import 'practice.dart';
import 'vocab.dart';
import 'levels.dart';
import 'foundations.dart';
import 'assessment.dart';

const letters = 'ا Alif,ب Ba,ت Ta,ث Tha,ج Jim,ح Ha,خ Kha,د Dal,ذ Dhal,ر Ra,ز Zay,س Sin,ش Shin,ص Sad,ض Dad,ط Taa,ظ Zaa,ع Ayn,غ Ghayn,ف Fa,ق Qaf,ك Kaf,ل Lam,م Mim,ن Nun,ه Haa,و Waw,ي Ya';
const common = 'مِنْ from,فِي in,عَلَىٰ on,إِلَىٰ to,عَنْ about,مَعَ with,لَا no / not,مَا what / not,إِنَّ indeed,أَنْ that,قَالَ he said,كَانَ he was,ٱللَّه Allah,رَبّ Lord,هُوَ he,هُمْ they,أَنْتَ you,نَحْنُ we,ٱلَّذِي the one who,هَٰذَا this,ذَٰلِكَ that one,كُلّ every / all,يَوْم day,أَرْض earth,سَمَاء sky,نَاس people,كِتَاب book,رَسُول messenger,عَذَاب punishment,جَنَّة garden / paradise';

List<(String, String)> pairs(String s) => [for (final e in s.split(',')) (e.substring(0, e.indexOf(' ')), e.substring(e.indexOf(' ') + 1))];

class ArabicPage extends StatefulWidget {
  const ArabicPage({super.key});
  @override
  State<ArabicPage> createState() => _ArabicState();
}

class _ArabicState extends State<ArabicPage> {
  SharedPreferences? prefs;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => prefs = p);
    });
  }

  Widget card(IconData icon, String title, String subtitle, Widget page) => Card(
      child: ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
            if (mounted) setState(() {});
          }));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Learn Arabic')),
      body: prefs == null
          ? const SizedBox()
          : ListView(padding: const EdgeInsets.all(12), children: [
              Text('🔥 ${prefs!.getInt('ar_streak') ?? 0} day streak', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
              card(Icons.school_outlined, 'Arabic Foundations', 'Alphabet forms, vowels, reading rules and beginner sentences', const ArabicFoundationsPage()),
              card(Icons.record_voice_over, 'Speaking, listening & reading', 'Guided practice for the language skills', const ArabicSkillsGuidePage()),
              card(Icons.mic, 'Speech & handwriting check', 'Recognise spoken Arabic and handwritten text', const ArabicAssessmentPage()),
              card(Icons.play_circle, 'Start here: today\'s lesson', '${prefs!.getInt('lessons') ?? 0} ayahs understood', LessonPage(prefs: prefs!)),
              card(Icons.auto_stories, 'Reading stages', 'Vowel marks to short stories', ReadingPage(prefs: prefs!)),
              card(Icons.draw, 'Writing', 'Trace with your finger', WritingPage(prefs: prefs!)),
              card(Icons.hearing, 'Listening test', 'Hear a word, find it', ListeningPage(prefs: prefs!)),
              if (weak(prefs!).isNotEmpty) card(Icons.replay, 'Weak words', '${weak(prefs!).length} to review', Cards(prefs: prefs!, words: weak(prefs!), title: 'Weak words')),
              card(Icons.abc, '1. Letters', 'Names and vowel marks', const LettersPage()),
              card(Icons.link, 'Join letters', 'How shapes change in a word', const JoinPage()),
              card(Icons.extension, 'Build the word', '${prefs!.getInt('ar_points') ?? 0} points', BuildGame(prefs: prefs!)),
              card(Icons.style, '2. Vocabulary', 'Words by topic', VocabPage(prefs: prefs!)),
              card(Icons.menu_book, '3. Words in context', 'Short surahs, word by word', ContextPage(prefs: prefs!)),
              card(Icons.account_tree, '4. How words are built', 'Roots and attached words', const RootsPage()),
              card(Icons.school, '5. Grammar', 'Short lessons with a question', const GrammarPage()),
              card(Icons.lightbulb, '6. Understand', 'Guess the ayah, then check', const UnderstandPage()),
            ]),
    );
  }
}

class LettersPage extends StatelessWidget {
  const LettersPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Letters'), actions: [
          TextButton(
              onPressed: () async {
                final p = await SharedPreferences.getInstance();
                if (context.mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => Cards(prefs: p, words: pairs(letters), title: 'Letter quiz')));
              },
              child: const Text('Quiz'))
        ]),
        body: SafeArea(child: GridView.extent(maxCrossAxisExtent: 120, childAspectRatio: .6, padding: const EdgeInsets.all(8), children: [
          for (final l in pairs(letters))
            Card(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(l.$1, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 34, height: 2)),
              const SizedBox(height: 14),
              Text(l.$2),
              // Fatha, kasra, damma.
              Text('${l.$1}\u064E  ${l.$1}\u0650  ${l.$1}\u064F', textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 20, height: 2)),
            ])),
        ])),
      );
}

// Flashcards. A card is learned after three correct answers; missed ones start again.
class Cards extends StatefulWidget {
  const Cards({super.key, required this.prefs, required this.words, required this.title});
  final SharedPreferences prefs;
  final List<(String, String)> words;
  final String title;
  @override
  State<Cards> createState() => _CardsState();
}

class _CardsState extends State<Cards> {
  late final queue = [...widget.words]..sort((a, b) => score(a).compareTo(score(b)));
  List<String> choices = [];
  String? picked;
  int right = 0, wrong = 0;
  int score((String, String) w) => widget.prefs.getInt('ar_${w.$1}') ?? 0;

  @override
  void initState() {
    super.initState();
    deal();
  }

  void deal() {
    picked = null;
    if (queue.isEmpty) return;
    final others = {for (final w in widget.words) w.$2}..remove(queue.first.$2);
    choices = [queue.first.$2, ...(others.toList()..shuffle()).take(3)]..shuffle();
  }

  void choose(String c) {
    if (picked != null) return;
    final w = queue.first;
    final ok = c == w.$2;
    widget.prefs.setInt('ar_${w.$1}', ok ? score(w) + 1 : 0);
    practised(widget.prefs);
    setState(() {
      picked = c;
      ok ? right++ : wrong++;
    });
  }

  void next() => setState(() {
        final w = queue.removeAt(0);
        if (picked != w.$2) queue.insert(queue.length < 3 ? queue.length : 3, w);
        deal();
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: SafeArea(
            child: queue.isEmpty
                ? Center(child: Text('Round finished!\nCorrect: $right   Wrong: $wrong', textAlign: TextAlign.center, style: const TextStyle(fontSize: 22)))
                : ListView(padding: const EdgeInsets.all(16), children: [
                    Text('${queue.length} left   ✓ $right   ✗ $wrong', textAlign: TextAlign.center),
                    Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text(queue.first.$1, textDirection: TextDirection.rtl, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 56, height: 2.4))),
                    for (final c in choices)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.all(14),
                                  backgroundColor: picked == null
                                      ? null
                                      : c == queue.first.$2
                                          ? Colors.green.withAlpha(90)
                                          : c == picked
                                              ? Colors.red.withAlpha(90)
                                              : null),
                              onPressed: () => choose(c),
                              child: Text(c, style: const TextStyle(fontSize: 18)))),
                    if (picked != null) ...[
                      Text(picked == queue.first.$2 ? 'Correct!' : 'Wrong. It is "${queue.first.$2}".', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
                      const SizedBox(height: 10),
                      FilledButton(onPressed: next, child: const Text('Next')),
                    ],
                  ])),
      );
}

class ContextPage extends StatelessWidget {
  const ContextPage({super.key, required this.prefs});
  final SharedPreferences prefs;

  Future<void> open(BuildContext context, int s) async {
    try {
      final j = await cached('wbw_$s', 'https://api.quran.com/api/v4/verses/by_chapter/$s?words=true&word_fields=text_uthmani&per_page=50');
      final seen = <String>{};
      final list = [
        for (final v in j['verses'])
          for (final w in v['words'])
            if (w['char_type_name'] == 'word' && seen.add('${w['text_uthmani']}')) ('${w['text_uthmani']}', '${w['translation']['text']}')
      ];
      if (context.mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => Cards(prefs: prefs, words: list, title: 'Surah $s')));
    } catch (_) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not load this surah. Please try again later.')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Words in context')),
        body: ListView(children: [
          for (final s in const [(1, 'Al-Faatiha'), (103, "Al-'Asr"), (108, 'Al-Kawthar'), (109, 'Al-Kaafiroon'), (110, 'An-Nasr'), (112, 'Al-Ikhlaas'), (113, 'Al-Falaq'), (114, 'An-Naas')])
            ListTile(title: Text(s.$2), onTap: () => open(context, s.$1)),
          const Padding(padding: EdgeInsets.all(12), child: Text('Word meanings: Quran.com', style: TextStyle(fontSize: 12))),
        ]),
      );
}

class JoinPage extends StatelessWidget {
  const JoinPage({super.key});
  @override
  Widget build(BuildContext context) {
    const big = TextStyle(fontFamily: 'AmiriQuran', fontSize: 28, height: 2);
    return Scaffold(
      appBar: AppBar(title: const Text('Join letters')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        const Text('Arabic is read from right to left. Most letters change shape to hold hands with their neighbours. Six never join to the letter after them: ا د ذ ر ز و'),
        const SizedBox(height: 8),
        for (final l in pairs(letters))
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(textDirection: TextDirection.rtl, mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                    for (final (label, shape) in [
                      ('Alone', l.$1),
                      ('Start', 'ادذرزو'.contains(l.$1) ? l.$1 : '${l.$1}ـ'),
                      ('Middle', 'ادذرزو'.contains(l.$1) ? 'ـ${l.$1}' : 'ـ${l.$1}ـ'),
                      ('End', 'ـ${l.$1}'),
                    ])
                      Column(children: [Text(shape, textDirection: TextDirection.rtl, style: big), Text(label, style: const TextStyle(fontSize: 11))]),
                  ]))),
      ]),
    );
  }
}

// Letters in reading order, how to say the word, and its meaning. Easiest first.
const builds = [
  ('مِ نْ', 'min', 'from'), ('قُ لْ', 'qul', 'say'), ('هُ وَ', 'huwa', 'he'), ('رَ بِّ', 'rabbi', 'Lord'),
  ('أَ حَ دٌ', 'ahadun', 'one'), ('كَ تَ بَ', 'kataba', 'he wrote'), ('خَ لَ قَ', 'khalaqa', 'he created'), ('نُ و رٌ', 'nurun', 'light'),
  ('عَ بْ دٌ', 'abdun', 'servant'), ('قَ لْ بٌ', 'qalbun', 'heart'), ('يَ وْ مِ', 'yawmi', 'day'), ('حَ مْ دُ', 'hamdu', 'praise'),
  ('مَ لِ كِ', 'maliki', 'king / master'), ('نَ ا سِ', 'naasi', 'people'), ('فَ لَ قِ', 'falaqi', 'daybreak'), ('صَ مَ دُ', 'samadu', 'the eternal refuge'),
];

class BuildGame extends StatefulWidget {
  const BuildGame({super.key, required this.prefs});
  final SharedPreferences prefs;
  @override
  State<BuildGame> createState() => _BuildState();
}

class _BuildState extends State<BuildGame> {
  late int level = (widget.prefs.getInt('ar_level') ?? 0) % builds.length;
  late List<String> parts, tiles;
  final picked = <String>[];
  String hint = 'Tap the letters in reading order.';

  @override
  void initState() {
    super.initState();
    start();
  }

  void start() {
    parts = builds[level].$1.split(' ');
    tiles = [...parts]..shuffle();
    picked.clear();
    hint = 'Tap the letters in reading order.';
  }

  void tap(int i) => setState(() {
        if (tiles[i] != parts[picked.length]) {
          hint = 'Not that one. Listen to it in your head: ${builds[level].$2}';
          return;
        }
        picked.add(tiles.removeAt(i));
        hint = 'Good!';
        if (tiles.isEmpty) widget.prefs.setInt('ar_points', (widget.prefs.getInt('ar_points') ?? 0) + 10);
      });

  @override
  Widget build(BuildContext context) {
    const big = TextStyle(fontFamily: 'AmiriQuran', fontSize: 48, height: 2);
    final (_, say, meaning) = builds[level];
    return Scaffold(
      appBar: AppBar(title: Text('Word ${level + 1} of ${builds.length}')),
      body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            LinearProgressIndicator(value: level / builds.length),
            const SizedBox(height: 16),
            Text('Build: "$say"', textAlign: TextAlign.center, style: const TextStyle(fontSize: 22)),
            Container(height: 140, alignment: Alignment.center, child: Text(picked.isEmpty ? '…' : picked.join(), textDirection: TextDirection.rtl, style: big)),
            Wrap(textDirection: TextDirection.rtl, alignment: WrapAlignment.center, spacing: 12, children: [
              for (var i = 0; i < tiles.length; i++) OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(90, 120), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                    onPressed: () => tap(i),
                    child: Text(tiles[i], textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 36, height: 2.4))),
            ]),
            const SizedBox(height: 16),
            Text(tiles.isEmpty ? 'It means: $meaning' : hint, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
            if (tiles.isEmpty)
              FilledButton(
                  onPressed: () => setState(() {
                        level = (level + 1) % builds.length;
                        widget.prefs.setInt('ar_level', level);
                        start();
                      }),
                  child: const Text('Next word')),
          ])),
    );
  }
}
