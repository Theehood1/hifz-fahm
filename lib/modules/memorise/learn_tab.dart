part of '../../main.dart';

extension LearnTab on _HomeState {
  Widget learnTab(List<String> words, int head) {
    return ListView(padding: const EdgeInsets.all(16), children: [
        DropdownButton<int>(
            isExpanded: true,
            value: surah,
            items: [for (var n = 1; n <= 114; n++) DropdownMenuItem(value: n, child: Text(names.length == 114 ? '$n. ${names[n - 1]}' : 'Surah $n'))],
            onChanged: prefs == null ? null : (n) => load(n!)),
        if (message.isNotEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(message)),
        if (ayahs.isEmpty && prefs != null) TextButton(onPressed: () => load(surah), child: const Text('Retry')),
        if (ayahs.isNotEmpty) ...[
          Row(children: [
            const Text('Ayah '),
            DropdownButton<int>(value: i, items: [for (var k = 0; k < ayahs.length; k++) DropdownMenuItem(value: k, child: Text('${k + 1}'))], onChanged: (k) => move(k!)),
            Text(' of ${ayahs.length}'),
          ]),
          if (head > 0)
            Text(words.take(head).join(' '), textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'AmiriQuran', fontSize: size * .8, color: Theme.of(context).colorScheme.primary)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Wrap(textDirection: TextDirection.rtl, alignment: WrapAlignment.center, spacing: 8, children: [
              for (var w = head; w < words.length; w++)
                GestureDetector(
                    onTap: () => setState(() => hidden.contains(w) ? hidden.remove(w) : hidden.add(w)),
                    child: Text(hidden.contains(w) ? 'ـــــ' : words[w], textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'AmiriQuran', fontSize: size, height: 2.2)))
            ]),
          ),
          if ((prefs!.getBool('showTr') ?? false) && i < translit.length)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(translit[i], style: const TextStyle(fontStyle: FontStyle.italic))),
          if (prefs!.getBool('showEn') ?? true) Text(ayahs[i]['en']),
          if ((prefs!.getBool('showSw') ?? false) && i < swahili.length)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(swahili[i])),
          Words(key: ValueKey('w$surah:$i'), surah: surah, ayah: i),
          ExpansionTile(
            key: ValueKey('$surah:$i'),
            title: const Text('Tafsir: Al-Mukhtasar'),
            childrenPadding: const EdgeInsets.all(8),
            children: [Text(tafsir[i + 1] ?? 'Not available. Check your internet and choose the surah again.')],
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: FilledButton(onPressed: listen, child: Text(left > 0 ? 'Stop' : 'Listen'))),
            const SizedBox(width: 12),
            DropdownButton<int>(value: reps, items: [for (final n in [1, 3, 5, 10]) DropdownMenuItem(value: n, child: Text(n == 1 ? '1 time' : '$n times'))], onChanged: (n) {
              prefs!.setInt('reps', n!);
              setState(() => reps = n);
            }),
          ]),
          SwitchListTile(
              title: const Text('Auto next'),
              subtitle: const Text('After listening, continue to the next ayah and surah'),
              value: prefs!.getBool('auto') ?? false,
              onChanged: (v) => setState(() => prefs!.setBool('auto', v))),
          Wrap(spacing: 8, children: [
            OutlinedButton(
                onPressed: () => setState(() {
                      final open = [for (var w = head; w < words.length; w++) if (!hidden.contains(w)) w]..shuffle();
                      hidden.addAll(open.take((open.length / 2).ceil()));
                    }),
                child: const Text('Hide more words')),
            OutlinedButton(onPressed: () => setState(() => hidden = {}), child: const Text('Show all')),
            OutlinedButton(onPressed: record, child: Text(recording ? 'Stop recording' : 'Record me')),
            if (take != null) OutlinedButton(onPressed: playTake, child: const Text('Play my recitation')),
          ]),
          FilledButton.icon(
              icon: const Icon(Icons.mic),
              label: const Text('Recite whole surah'),
              onPressed: () async {
                await quiet();
                if (!context.mounted) return;
                await Navigator.push(context, MaterialPageRoute(builder: (_) => Recite(surah: surah, name: names.length == 114 ? names[surah - 1] : 'Surah $surah', ayahs: ayahs)));
                setState(() {});
              }),
          const Padding(padding: EdgeInsets.only(top: 16), child: Text('Recite from memory, then rate yourself:')),
          Wrap(spacing: 8, children: [for (final r in ['Easy', 'Shaky', 'Forgot']) FilledButton.tonal(onPressed: () => rate(r), child: Text(r))]),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            TextButton(onPressed: i > 0 ? () => move(i - 1) : null, child: const Text('Previous ayah')),
            TextButton(onPressed: i < ayahs.length - 1 ? () => move(i + 1) : null, child: const Text('Next ayah')),
          ]),
        ],
        const Text('Text, translation (Sahih International) and audio: AlQuran Cloud. Version $version', style: TextStyle(fontSize: 12)),
      ]);
  }
}
