part of '../../main.dart';

extension ToolsPage on _HomeState {
  Widget toolsPage(BuildContext context) {
    final name = names.length == 114 ? names[surah - 1] : 'Surah $surah';
    return Scaffold(
      appBar: AppBar(title: const Text('Practice tools')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
      Card(
          child: ListTile(
              leading: const Icon(Icons.repeat),
              title: const Text('Repeat a range of ayahs'),
              subtitle: Text(name),
              onTap: ayahs.isEmpty ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => RangeRepeat(name: name, ayahs: ayahs))))),
      Card(
          child: ListTile(
              leading: const Icon(Icons.bar_chart),
              title: const Text('My progress and backup'),
              onTap: prefs == null
                  ? null
                  : () async {
                      await Navigator.push(context, MaterialPageRoute(builder: (_) => Progress(prefs: prefs!, names: names)));
                      setState(() => progress = jsonDecode(prefs!.getString('progress') ?? '{}'));
                    })),
      Download(key: ValueKey('$surah:${ayahs.length}'), name: name, ayahs: ayahs),
      Card(
          child: ListTile(
              leading: const Icon(Icons.quiz),
              title: const Text('Meaning quiz'),
              subtitle: Text(name),
              onTap: ayahs.isEmpty ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => Quiz(name: name, ayahs: ayahs))))),
      const Padding(padding: EdgeInsets.all(8), child: Text('Short surahs')),
      Wrap(spacing: 8, children: [
        for (final n in [1, 103, 108, 110, 112, 113, 114])
          ActionChip(label: Text(names.length == 114 ? names[n - 1] : 'Surah $n'), onPressed: () {
            Navigator.pop(context);
            openAt(n, 0);
          })
      ]),
      ]),
    );
  }
}
