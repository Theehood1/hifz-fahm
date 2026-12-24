import 'package:flutter/material.dart';
import '../quran/reader.dart';

const ar = TextStyle(fontFamily: 'AmiriQuran', fontSize: 28, height: 2);
Widget line(String arabic, String meaning) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(arabic, textDirection: TextDirection.rtl, textAlign: TextAlign.center, style: ar),
      Text(meaning, textAlign: TextAlign.center),
    ]));

const roots = {
  'ك ت ب  (writing)': [('كَتَبَ', 'he wrote'), ('كِتَاب', 'book'), ('مَكْتُوب', 'written')],
  'ع ل م  (knowing)': [('عَلِمَ', 'he knew'), ('عِلْم', 'knowledge'), ('عَلِيم', 'all-knowing')],
  'خ ل ق  (creating)': [('خَلَقَ', 'he created'), ('خَلْق', 'creation'), ('خَالِق', 'creator')],
  'ع ب د  (worship)': [('عَبَدَ', 'he worshipped'), ('عَبْد', 'servant'), ('عِبَادَة', 'worship')],
  'ر ح م  (mercy)': [('رَحْمَة', 'mercy'), ('رَحْمَٰن', 'entirely merciful'), ('رَحِيم', 'especially merciful')],
  'Attached in front': [('وَ', 'and'), ('فَ', 'so / then'), ('بِ', 'with / by'), ('لِ', 'for'), ('كَ', 'like'), ('ٱلْ', 'the')],
  'Attached at the end': [('ـهُ', 'him / his'), ('ـهُمْ', 'them / their'), ('ـكَ', 'you / your'), ('ـِي', 'my'), ('ـنَا', 'us / our')],
};

// Title, explanation, examples, question, choices, correct choice.
const grammar = [
  ('Three kinds of words', 'Every Arabic word is a noun, a verb or a particle.', [('كِتَاب', 'book (noun)'), ('قَالَ', 'he said (verb)'), ('فِي', 'in (particle)')], 'What is مِنْ (from)?', ['Noun', 'Verb', 'Particle'], 2),
  ('Past, present, command', 'The same root changes shape to show when.', [('كَتَبَ', 'he wrote'), ('يَكْتُبُ', 'he writes'), ('ٱكْتُبْ', 'write!')], 'What is قُلْ?', ['Past', 'Present', 'Command'], 2),
  ('Who did it?', 'The doer usually ends in damma and the one acted on in fatha.', [('وَقَتَلَ دَاوُۥدُ جَالُوتَ', 'and David killed Goliath (2:251)')], 'Who did the action?', ['David', 'Goliath'], 0),
  ('After a preposition', 'A noun after words like فِي, مِنْ or عَلَىٰ usually ends in kasra.', [('فِي ٱلْأَرْضِ', 'in the earth')], 'Which is right after مِنْ?', ['ٱلنَّاسُ', 'ٱلنَّاسِ'], 1),
  ('Personal pronouns', 'Pronouns replace names. Arabic pronouns change according to person, number and gender.', [('أَنَا', 'I'), ('نَحْنُ', 'we'), ('هُوَ', 'he'), ('هِيَ', 'she'), ('أَنْتَ', 'you (masculine)'), ('أَنْتِ', 'you (feminine)')], 'Which means “she”?', ['هُوَ', 'هِيَ'], 1),
  ('Masculine and feminine', 'Many feminine nouns end in ة, though this is a useful pattern rather than a rule without exceptions.', [('مُعَلِّم', 'male teacher'), ('مُعَلِّمَة', 'female teacher'), ('طَالِب', 'male student'), ('طَالِبَة', 'female student')], 'Which is “female student”?', ['طَالِب', 'طَالِبَة'], 1),
  ('Singular, dual and plural', 'Arabic has a special dual form for two, as well as singular and plural forms.', [('كِتَاب', 'one book'), ('كِتَابَانِ', 'two books'), ('كُتُب', 'books')], 'Which means “two books”?', ['كِتَاب', 'كِتَابَانِ', 'كُتُب'], 1),
  ('Demonstratives', 'Demonstratives point to people or things. هذا is commonly used for a masculine singular noun and هذه for feminine singular.', [('هَذَا', 'this (masculine)'), ('هَذِهِ', 'this (feminine)'), ('ذَلِكَ', 'that (masculine)'), ('تِلْكَ', 'that (feminine)')], 'Which means “this” for a feminine noun?', ['هَذَا', 'هَذِهِ'], 1),
  ('Adjectives', 'An adjective describes a noun and commonly agrees with it in gender and definiteness.', [('بَيْتٌ كَبِيرٌ', 'a big house'), ('مَدْرَسَةٌ كَبِيرَةٌ', 'a big school')], 'What does كَبِيرٌ mean?', ['small', 'big', 'near'], 1),
  ('Nominal and verbal sentences', 'A nominal sentence often begins with a noun or pronoun. A verbal sentence begins with a verb.', [('الْبَيْتُ كَبِيرٌ', 'The house is big (nominal)'), ('ذَهَبَ الطَّالِبُ', 'The student went (verbal)')], 'Which begins with a verb?', ['الْبَيْتُ كَبِيرٌ', 'ذَهَبَ الطَّالِبُ'], 1),
  ('Questions and negation', 'Question words ask for information. لا and ما can be used for negation in different constructions.', [('مَنْ', 'who'), ('مَاذَا', 'what'), ('أَيْنَ', 'where'), ('لَا', 'no / not'), ('لِمَاذَا', 'why')], 'Which means “where”?', ['مَنْ', 'أَيْنَ', 'مَاذَا'], 1),
];

class RootsPage extends StatelessWidget {
  const RootsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('How words are built')),
        body: ListView(padding: const EdgeInsets.only(bottom: 80), children: [
          const Padding(padding: EdgeInsets.all(16), child: Text('Most words grow from three root letters. Learn the root and you can guess its family.')),
          for (final r in roots.entries) ExpansionTile(title: Text(r.key), children: [for (final w in r.value) line(w.$1, w.$2)]),
        ]),
      );
}

class GrammarPage extends StatefulWidget {
  const GrammarPage({super.key});
  @override
  State<GrammarPage> createState() => _GrammarState();
}

class _GrammarState extends State<GrammarPage> {
  final picked = <int, int>{};

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Grammar')),
        body: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 80), children: [
          for (final (i, (title, about, examples, question, choices, right)) in grammar.indexed)
            Card(
                child: ExpansionTile(title: Text(title), childrenPadding: const EdgeInsets.all(12), children: [
              Text(about),
              for (final e in examples) line(e.$1, e.$2),
              Text(question, style: const TextStyle(fontWeight: FontWeight.bold)),
              Wrap(spacing: 8, children: [
                for (var c = 0; c < choices.length; c++) ChoiceChip(label: Text(choices[c]), selected: picked[i] == c, onSelected: (_) => setState(() => picked[i] = c)),
              ]),
              if (picked[i] != null) Text(picked[i] == right ? 'Correct!' : 'Not yet. Look at the examples again.'),
            ])),
        ]),
      );
}

class UnderstandPage extends StatelessWidget {
  const UnderstandPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Understand')),
        body: ListView(children: [
          for (final s in const [(1, 'Al-Faatiha'), (112, 'Al-Ikhlaas'), (113, 'Al-Falaq'), (114, 'An-Naas'), (103, "Al-'Asr"), (108, 'Al-Kawthar')])
            ListTile(title: Text(s.$2), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AyahGuess(surah: s.$1, name: s.$2)))),
        ]),
      );
}

class AyahGuess extends StatefulWidget {
  const AyahGuess({super.key, required this.surah, required this.name});
  final int surah;
  final String name;
  @override
  State<AyahGuess> createState() => _GuessState();
}

class _GuessState extends State<AyahGuess> {
  late final Future<dynamic> data = cached('guess_${widget.surah}', 'https://api.alquran.cloud/v1/surah/${widget.surah}/editions/quran-uthmani,en.sahih');
  int at = 0;
  String? picked;
  List<String> choices = [];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.name)),
        body: FutureBuilder<dynamic>(
            future: data,
            builder: (_, s) {
              if (!s.hasData) return Center(child: Text(s.hasError ? 'Connect to the internet to load this surah.' : 'Loading…'));
              final arabic = s.data['data'][0]['ayahs'] as List;
              final meanings = [for (final m in s.data['data'][1]['ayahs']) '${m['text']}'];
              final right = meanings[at];
              if (choices.isEmpty) choices = [right, ...(meanings.toSet().toList()..remove(right)..shuffle()).take(3)]..shuffle();
              return SafeArea(
                  child: ListView(padding: const EdgeInsets.all(16), children: [
                Text('Ayah ${at + 1} of ${arabic.length}: what does it mean?'),
                Text(arabic[at]['text'], textDirection: TextDirection.rtl, textAlign: TextAlign.center, style: ar),
                const SizedBox(height: 16),
                for (final c in choices)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.all(14),
                              backgroundColor: picked == null
                                  ? null
                                  : c == right
                                      ? Colors.green.withAlpha(90)
                                      : c == picked
                                          ? Colors.red.withAlpha(90)
                                          : null),
                          onPressed: () {
                            if (picked == null) setState(() => picked = c);
                          },
                          child: Text(c, textAlign: TextAlign.center))),
                if (picked != null) ...[
                  Text(picked == right ? 'Correct!' : 'Wrong. The right meaning is in green.', textAlign: TextAlign.center),
                  const SizedBox(height: 10),
                  FilledButton(
                      onPressed: () => setState(() {
                            at = (at + 1) % arabic.length;
                            picked = null;
                            choices = [];
                          }),
                      child: const Text('Next ayah')),
                ],
              ]));
            }),
      );
}
