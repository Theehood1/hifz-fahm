import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'arabic.dart';

const vocab = {
  'Small words': common,
  'Allah and His names': 'ٱللَّه Allah,رَبّ Lord,إِلَٰه god,ٱلرَّحْمَٰن the-Entirely-Merciful,ٱلرَّحِيم the-Especially-Merciful,ٱلْمَلِك the-King,ٱلْعَلِيم the-All-Knowing,ٱلْحَكِيم the-All-Wise,ٱلْغَفُور the-Forgiving,ٱلْعَزِيز the-Mighty,ٱلسَّمِيع the-All-Hearing,ٱلْبَصِير the-All-Seeing,ٱلْقَدِير the-All-Powerful,ٱلْكَرِيم the-Generous',
  'Faith and worship': 'إِيمَان faith,إِسْلَام submission,صَلَاة prayer,زَكَاة obligatory-charity,صِيَام fasting,حَجّ pilgrimage,دُعَاء supplication,ذِكْر remembrance,تَوْبَة repentance,صَبْر patience,شُكْر gratitude,تَقْوَى God-consciousness,هُدًى guidance,عِبَادَة worship,سُجُود prostration',
  'Hereafter': 'آخِرَة the-Hereafter,دُنْيَا this-world,جَنَّة Paradise,نَار Fire,قِيَامَة Resurrection,حِسَاب reckoning,عَذَاب punishment,أَجْر reward,مَوْت death,حَيَاة life,مِيزَان scale,صِرَاط path',
  'People': 'نَاس people,إِنْسَان human,رَجُل man,ٱمْرَأَة woman,أَب father,أُمّ mother,ٱبْن son,بِنْت daughter,أَخ brother,أُخْت sister,زَوْج spouse,قَوْم nation,نَبِيّ prophet,رَسُول messenger,مَلَك angel,عَبْد servant',
  'Creation': 'سَمَاء sky,أَرْض earth,شَمْس sun,قَمَر moon,نَجْم star,لَيْل night,نَهَار daytime,مَاء water,بَحْر sea,جَبَل mountain,شَجَرَة tree,رِيح wind,مَطَر rain,نَهْر river',
  'Verbs': 'قَالَ he-said,كَانَ he-was,خَلَقَ he-created,عَلِمَ he-knew,عَمِلَ he-did,آمَنَ he-believed,كَفَرَ he-disbelieved,جَاءَ he-came,رَأَىٰ he-saw,سَمِعَ he-heard,أَكَلَ he-ate,شَرِبَ he-drank,دَخَلَ he-entered,خَرَجَ he-went-out,كَتَبَ he-wrote,نَصَرَ he-helped,غَفَرَ he-forgave,رَزَقَ he-provided',
  'Describing words': 'كَبِير big,صَغِير small,كَثِير many,قَلِيل few,حَسَن good,سَيِّئ bad,جَدِيد new,قَرِيب near,بَعِيد far,عَظِيم great,مُبِين clear,أَلِيم painful,صَالِح righteous,مُسْتَقِيم straight',
};

// Everyday Modern Standard Arabic. An underscore joins the words of a phrase.
const talk = {
  'Greetings': 'ٱلسَّلَامُ_عَلَيْكُمْ peace-be-upon-you,وَعَلَيْكُمُ_ٱلسَّلَام and-upon-you-peace,مَرْحَبًا hello,صَبَاحُ_ٱلْخَيْر good-morning,مَسَاءُ_ٱلْخَيْر good-evening,كَيْفَ_حَالُكَ how-are-you-(to-a-man),كَيْفَ_حَالُكِ how-are-you-(to-a-woman),بِخَيْر fine,مَعَ_ٱلسَّلَامَة goodbye',
  'Polite words': 'مِنْ_فَضْلِكَ please,شُكْرًا thank-you,عَفْوًا you-are-welcome,آسِف sorry,نَعَم yes,لَا no,تَفَضَّلْ go-ahead,مَبْرُوك congratulations',
  'Meeting people': 'مَا_ٱسْمُكَ what-is-your-name,ٱسْمِي my-name-is,مِنْ_أَيْنَ_أَنْتَ where-are-you-from,أَنَا_مِنْ_كِينْيَا I-am-from-Kenya,تَشَرَّفْنَا nice-to-meet-you,صَدِيق friend,أُسْرَة family',
  'Questions': 'مَنْ who,مَاذَا what,أَيْنَ where,مَتَىٰ when,لِمَاذَا why,كَيْفَ how,كَمْ how-many,بِكَمْ how-much-does-it-cost',
  'Home and food': 'بَيْت house,غُرْفَة room,بَاب door,سَرِير bed,مَطْبَخ kitchen,خُبْز bread,أَرُزّ rice,لَحْم meat,حَلِيب milk,شَاي tea,فَاكِهَة fruit,أَنَا_جَائِع I-am-hungry',
  'School and town': 'مَدْرَسَة school,مُعَلِّم teacher,طَالِب student,قَلَم pen,دَفْتَر notebook,مَسْجِد mosque,سُوق market,مُسْتَشْفَى hospital,سَيَّارَة car,مَال money',
  'Numbers': 'وَاحِد one,اِثْنَان two,ثَلَاثَة three,أَرْبَعَة four,خَمْسَة five,سِتَّة six,سَبْعَة seven,ثَمَانِيَة eight,تِسْعَة nine,عَشَرَة ten',
  'Time': 'ٱلْيَوْم today,غَدًا tomorrow,أَمْسِ yesterday,ٱلْآن now,صَبَاح morning,مَسَاء evening,أُسْبُوع week,شَهْر month,سَنَة year',
  'Colours': 'أَحْمَر red,أَزْرَق blue,أَخْضَر green,أَصْفَر yellow,أَبْيَض white,أَسْوَد black,بُنِّي brown,وَرْدِيّ pink',
  'Animals': 'قِطّ cat,كَلْب dog,حِصَان horse,بَقَرَة cow,جَمَل camel,طَائِر bird,سَمَكَة fish,أَسَد lion',
  'Body parts': 'رَأْس head,عَيْن eye,أُذُن ear,أَنْف nose,فَم mouth,يَد hand,رِجْل leg,قَلْب heart',
  'Clothing': 'قَمِيص shirt,سِرْوَال trousers,ثَوْب garment,حِذَاء shoe,جَوْرَب sock,قُبَّعَة hat,مِعْطَف coat',
  'Transport and places': 'حَافِلَة bus,قِطَار train,طَائِرَة aeroplane,مَطَار airport,مَحَطَّة station,طَرِيق road,مَدِينَة city,قَرْيَة village',
  'Daily activities': 'أَسْتَيْقِظُ I-wake-up,أَذْهَبُ I-go,أَدْرُسُ I-study,أَعْمَلُ I-work,أَقْرَأُ I-read,أَكْتُبُ I-write,أَنَامُ I-sleep,أَرْجِعُ I-return',
  'Weather and nature': 'طَقْس weather,حَارّ hot,بَارِد cold,مُمْطِر rainy,غَائِم cloudy,شَجَرَة tree,زَهْرَة flower,رَمْل sand',
};

List<(String, String)> deck(String s) => [for (final w in pairs(s)) (w.$1.replaceAll('_', ' '), w.$2.replaceAll('-', ' '))];

class VocabPage extends StatelessWidget {
  const VocabPage({super.key, required this.prefs});
  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Vocabulary')),
        body: SafeArea(
            child: ListView(children: [
          for (final g in const [('Daily conversation', talk), ('Quran words', vocab)]) ...[
            Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text(g.$1, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
            for (final t in g.$2.entries)
              ListTile(
                  title: Text(t.key),
                  subtitle: Text('${deck(t.value).length} words'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TopicPage(prefs: prefs, title: t.key, words: deck(t.value))))),
          ],
        ])),
      );
}

// Study the list first, then take the quiz.
class TopicPage extends StatelessWidget {
  const TopicPage({super.key, required this.prefs, required this.title, required this.words});
  final SharedPreferences prefs;
  final String title;
  final List<(String, String)> words;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
            child: Column(children: [
          Expanded(
              child: ListView(padding: const EdgeInsets.all(12), children: [
            for (final w in words)
              Card(
                  child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(children: [
                        Text(w.$1, textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 32, height: 2.2)),
                        Text(w.$2, style: const TextStyle(fontSize: 16)),
                      ]))),
          ])),
          Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Cards(prefs: prefs, words: words, title: title))), child: const Text('Quiz me'))),
        ])),
      );
}
