part of '../../main.dart';

extension SettingsTab on _HomeState {
  Widget settingsTab() {
    if (prefs == null) return const Center(child: CircularProgressIndicator());
    final goal = prefs!.getInt('goal') ?? 5;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Arabic text size: ${size.round()}'),
      Slider(value: size, min: 24, max: 48, divisions: 12, onChanged: (v) => setState(() => prefs!.setDouble('size', v))),
      Text('Daily goal: $goal ratings'),
      Slider(value: goal.toDouble(), min: 1, max: 20, divisions: 19, onChanged: (v) => setState(() => prefs!.setInt('goal', v.round()))),
      SwitchListTile(title: const Text('Show translation'), value: prefs!.getBool('showEn') ?? true, onChanged: (v) => setState(() => prefs!.setBool('showEn', v))),
      SwitchListTile(
          title: const Text('Show transliteration'),
          subtitle: const Text('A reading aid. Follow the audio for correct sounds.'),
          value: prefs!.getBool('showTr') ?? false,
          onChanged: (v) => setState(() => prefs!.setBool('showTr', v))),
      SwitchListTile(title: const Text('Swahili translation (Al-Barwani)'), value: prefs!.getBool('showSw') ?? false, onChanged: (v) => setState(() => prefs!.setBool('showSw', v))),
      SwitchListTile(
          title: const Text('Daily reminder'),
          subtitle: const Text('About every 24 hours from when you switch it on'),
          value: prefs!.getBool('remind') ?? false,
          onChanged: (v) async {
            final ok = await setReminder(v);
            if (ok) await prefs!.setBool('remind', v);
            if (!context.mounted) return;
            setState(() {});
            if (!ok) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Allow notifications in your phone settings.')));
          }),
      const Text('Theme'),
      SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(value: ThemeMode.system, label: Text('Phone')),
            ButtonSegment(value: ThemeMode.light, label: Text('Light')),
            ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
          ],
          selected: {themeMode.value},
          onSelectionChanged: (v) => setState(() {
                themeMode.value = v.first;
                prefs!.setInt('theme', v.first.index);
              })),
      const SizedBox(height: 24),
      OutlinedButton(
          onPressed: () async {
            final yes = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(title: const Text('Reset all progress?'), actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                      TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Reset')),
                    ]));
            if (yes != true) return;
            for (final k in ['progress', 'streak', 'day', 'today']) {
              await prefs!.remove(k);
            }
            setState(() => progress = {});
          },
          child: const Text('Reset progress')),
      const Text('Version $version'),
    ]);
  }

}
