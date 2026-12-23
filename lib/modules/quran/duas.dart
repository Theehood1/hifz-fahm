import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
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

const api = 'https://api.islamic.app/v1/dhikr';
const icons = {
  'wak': Icons.wb_sunny, 'sleep': Icons.bedtime, 'morning': Icons.schedule, 'toilet': Icons.wc, 'eat': Icons.restaurant, 'food': Icons.restaurant,
  'fast': Icons.no_meals, 'travel': Icons.flight, 'mosque': Icons.mosque, 'pray': Icons.mosque, 'hajj': Icons.location_on, 'sick': Icons.healing,
  'dead': Icons.local_florist, 'rain': Icons.water_drop, 'wind': Icons.air, 'home': Icons.home, 'cloth': Icons.checkroom, 'garment': Icons.checkroom,
};
IconData iconFor(String title) {
  for (final e in icons.entries) {
    if (title.toLowerCase().contains(e.key)) return e.value;
  }
  return Icons.volunteer_activism;
}

Map<String, dynamic> duaMap(dynamic d) => {'ar': d['ar']['text'], 'en': d['en']['text'], if (d['transliteration'] != null) 'tr': d['transliteration']['en']};

class DuasPage extends StatefulWidget {
  const DuasPage({super.key});
  @override
  State<DuasPage> createState() => _DuasState();
}

class _DuasState extends State<DuasPage> {
  late final Future<dynamic> list = cached('dhikr_index', api);
  String query = '';

  void open(Widget page) => Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  Widget tile(IconData icon, String title, VoidCallback tap) => InkWell(
      onTap: tap,
      child: Column(children: [
        CircleAvatar(radius: 30, child: Icon(icon, size: 30)),
        const SizedBox(height: 6),
        Text(title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
      ]));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Duas'), actions: [IconButton(tooltip: 'Search inside duas', icon: const Icon(Icons.manage_search), onPressed: () => open(const DuaSearch())), IconButton(tooltip: 'My Duas', icon: const Icon(Icons.favorite), onPressed: () => open(const DuaList(title: 'My Duas')))]),
        body: Column(children: [
          Padding(padding: const EdgeInsets.all(12), child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search dua categories'), onChanged: (v) => setState(() => query = v.toLowerCase()))),
          Expanded(
              child: FutureBuilder<dynamic>(
                  future: list,
                  builder: (_, s) {
                    final all = s.hasData ? (s.data['data']['categories'] as List) : [];
                    return GridView.extent(maxCrossAxisExtent: 130, childAspectRatio: .85, padding: const EdgeInsets.all(8), children: [
                      tile(Icons.menu_book, 'From the Quran', () => open(const QuranDuas())),
                      for (final c in all)
                        if ('${c['en']}'.toLowerCase().contains(query)) tile(iconFor('${c['en']}'), '${c['en']}', () => open(DuaList(title: '${c['en']}', number: '${c['number']}'))),
                      if (!s.hasData) Center(child: Text(s.hasError ? 'Connect to the internet once to load more duas.' : 'Loading…')),
                    ]);
                  })),
        ]),
      );
}

// One category from Hisn al-Muslim, or the saved favourites when number is null.
class DuaList extends StatefulWidget {
  const DuaList({super.key, required this.title, this.number});
  final String title;
  final String? number;
  @override
  State<DuaList> createState() => _DuaListState();
}

class _DuaListState extends State<DuaList> {
  SharedPreferences? prefs;
  List<String> favs = [];
  List<String>? items;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> add() async {
    final boxes = [for (var i = 0; i < 3; i++) TextEditingController()];
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
                title: const Text('Add your own dua'),
                content: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  for (var i = 0; i < 3; i++) TextField(controller: boxes[i], maxLines: null, decoration: InputDecoration(labelText: const ['Arabic', 'Transliteration', 'Meaning'][i])),
                ])),
                actions: [TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save'))]));
    if (ok != true || boxes.every((b) => b.text.trim().isEmpty)) return;
    final d = jsonEncode({'ar': boxes[0].text, 'tr': boxes[1].text, 'en': boxes[2].text});
    setState(() {
      favs.add(d);
      items!.add(d);
    });
    prefs!.setStringList('favs', favs);
  }

  Future<void> load() async {
    try {
      prefs = await SharedPreferences.getInstance();
      favs = prefs!.getStringList('favs') ?? [];
      if (widget.number == null) {
        items = List.of(favs);
      } else {
        final j = await cached('dhikr_${widget.number}', '$api/${widget.number}');
        items = [for (final d in j['data']['duas']) jsonEncode(duaMap(d))];
      }
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        floatingActionButton: widget.number == null && prefs != null ? FloatingActionButton(tooltip: 'Add your own dua', onPressed: add, child: const Icon(Icons.add)) : null,
        body: items == null
            ? Center(child: Text(failed ? 'Connect to the internet once to load this.' : 'Loading…'))
            : ListView(padding: const EdgeInsets.all(12), children: [
                if (items!.isEmpty) const Text('Tap the heart on a dua to save it here.'),
                for (final d in items!)
                  Card(
                      child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Text(jsonDecode(d)['ar'], textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 24, height: 2)),
                            if (jsonDecode(d)['tr'] != null) Text(jsonDecode(d)['tr'], style: const TextStyle(fontStyle: FontStyle.italic)),
                            Text(jsonDecode(d)['en']),
                            Align(
                                alignment: Alignment.centerRight,
                                child: IconButton(
                                    icon: Icon(favs.contains(d) ? Icons.favorite : Icons.favorite_border),
                                    onPressed: () {
                                      setState(() => favs.contains(d) ? favs.remove(d) : favs.add(d));
                                      prefs!.setStringList('favs', favs);
                                    })),
                          ]))),
              ]),
      );
}

class QuranDuas extends StatelessWidget {
  const QuranDuas({super.key});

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

class DuaSearch extends StatefulWidget {
  const DuaSearch({super.key});
  @override
  State<DuaSearch> createState() => _DuaSearchState();
}

class _DuaSearchState extends State<DuaSearch> {
  final all = <Map<String, dynamic>>[];
  String query = '', status = 'Loading all duas…';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final index = (await cached('dhikr_index', api))['data']['categories'] as List;
      for (var i = 0; i < index.length && mounted; i += 6) {
        final got = await Future.wait([for (final c in index.skip(i).take(6)) cached('dhikr_${c['number']}', '$api/${c['number']}')]);
        for (final j in got) {
          for (final d in j['data']['duas']) {
            all.add(duaMap(d));
          }
        }
        if (mounted) setState(() => status = 'Loaded ${i + got.length} of ${index.length} categories');
      }
    } catch (_) {
      if (mounted) setState(() => status = 'Stopped early. Check your internet and open this again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final found = query.length < 3 ? [] : all.where((d) => '${d['en']} ${d['tr']}'.toLowerCase().contains(query) || '${d['ar']}'.contains(query)).take(40).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Search duas')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Type at least 3 letters'), onChanged: (v) => setState(() => query = v.toLowerCase())),
        Text(status),
        for (final d in found)
          Card(child: ListTile(title: Text('${d['ar']}', textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 22, height: 2)), subtitle: Text('${d['en']}'))),
      ]),
    );
  }
}
