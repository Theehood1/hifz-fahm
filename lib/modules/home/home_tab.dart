part of '../../main.dart';

extension HomeTab on _HomeState {
  Widget homeTab(List<String> due) {
    final last = prefs?.getString('day');
    final streak = last == day(0) || last == day(1) ? prefs?.getInt('streak') ?? 0 : 0;
    final today = last == day(0) ? prefs?.getInt('today') ?? 0 : 0;
    final goal = prefs?.getInt('goal') ?? 5;
    final colors = Theme.of(context).colorScheme;
    final name = names.length == 114 ? names[surah - 1] : 'Surah $surah';
    return ListView(padding: const EdgeInsets.all(16), children: [
      if (update != null)
        FilledButton.tonal(onPressed: () => launchUrl(Uri.parse(update!), mode: LaunchMode.externalApplication), child: const Text('Update available: download')),
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), gradient: const LinearGradient(colors: [green, Color(0xFF0B3D4F)])),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Assalamu alaikum', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Text(today >= goal ? 'Today’s goal is done' : '$today of $goal ratings today', style: const TextStyle(color: Colors.white)),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: min(today / goal, 1.0), minHeight: 8, color: const Color(0xFFE0B44C), backgroundColor: Colors.white24),
        ]),
      ),
      Row(children: [
        stat(Icons.local_fire_department, '$streak', 'day streak'),
        stat(Icons.menu_book, '${progress.length}', 'ayahs practised'),
        stat(Icons.refresh, '${due.length}', 'due'),
      ]),
      Card(
          color: colors.primaryContainer,
          child: ListTile(leading: const Icon(Icons.play_circle), title: const Text('Continue'), subtitle: Text('$name, ayah ${i + 1}'), onTap: () => setState(() => tab = 1))),
      if (due.isNotEmpty)
        Card(
            child: ListTile(
                leading: const Icon(Icons.notifications_active),
                title: const Text('Review what is due'),
                onTap: () {
                  final p = due.first.split(':');
                  openAt(int.parse(p[0]), int.parse(p[1]) - 1);
                })),
      module(Icons.headphones, 'Quran', 'Listen and read along', openQuran),
      module(Icons.school, 'Memorise', 'Repeat, hide words, recite', () => setState(() => tab = 1)),
      module(Icons.translate, 'Learn Arabic', 'Letters and Quran words', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ArabicPage()))),
      module(Icons.volunteer_activism, 'Duas', 'From the Quran', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DuasPage()))),
      module(Icons.construction, 'Practice tools', 'Range, quiz, download, progress', () => Navigator.push(context, MaterialPageRoute(builder: toolsPage))),
      module(Icons.group, 'Classes', 'Teacher and students', () => Navigator.push(context, MaterialPageRoute(builder: (_) => ClassPage(names: names)))),
    ]);
  }

  Widget module(IconData icon, String title, String subtitle, VoidCallback open) =>
      Card(child: ListTile(leading: Icon(icon), title: Text(title), subtitle: Text(subtitle), trailing: const Icon(Icons.chevron_right), onTap: prefs == null ? null : open));

  Future<void> openQuran() async {
    await quiet();
    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => QuranPage(prefs: prefs!, names: names)));
    setState(() {});
  }

}
