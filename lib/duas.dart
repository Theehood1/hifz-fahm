import 'package:flutter/material.dart';
import 'reader.dart';

// Duas taken from the Quran only; the text is fetched by ayah reference.
const duas = {
  'Good in both worlds': ['2:201'],
  'Guidance': ['1:6', '3:8'],
  'Forgiveness': ['7:23', '23:118'],
  'Parents': ['17:24', '14:41'],
  'Family and children': ['25:74', '3:38'],
  'Knowledge and ease': ['20:114', '20:25', '20:26', '20:27', '20:28'],
  'Distress': ['21:87', '2:286'],
  'Sickness': ['21:83'],
  'Travel': ['43:13', '43:14', '23:29'],
};

class DuasPage extends StatelessWidget {
  const DuasPage({super.key});

  Widget ayah(String ref) => FutureBuilder<dynamic>(
      future: cached('dua_${ref.replaceAll(':', '_')}', 'https://api.alquran.cloud/v1/ayah/$ref/editions/quran-uthmani,en.sahih'),
      builder: (_, s) => Padding(
            padding: const EdgeInsets.all(12),
            child: s.hasData
                ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(s.data['data'][0]['text'], textDirection: TextDirection.rtl, style: const TextStyle(fontSize: 26, height: 2)),
                    Text('${s.data['data'][1]['text']} ($ref)'),
                  ])
                : Text(s.hasError ? 'Connect to the internet to load $ref.' : 'Loading…'),
          ));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Duas from the Quran')),
        body: ListView(children: [
          for (final d in duas.entries) ExpansionTile(title: Text(d.key), children: [for (final ref in d.value) ayah(ref)]),
        ]),
      );
}
