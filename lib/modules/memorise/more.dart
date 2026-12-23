import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared/offline.dart';

class RangeRepeat extends StatefulWidget {
  const RangeRepeat({super.key, required this.name, required this.ayahs});
  final String name;
  final List<dynamic> ayahs;
  @override
  State<RangeRepeat> createState() => _RangeState();
}

class _RangeState extends State<RangeRepeat> {
  final player = AudioPlayer();
  int from = 0, to = 0, times = 3, now = 0, round = 1;
  double speed = 1;
  bool playing = false;

  @override
  void initState() {
    super.initState();
    to = widget.ayahs.length > 5 ? 4 : widget.ayahs.length - 1;
    player.onPlayerComplete.listen((_) {
      if (!playing) return;
      if (now < to) {
        now++;
      } else if (round < times) {
        round++;
        now = from;
      } else {
        setState(() => playing = false);
        return;
      }
      play();
    });
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  Future<void> play() async {
    setState(() {});
    try {
      await player.play(audioSource(widget.ayahs[now]['au']));
      await player.setPlaybackRate(speed);
    } catch (_) {
      if (mounted) setState(() => playing = false);
    }
  }

  Future<void> toggle() async {
    if (playing) {
      setState(() => playing = false);
      await player.stop();
    } else {
      playing = true;
      now = from;
      round = 1;
      await play();
    }
  }

  Widget pick(String label, int value, void Function(int) set) => Row(children: [
        Text('$label  '),
        DropdownButton<int>(
            value: value,
            items: [for (var k = 0; k < widget.ayahs.length; k++) DropdownMenuItem(value: k, child: Text('Ayah ${k + 1}'))],
            onChanged: playing ? null : (v) => setState(() => set(v!))),
      ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('Repeat ${widget.name}')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          pick('From', from, (v) {
            from = v;
            if (to < v) to = v;
          }),
          pick('To', to, (v) {
            to = v;
            if (from > v) from = v;
          }),
          Text('Repeat the range $times times'),
          Slider(value: times.toDouble(), min: 1, max: 20, divisions: 19, onChanged: playing ? null : (v) => setState(() => times = v.round())),
          Text('Speed $speed×'),
          SegmentedButton<double>(
              segments: const [ButtonSegment(value: 0.75, label: Text('0.75×')), ButtonSegment(value: 1.0, label: Text('1×')), ButtonSegment(value: 1.25, label: Text('1.25×'))],
              selected: {speed},
              onSelectionChanged: (v) {
                setState(() => speed = v.first);
                if (playing) player.setPlaybackRate(speed);
              }),
          const SizedBox(height: 16),
          FilledButton(onPressed: toggle, child: Text(playing ? 'Stop' : 'Play range')),
          if (playing) ...[
            Text('Round $round of $times, ayah ${now + 1}'),
            Text(widget.ayahs[now]['ar'], textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 30, height: 2.2)),
          ],
        ]),
      );
}

class Progress extends StatelessWidget {
  const Progress({super.key, required this.prefs, required this.names});
  final SharedPreferences prefs;
  final List<dynamic> names;

  Future<void> restore(BuildContext context) async {
    final box = TextEditingController();
    final text = await showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('Paste your backup'),
              content: TextField(controller: box, maxLines: 4),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                TextButton(onPressed: () => Navigator.pop(c, box.text), child: const Text('Replace progress')),
              ],
            ));
    if (text == null || !context.mounted) return;
    var result = 'Progress restored.';
    try {
      final m = jsonDecode(text);
      final p = m['progress'] as Map;
      if (!p.values.every((v) => v['stage'] is int && v['due'] is int && v['stage'] >= 0 && v['stage'] < 5)) throw '';
      await prefs.setString('progress', jsonEncode(p));
    } catch (_) {
      result = 'That is not a valid backup.';
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result)));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, dynamic> p = jsonDecode(prefs.getString('progress') ?? '{}');
    final surahs = p.keys.map((k) => int.parse(k.split(':').first)).toSet().toList()..sort();
    return Scaffold(
      appBar: AppBar(title: const Text('My progress')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (surahs.isEmpty) const Text('Rate an ayah to see it here.'),
        for (final n in surahs)
          Builder(builder: (_) {
            final mine = p.entries.where((e) => e.key.startsWith('$n:'));
            final weak = [for (final e in mine) if (e.value['stage'] == 0) e.key.split(':').last];
            return ListTile(
              title: Text(names.length == 114 ? '$n. ${names[n - 1]}' : 'Surah $n'),
              subtitle: Text('${mine.length} practised${weak.isEmpty ? '' : '. New or weak ayahs: ${weak.join(', ')}'}'),
            );
          }),
        const Divider(),
        OutlinedButton(onPressed: () => SharePlus.instance.share(ShareParams(text: jsonEncode({'progress': p}))), child: const Text('Back up progress')),
        OutlinedButton(onPressed: () => restore(context), child: const Text('Restore backup')),
      ]),
    );
  }
}
