import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared/offline.dart';
import '../../shared/cloud.dart';

// Letters only, so that spelling differences are not counted as mistakes.
String plain(String w) => w
    .replaceAll(RegExp(r'[^\u0621-\u064A\u0671-\u06D3]'), '')
    .replaceAll(RegExp(r'[ءاأإآٱـ]'), '')
    .replaceAll(RegExp(r'[ىئی]'), 'ي')
    .replaceAll('ؤ', 'و')
    .replaceAll('ة', 'ه');

// Indexes of expected words that were also heard, in order.
Set<int> matched(List<String> a, List<String> b) {
  final t = List.generate(a.length + 1, (_) => List.filled(b.length + 1, 0));
  for (var x = a.length - 1; x >= 0; x--) {
    for (var y = b.length - 1; y >= 0; y--) {
      t[x][y] = a[x] == b[y] ? t[x + 1][y + 1] + 1 : max(t[x + 1][y], t[x][y + 1]);
    }
  }
  final found = <int>{};
  for (var x = 0, y = 0; x < a.length && y < b.length;) {
    if (a[x] == b[y]) {
      found.add(x);
      x++;
      y++;
    } else if (t[x + 1][y] >= t[x][y + 1]) {
      x++;
    } else {
      y++;
    }
  }
  return found;
}

class Recite extends StatefulWidget {
  const Recite({super.key, required this.surah, required this.name, required this.ayahs});
  final int surah;
  final String name;
  final List<dynamic> ayahs;
  @override
  State<Recite> createState() => _ReciteState();
}

class _ReciteState extends State<Recite> {
  final recorder = AudioRecorder();
  final player = AudioPlayer();
  List<File> files = [];
  bool recording = false, busy = false, show = false;
  String message = '';
  Set<int>? ok;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  @override
  void dispose() {
    recorder.dispose();
    player.dispose();
    super.dispose();
  }

  Future<Directory> folder() async {
    final d = await getApplicationDocumentsDirectory();
    return Directory('${d.path}/recordings').create(recursive: true);
  }

  Future<void> refresh() async {
    final list = (await folder()).listSync().whereType<File>().where((f) => f.path.contains('/s${widget.surah}_')).toList();
    list.sort((a, b) => b.path.compareTo(a.path));
    if (mounted) setState(() => files = list);
  }

  Future<void> toggle() async {
    if (recording) {
      await recorder.stop();
      setState(() {
        recording = false;
        message = 'Saved on this phone.';
      });
      await refresh();
      return;
    }
    await player.stop();
    if (!await recorder.hasPermission()) {
      setState(() => message = 'Allow the microphone to record.');
      return;
    }
    final path = '${(await folder()).path}/s${widget.surah}_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await recorder.start(const RecordConfig(numChannels: 1, sampleRate: 16000, bitRate: 32000), path: path);
    setState(() {
      recording = true;
      ok = null;
      message = 'Recording. Keep the screen on and recite the surah.';
    });
  }

  Future<String?> apiKey() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('groq');
    if (saved != null) return saved;
    if (!mounted) return null;
    final box = TextEditingController();
    final typed = await showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('Groq API key'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('Checking sends your recording to Groq. Create a key at console.groq.com. It is stored only on this phone.'),
                TextField(controller: box, obscureText: true),
              ]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                TextButton(onPressed: () => Navigator.pop(c, box.text.trim()), child: const Text('Save')),
              ],
            ));
    if (typed == null || typed.isEmpty) return null;
    await prefs.setString('groq', typed);
    return typed;
  }

  Future<void> check(File file) async {
    final key = await apiKey();
    if (key == null) return;
    if (await file.length() > 25 * 1000 * 1000) {
      setState(() => message = 'This recording is too long to check.');
      return;
    }
    setState(() {
      busy = true;
      ok = null;
      message = 'Listening to your recording…';
    });
    try {
      final q = http.MultipartRequest('POST', Uri.parse('https://api.groq.com/openai/v1/audio/transcriptions'))
        ..headers['Authorization'] = 'Bearer $key'
        ..fields.addAll({'model': 'whisper-large-v3', 'language': 'ar', 'temperature': '0'})
        ..files.add(await http.MultipartFile.fromPath('file', file.path));
      final r = await http.Response.fromStream(await q.send());
      if (r.statusCode == 401) {
        (await SharedPreferences.getInstance()).remove('groq');
        throw 'The key was refused. Tap Check again to enter it.';
      }
      if (r.statusCode != 200) throw 'Check failed (${r.statusCode}). Try again later.';
      final heard = (jsonDecode(utf8.decode(r.bodyBytes))['text'] as String).split(RegExp(r'\s+')).map(plain).where((w) => w.isNotEmpty).toList();
      final expected = [for (final a in widget.ayahs) for (final w in (a['ar'] as String).split(' ')) if (plain(w).isNotEmpty) plain(w)];
      final found = matched(expected, heard);
      if (!mounted) return;
      setState(() {
        ok = found;
        show = true;
        message = '${found.length} of ${expected.length} words matched. Listen again to the words in red.';
      });
    } catch (e) {
      if (mounted) setState(() => message = e is String ? e : 'Could not check. Check your internet.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> send(File file) async {
    setState(() {
      busy = true;
      message = 'Sending…';
    });
    try {
      final sent = await sendToTeacher(context, widget.surah, file);
      if (mounted) setState(() => message = sent ? 'Sent to your teacher.' : '');
    } catch (e) {
      if (mounted) setState(() => message = problem(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    var n = 0;
    final rows = <Widget>[];
    for (var k = 0; k < widget.ayahs.length; k++) {
      var wrong = false;
      final spans = <TextSpan>[];
      for (final w in (widget.ayahs[k]['ar'] as String).split(' ')) {
        final miss = plain(w).isNotEmpty && ok != null && !ok!.contains(n);
        if (plain(w).isNotEmpty) n++;
        wrong = wrong || miss;
        spans.add(TextSpan(text: '$w ', style: miss ? const TextStyle(color: Colors.red) : null));
      }
      if (show) {
        rows.add(ListTile(
          title: Text.rich(TextSpan(children: spans), textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 26, height: 2)),
          subtitle: Text('Ayah ${k + 1}'),
          trailing: wrong && !recording ? IconButton(icon: const Icon(Icons.volume_up), onPressed: () => player.play(audioSource(widget.ayahs[k]['au']))) : null,
        ));
      }
    }
    return PopScope(
      canPop: !recording,
      child: Scaffold(
        appBar: AppBar(title: Text('Recite ${widget.name}')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          FilledButton.icon(onPressed: busy ? null : toggle, icon: Icon(recording ? Icons.stop : Icons.mic), label: Text(recording ? 'Stop and save' : 'Record whole surah')),
          SwitchListTile(title: const Text('Show the text'), value: show, onChanged: (v) => setState(() => show = v)),
          if (message.isNotEmpty) Text(message),
          if (busy) const LinearProgressIndicator(),
          if (ok != null) const Text('This checks words only, not tajweed or vowels, and can be wrong. Confirm with a teacher.'),
          if (!recording)
            for (final f in files)
              Card(
                child: Column(children: [
                  ListTile(title: Text(DateTime.fromMillisecondsSinceEpoch(int.parse(f.path.split('_').last.split('.').first)).toString().substring(0, 16))),
                  Wrap(children: [
                    TextButton(onPressed: () => player.play(DeviceFileSource(f.path)), child: const Text('Play')),
                    TextButton(onPressed: player.stop, child: const Text('Stop')),
                    TextButton(onPressed: busy ? null : () => check(f), child: const Text('Check')),
                    TextButton(onPressed: busy ? null : () => send(f), child: const Text('Send to teacher')),
                    TextButton(onPressed: () => SharePlus.instance.share(ShareParams(files: [XFile(f.path)])), child: const Text('Export')),
                    TextButton(
                        onPressed: busy ? null : () async {
                          await player.stop();
                          await f.delete();
                          await refresh();
                        },
                        child: const Text('Delete')),
                  ]),
                ]),
              ),
          ...rows,
        ]),
      ),
    );
  }
}
