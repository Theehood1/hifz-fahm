import 'package:flutter/material.dart';

const _lessons = <(String, String, List<(String, String)>)>[
  ('Letter forms', 'Arabic is written from right to left. Letters can change shape according to their position in a word.', [('ب', 'بـ  ـبـ  ـب · ba'), ('ع', 'عـ  ـعـ  ـع · ayn'), ('م', 'مـ  ـمـ  ـم · mim'), ('ن', 'نـ  ـنـ  ـن · nun')]),
  ('Fatha, Kasra and Damma', 'Short vowel marks are written above or below a consonant.', [('بَ', 'Ba — fatha (َ), short a'), ('بِ', 'Bi — kasra (ِ), short i'), ('بُ', 'Bu — damma (ُ), short u'), ('تَ تِ تُ', 'Ta, ti, tu'), ('مَ مِ مُ', 'Ma, mi, mu')]),
  ('Long vowels', 'Long vowels hold the sound longer than a short vowel.', [('بَا', 'Baa — fatha followed by alif'), ('بِي', 'Bii — kasra followed by yaa'), ('بُو', 'Buu — damma followed by waaw'), ('قَالَ', 'Qāla — he said'), ('نُور', 'Nuur — light')]),
  ('Sukoon', 'Sukoon (ْ) means a consonant has no vowel of its own.', [('بْ', 'A consonant without a short vowel'), ('مِنْ', 'Min — from'), ('قُلْ', 'Qul — say'), ('هَلْ', 'Hal — is / does?')]),
  ('Shadda', 'Shadda (ّ) means the consonant is doubled or held.', [('بّ', 'A doubled b sound'), ('رَبِّ', 'Rabbi — my Lord'), ('إِنَّ', 'Inna — indeed'), ('ثُمَّ', 'Thumma — then')]),
  ('Tanween', 'Tanween is a double vowel at the end of a word and often adds an n sound.', [('بً', 'Fathatan — an'), ('بٍ', 'Kasratan — in'), ('بٌ', 'Dammatan — un'), ('كِتَابٌ', 'Kitaabun — a book')]),
  ('Hamza and Alif', 'Hamza (ء) represents a glottal stop. Alif (ا) can carry hamza or represent a long vowel.', [('أَ', 'Hamza above alif'), ('إِ', 'Hamza below alif'), ('ؤ', 'Hamza on waaw'), ('ئ', 'Hamza on yaa'), ('ء', 'Hamza on its own')]),
  ('Sun and moon letters', 'With moon letters the l in ال is pronounced. With sun letters it assimilates into the next letter.', [('الشَّمْس', 'Ash-shams — the sun'), ('النَّاس', 'An-naas — the people'), ('الْقَمَر', 'Al-qamar — the moon'), ('الْكِتَاب', 'Al-kitaab — the book')]),
  ('Simple sentences', 'Arabic sentences can begin with a noun or a verb. Learn each word before translating the sentence.', [('هَذَا بَيْتٌ', 'This is a house'), ('أَنَا طَالِبٌ', 'I am a student (male speaker)'), ('هِيَ مُعَلِّمَةٌ', 'She is a teacher'), ('الْبَيْتُ كَبِيرٌ', 'The house is big'), ('ذَهَبَ أَحْمَدُ', 'Ahmad went')]),
  ('Read a short passage', 'Read slowly. Identify familiar words, then work out the sentence meaning.', [('هَذَا أَحْمَدُ', 'This is Ahmad'), ('أَحْمَدُ طَالِبٌ', 'Ahmad is a student'), ('يَذْهَبُ إِلَى الْمَدْرَسَةِ', 'He goes to school'), ('يَقْرَأُ كِتَابًا', 'He reads a book')]),
];

class ArabicFoundationsPage extends StatelessWidget {
  const ArabicFoundationsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Arabic Foundations')),
    body: ListView(padding: const EdgeInsets.all(12), children: [
      const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('A step-by-step beginner course. Study the examples, read them aloud, and practise from right to left.'))),
      for (var i = 0; i < _lessons.length; i++) Card(child: ListTile(
        leading: CircleAvatar(child: Text('${i + 1}')),
        title: Text(_lessons[i].$1), subtitle: Text(_lessons[i].$2, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _ArabicLessonPage(index: i))),
      )),
    ]),
  );
}

class _ArabicLessonPage extends StatefulWidget {
  const _ArabicLessonPage({required this.index});
  final int index;
  @override
  State<_ArabicLessonPage> createState() => _ArabicLessonState();
}
class _ArabicLessonState extends State<_ArabicLessonPage> {
  String? picked;
  int asked = 0;
  List<String> choices = [];

  void deal() {
    final all = [for (final e in _lessons[widget.index].$3) e.$1];
    final right = all[asked];
    choices = [right, ...(all.where((c) => c != right).toList()..shuffle()).take(2)]..shuffle();
    picked = null;
  }

  @override
  void initState() {
    super.initState();
    deal();
  }

  @override
  Widget build(BuildContext context) {
    final lesson = _lessons[widget.index];
    final right = lesson.$3[asked].$1;
    return Scaffold(appBar: AppBar(title: Text(lesson.$1)), body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
      Text(lesson.$2, style: Theme.of(context).textTheme.bodyLarge),
      const SizedBox(height: 12),
      for (final item in lesson.$3) Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
        Text(item.$1, textDirection: TextDirection.rtl, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 38, height: 2)),
        Text(item.$2, textAlign: TextAlign.center),
      ]))),
      const Divider(height: 32),
      Text('Which one is: ${lesson.$3[asked].$2}', style: Theme.of(context).textTheme.titleMedium),
      for (final c in choices)
        Card(
            color: picked == null ? null : c == right ? Colors.green.withAlpha(90) : c == picked ? Colors.red.withAlpha(90) : null,
            child: ListTile(
                title: Text(c, textDirection: TextDirection.rtl, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 28, height: 2)),
                onTap: () {
                  if (picked == null) setState(() => picked = c);
                })),
      if (picked != null)
        FilledButton(
            onPressed: () => setState(() {
                  asked = (asked + 1) % lesson.$3.length;
                  deal();
                }),
            child: const Text('Next question')),
    ])));
  }
}

class ArabicSkillsGuidePage extends StatelessWidget {
  const ArabicSkillsGuidePage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Speaking, Listening & Reading')), body: ListView(padding: const EdgeInsets.all(16), children: const [
    _SkillCard(title: 'Speaking', points: ['Listen to a pronunciation model, repeat it and record yourself.', 'Practise greetings, introductions, directions, shopping and ordering food.', 'Learn male and female forms when addressing people.']),
    _SkillCard(title: 'Listening', points: ['Progress from letter sounds to words, phrases, sentences and conversations.', 'Listen without text first, then reveal the transcript and meaning.', 'Use slow playback before normal speed.']),
    _SkillCard(title: 'Reading comprehension', points: ['Start with fully vowelled graded passages.', 'Answer who, what, where, when and why questions.', 'Gradually remove transliteration and some vowel marks.']),
    _SkillCard(title: 'Writing', points: ['Trace, copy independently, then write from memory.', 'Practise isolated, initial, medial and final forms.', 'Copy words, take dictation and write original sentences.', 'The existing drawing canvas cannot reliably grade handwriting; automatic grading requires handwriting recognition.']),
    _SkillCard(title: 'Suggested learning order', points: ['Letters and short vowels first.', 'Then connected forms, long vowels, sukoon, shadda and tanween.', 'Then words, sentences, paragraphs and stories.', 'Study grammar and vocabulary alongside reading.']),
  ]));
}

class _SkillCard extends StatelessWidget {
  const _SkillCard({required this.title, required this.points});
  final String title;
  final List<String> points;
  @override
  Widget build(BuildContext context) => Card(margin: const EdgeInsets.only(bottom: 12), child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(title, style: Theme.of(context).textTheme.titleLarge), const SizedBox(height: 8),
    for (final p in points) Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('•  '), Expanded(child: Text(p))])),
  ])));
}
