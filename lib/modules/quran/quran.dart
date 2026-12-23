import 'dart:io';
import 'package:just_audio/just_audio.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared/offline.dart';
import 'reader.dart';
import 'duas.dart';
import 'mushaf.dart';
import 'reciters.dart';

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
  int first = 1, saved = 0;
  bool downloading = false;
  String message = '';

  String pad(int n) => '$n'.padLeft(3, '0');
  String link(int n) => qdcTemplate?.replaceAll('{p}', pad(n)).replaceAll('{n}', '$n') ?? 'https://${servers[reciter]}/${pad(n)}.mp3';

  // Word timings only match Quran.com's own recording, so play that one.
  Future<void> prepare() async {
    String? template;
    if (qdc.containsKey(reciter)) {
      try {
        final j = await cached('qdc_${reciter}_1', timingUrl(1));
        final url = j['audio_file']['audio_url'] as String;
        template = url.endsWith('/001.mp3') ? url.replaceFirst(RegExp(r'001\.mp3$'), '{p}.mp3') : url.replaceFirst(RegExp(r'1\.mp3$'), '{n}.mp3');
      } catch (_) {}
    }
    qdcTemplate = template;
    if (mounted) setState(count);
  }
  File file(int n) => File('$audioDir/full_${qdcTemplate == null ? '' : 'q_'}${reciter}_${pad(n)}.mp3');
  String name(int s) => widget.names.length == 114 ? widget.names[s - 1] : 'Surah $s';
  String clock(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    count();
    prepare();
    player.currentIndexStream.listen((k) {
      if (mounted && surah != null && k != null) setState(() => surah = first + k);
    });
    player.processingStateStream.distinct().listen((state) {
      if (state == ProcessingState.completed && surah != null) stop();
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
    for (var n = 1; n <= 114; n++) {
      if (file(n).existsSync()) saved++;
    }
  }

  Future<void> play() async {
    final s = surah!;
    first = s;
    await prepare();
    final last = (widget.prefs.getBool('autoQuran') ?? true) ? 114 : s;
    setState(() => message = '');
    try {
      await player.setAudioSources([
        for (var n = s; n <= last; n++) file(n).existsSync() ? AudioSource.file(file(n).path) : AudioSource.uri(Uri.parse(link(n)))
      ], initialIndex: 0, initialPosition: Duration.zero);
      if (mounted && surah != null && first == s) player.play();
    } on PlayerInterruptedException {
      // Another surah was chosen while this one was loading.
    } catch (_) {
      await fail();
    }
  }

  Future<void> read(int from) async {
    final next = await Navigator.push<int>(context,
        MaterialPageRoute(builder: (_) => ReaderPage(player: player, first: from, prefs: widget.prefs, names: widget.names, server: servers[reciter]!)));
    if (!mounted) return;
    if (next == null) {
      setState(() {});
      return;
    }
    setState(() => surah = next);
    play();
    await read(next);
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
    await prepare();
    final client = http.Client();
    try {
      for (var n = 1; n <= 114 && mounted && downloading; n++) {
        if (file(n).existsSync()) continue;
        final r = await client.send(http.Request('GET', Uri.parse(link(n)))).timeout(const Duration(seconds: 60));
        if (r.statusCode != 200) throw '';
        final part = File('${file(n).path}.part');
        // Written piece by piece because long surahs are large.
        await r.stream.timeout(const Duration(seconds: 60)).pipe(part.openWrite());
        await part.rename(file(n).path);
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
    for (var n = 1; n <= 114; n++) {
      if (file(n).existsSync()) file(n).deleteSync();
    }
    // Also remove single-ayah files from earlier downloads.
    for (var n = 1; n <= 6236 && reciters[reciter]!.$2 != 0; n++) {
      final f = local(chosen('https://cdn.islamic.network/quran/audio/128/ar.alafasy/$n.mp3'));
      if (f.existsSync()) f.deleteSync();
    }
    if (mounted) setState(() => saved = 0);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Quran'), actions: [
          TextButton(
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => MushafPage(prefs: widget.prefs)));
                if (mounted) setState(() {});
              },
              child: const Text('Mushaf')),
          TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DuasPage())), child: const Text('Duas')),
        ]),
        bottomNavigationBar: surah == null
            ? null
            : SafeArea(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                StreamBuilder<Duration>(
                    stream: player.positionStream,
                    builder: (_, snap) {
                      final total = player.duration ?? Duration.zero;
                      final at = snap.data ?? Duration.zero;
                      return Column(mainAxisSize: MainAxisSize.min, children: [
                        Slider(
                            max: total.inMilliseconds + 1.0,
                            value: at.inMilliseconds.clamp(0, total.inMilliseconds).toDouble(),
                            onChanged: (v) => player.seek(Duration(milliseconds: v.toInt()))),
                        Text('${clock(at)} / ${clock(total)}'),
                      ]);
                    }),
                ListTile(
                    title: Text(name(surah!)),
                    subtitle: const Text('Tap to read along'),
                    onTap: () => read(first),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      StreamBuilder<bool>(
                          stream: player.playingStream,
                          builder: (_, snap) => IconButton(
                              icon: Icon(snap.data == true ? Icons.pause : Icons.play_arrow),
                              onPressed: () => player.playing ? player.pause() : player.play())),
                      IconButton(icon: const Icon(Icons.stop), onPressed: stop),
                    ])),
              ])),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(children: [
              ListTile(
                  leading: const Icon(Icons.record_voice_over),
                  title: Text(reciters[reciter]!.$1),
                  subtitle: const Text('Tap to change reciter'),
                  onTap: downloading
                      ? null
                      : () async {
                          final r = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => RecitersPage(prefs: widget.prefs)));
                          if (r == null) return;
                          await stop();
                          reciter = r;
                          await widget.prefs.setString('reciter', r);
                          await prepare();
                        }),
              Row(children: [
                Expanded(child: Text('Reading today: ${(widget.prefs.getInt(today()) ?? 0) ~/ 60} of ${widget.prefs.getInt('goal') ?? 5} mins')),
                DropdownButton<int>(
                    value: widget.prefs.getInt('goal') ?? 5,
                    items: [for (final g in [5, 10, 20, 30]) DropdownMenuItem(value: g, child: Text('Goal $g'))],
                    onChanged: (g) => setState(() => widget.prefs.setInt('goal', g!))),
              ]),
              LinearProgressIndicator(value: saved / 114),
              Text('$saved of 114 surahs saved. The whole Quran needs about 1 to 2 GB. Use Wi-Fi and keep this screen open.'),
              Wrap(spacing: 8, children: [
                FilledButton(
                    onPressed: saved == 114 ? null : downloading ? () => setState(() => downloading = false) : download,
                    child: Text(saved == 114 ? 'Saved offline' : downloading ? 'Pause' : 'Download whole Quran')),
                if (!downloading) TextButton(onPressed: delete, child: const Text('Delete audio')),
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
                        read(k + 1);
                      }))),
        ]),
      );
}
