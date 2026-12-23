import 'dart:io';
import 'package:just_audio/just_audio.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'offline.dart';

const counts = [7,286,200,176,120,165,206,75,129,109,123,111,43,52,99,128,111,110,98,135,112,78,118,64,77,227,93,88,69,60,34,30,73,54,45,83,182,88,75,85,54,53,89,59,37,35,38,29,18,45,60,49,62,55,78,96,29,22,24,13,14,11,11,18,12,12,30,52,52,44,28,28,20,56,40,31,50,40,46,42,29,19,36,25,22,17,19,26,30,20,15,21,11,8,8,19,5,8,8,11,11,8,3,9,5,4,7,3,6,3,5,4,5,6];

class QuranPage extends StatefulWidget {
  const QuranPage({super.key, required this.prefs, required this.names});
  final SharedPreferences prefs;
  final List<dynamic> names;
  @override
  State<QuranPage> createState() => _QuranState();
}

class _QuranState extends State<QuranPage> {
  final player = AudioPlayer();
  int? surah;
  int ayah = 0, saved = 0;
  bool downloading = false;
  String message = '';

  String link(int n) => 'https://cdn.islamic.network/quran/audio/128/ar.alafasy/$n.mp3';
  String name(int s) => widget.names.length == 114 ? widget.names[s - 1] : 'Surah $s';

  @override
  void initState() {
    super.initState();
    count();
    player.currentIndexStream.listen((k) {
      if (mounted && surah != null && k != null) setState(() => ayah = k);
    });
    player.processingStateStream.distinct().listen((state) {
      if (state != ProcessingState.completed || surah == null) return;
      if (surah! < 114 && (widget.prefs.getBool('autoQuran') ?? true)) {
        surah = surah! + 1;
        play();
      } else {
        stop();
      }
    });
    player.errorStream.listen((_) => fail());
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  void count() {
    saved = 0;
    for (var n = 1; n <= 6236; n++) {
      if (local(chosen(link(n))).existsSync()) saved++;
    }
  }

  // The whole surah is one playlist, so the player prepares the next ayah early.
  Future<void> play() async {
    final s = surah!;
    final before = counts.take(s - 1).fold(0, (a, b) => a + b);
    setState(() {
      ayah = 0;
      message = '';
    });
    try {
      await player.setAudioSources([
        for (var n = before + 1; n <= before + counts[s - 1]; n++)
          local(chosen(link(n))).existsSync() ? AudioSource.file(local(chosen(link(n))).path) : AudioSource.uri(Uri.parse(chosen(link(n))))
      ], initialIndex: 0, initialPosition: Duration.zero);
      if (mounted && surah == s) player.play();
    } on PlayerInterruptedException {
      // Another surah was chosen while this one was loading.
    } catch (_) {
      await fail();
    }
  }

  Future<void> fail() async {
    await stop();
    if (mounted) setState(() => message = 'Could not play. Check your internet or download the audio.');
  }

  Future<void> stop() async {
    await player.stop();
    if (mounted) setState(() => surah = null);
  }

  Future<void> download() async {
    setState(() {
      downloading = true;
      message = '';
    });
    final client = http.Client();
    try {
      for (var n = 1; n <= 6236 && mounted && downloading; n++) {
        final url = chosen(link(n));
        final file = local(url);
        if (file.existsSync()) continue;
        final r = await client.get(Uri.parse(url)).timeout(const Duration(seconds: 60));
        if (r.statusCode != 200) throw '';
        final part = await File('${file.path}.part').writeAsBytes(r.bodyBytes);
        await part.rename(file.path);
        saved++;
        if (mounted) setState(() {});
      }
    } catch (_) {
      message = 'Download stopped. Check internet and storage, then tap Download to continue.';
    }
    client.close();
    if (mounted) setState(() => downloading = false);
  }

  Future<void> delete() async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(title: const Text('Delete this reciter’s audio?'), actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
            ]));
    if (yes != true) return;
    await stop();
    for (var n = 1; n <= 6236; n++) {
      final f = local(chosen(link(n)));
      if (f.existsSync()) f.deleteSync();
    }
    if (mounted) setState(() => saved = 0);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Quran')),
        bottomNavigationBar: surah == null
            ? null
            : SafeArea(child: ListTile(title: Text('${name(surah!)}, ayah ${ayah + 1}'), trailing: IconButton(icon: const Icon(Icons.stop), onPressed: stop))),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(children: [
              DropdownButton<String>(
                  isExpanded: true,
                  value: reciter,
                  items: [for (final r in reciters.entries) DropdownMenuItem(value: r.key, child: Text(r.value.$1))],
                  onChanged: downloading
                      ? null
                      : (r) async {
                          await stop();
                          reciter = r!;
                          await widget.prefs.setString('reciter', r);
                          setState(count);
                        }),
              LinearProgressIndicator(value: saved / 6236),
              Text('$saved of 6236 ayahs saved. The whole Quran needs about 1 to 2 GB. Use Wi-Fi and keep this screen open.'),
              Wrap(spacing: 8, children: [
                FilledButton(
                    onPressed: saved == 6236 ? null : downloading ? () => setState(() => downloading = false) : download,
                    child: Text(saved == 6236 ? 'Saved offline' : downloading ? 'Pause' : 'Download whole Quran')),
                if (saved > 0 && !downloading) TextButton(onPressed: delete, child: const Text('Delete audio')),
              ]),
              SwitchListTile(
                  title: const Text('Auto next surah'),
                  value: widget.prefs.getBool('autoQuran') ?? true,
                  onChanged: (v) => setState(() => widget.prefs.setBool('autoQuran', v))),
              if (message.isNotEmpty) Text(message),
            ]),
          ),
          Expanded(
              child: ListView.builder(
                  itemCount: 114,
                  itemBuilder: (_, k) => ListTile(
                      leading: Text('${k + 1}'),
                      title: Text(name(k + 1)),
                      subtitle: Text('${counts[k]} ayahs'),
                      trailing: Icon(surah == k + 1 ? Icons.volume_up : Icons.play_arrow),
                      onTap: () {
                        surah = k + 1;
                        play();
                      }))),
        ]),
      );
}
