import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

String? audioDir;

Future<void> initAudio() async {
  final d = await getApplicationDocumentsDirectory();
  audioDir = (await Directory('${d.path}/audio').create(recursive: true)).path;
}

File local(String url) => File('$audioDir/${url.split('/').last}');

Source audioSource(String url) => audioDir != null && local(url).existsSync() ? DeviceFileSource(local(url).path) : UrlSource(url);

class Download extends StatefulWidget {
  const Download({super.key, required this.name, required this.ayahs});
  final String name;
  final List<dynamic> ayahs;
  @override
  State<Download> createState() => _DownloadState();
}

class _DownloadState extends State<Download> {
  bool busy = false, failed = false;

  int get saved => widget.ayahs.where((a) => audioDir != null && local(a['au']).existsSync()).length;

  Future<void> download() async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      for (final a in widget.ayahs) {
        if (!mounted) return;
        final file = local(a['au']);
        if (file.existsSync()) continue;
        final r = await http.get(Uri.parse(a['au']));
        if (r.statusCode != 200) throw '';
        final part = await File('${file.path}.part').writeAsBytes(r.bodyBytes);
        await part.rename(file.path);
        if (mounted) setState(() {});
      }
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.ayahs.length;
    final done = total > 0 && saved == total;
    return Card(
        child: ListTile(
      leading: Icon(done ? Icons.offline_pin : Icons.download),
      title: Text(done ? 'Audio saved for offline' : 'Download audio'),
      subtitle: Text('${widget.name}: $saved of $total${failed ? '. Failed, tap to retry.' : ''}'),
      onTap: busy || done || total == 0 || audioDir == null ? null : download,
    ));
  }
}

class Quiz extends StatefulWidget {
  const Quiz({super.key, required this.name, required this.ayahs});
  final String name;
  final List<dynamic> ayahs;
  @override
  State<Quiz> createState() => _QuizState();
}

class _QuizState extends State<Quiz> {
  late final List<int> order = List.generate(widget.ayahs.length, (k) => k)..shuffle();
  int at = 0, score = 0;
  List<String> options = [];
  String? picked;

  String get answer => widget.ayahs[order[at]]['en'];

  @override
  void initState() {
    super.initState();
    deal();
  }

  void deal() {
    final others = widget.ayahs.map((a) => a['en'] as String).toSet().toList()
      ..remove(answer)
      ..shuffle();
    options = [answer, ...others.take(2)]..shuffle();
    picked = null;
  }

  @override
  Widget build(BuildContext context) {
    final total = order.length < 10 ? order.length : 10;
    return Scaffold(
      appBar: AppBar(title: Text('Quiz: ${widget.name}')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('Question ${at + 1} of $total. Score: $score'),
        Text(widget.ayahs[order[at]]['ar'], textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 30, height: 2.2)),
        for (final o in options)
          Card(
            color: picked == null ? null : (o == answer ? Colors.green.withOpacity(.35) : (o == picked ? Colors.red.withOpacity(.35) : null)),
            child: ListTile(
                title: Text(o),
                onTap: picked != null
                    ? null
                    : () => setState(() {
                          picked = o;
                          if (o == answer) score++;
                        })),
          ),
        if (picked != null)
          FilledButton(
              onPressed: () => at + 1 < total
                  ? setState(() {
                      at++;
                      deal();
                    })
                  : Navigator.pop(context),
              child: Text(at + 1 < total ? 'Next' : 'Finish: $score of $total')),
      ]),
    );
  }
}
