import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared/offline.dart';
import 'reader.dart';

class RecitersPage extends StatefulWidget {
  const RecitersPage({super.key, required this.prefs});
  final SharedPreferences prefs;
  @override
  State<RecitersPage> createState() => _RecitersState();
}

class _RecitersState extends State<RecitersPage> {
  bool more = false;
  String query = '';
  late final Future<dynamic> all = cached('mp3_reciters', 'https://mp3quran.net/api/v3/reciters?language=eng');

  // Only complete Hafs recitations, so download and auto next work.
  List<String> found(dynamic data) {
    final out = <String>[];
    for (final r in data['reciters']) {
      for (final m in r['moshaf']) {
        final server = '${m['server']}'.replaceAll(RegExp(r'^https?://|/$'), '');
        if (m['surah_total'] == 114 && '${m['name']}'.contains('Hafs') && !servers.containsValue(server)) {
          out.add('mp3_${r['id']}|${r['name']}|$server');
          break;
        }
      }
    }
    return out;
  }

  Widget tile(String name, bool on, VoidCallback tap) => InkWell(
      onTap: tap,
      child: Column(children: [
        CircleAvatar(radius: 32, backgroundColor: on ? Colors.green : null, child: Text(name.split(' ').take(2).map((w) => w.isEmpty ? '' : w[0]).join(), style: const TextStyle(fontSize: 20))),
        const SizedBox(height: 6),
        Text(name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
      ]));

  Widget grid(List<Widget> tiles) => GridView.extent(maxCrossAxisExtent: 120, childAspectRatio: .8, padding: const EdgeInsets.all(8), children: tiles);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Reciters'), actions: [TextButton(onPressed: () => setState(() => more = !more), child: Text(more ? 'Mine' : 'More'))]),
        body: Column(children: [
          Padding(padding: const EdgeInsets.all(12), child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search reciter'), onChanged: (v) => setState(() => query = v.toLowerCase()))),
          Expanded(
              child: !more
                  ? grid([
                      for (final r in reciters.entries)
                        if (r.value.$1.toLowerCase().contains(query)) tile(r.value.$1, r.key == reciter, () => Navigator.pop(context, r.key))
                    ])
                  : FutureBuilder<dynamic>(
                      future: all,
                      builder: (_, s) => !s.hasData
                          ? Center(child: Text(s.hasError ? 'Connect to the internet to see more reciters.' : 'Loading…'))
                          : grid([
                              for (final saved in found(s.data))
                                if (saved.split('|')[1].toLowerCase().contains(query))
                                  tile(saved.split('|')[1], false, () async {
                                    addReciter(saved);
                                    await widget.prefs.setStringList('extra', [...widget.prefs.getStringList('extra') ?? [], saved]);
                                    if (context.mounted) Navigator.pop(context, saved.split('|')[0]);
                                  })
                            ]))),
        ]),
      );
}
