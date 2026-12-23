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

final reciters = <String, (String, int)>{
  'ar.alafasy': ('Mishary Alafasy', 128),
  'ar.husary': ('Mahmoud Al-Husary', 128),
  'ar.minshawi': ('Al-Minshawi', 128),
  'ar.abdulbasitmurattal': ('Abdul Basit', 64),
  'ar.abdurrahmaansudais': ('As-Sudais', 64),
  'ar.mahermuaiqly': ('Maher Al-Muaiqly', 128),
  'ar.hudhaify': ('Al-Hudhaify', 128),
  'ar.ahmedajamy': ('Ahmed Al-Ajmy', 128),
  'ar.muhammadayyoub': ('Muhammad Ayyub', 128),
  'ar.saoodshuraym': ('Saud Al-Shuraim', 64),
  // Full surahs only (bitrate 0): Learn uses Alafasy for single ayahs.
  'ghamdi': ('Saad Al-Ghamdi', 0),
  'qatami': ('Nasser Al-Qatami', 0),
};
String reciter = 'ar.alafasy';

// Saved ayah links end in the ayah's number (1 to 6236), so any reciter can be built from them.
String chosen(String url) {
  final kbps = reciters[reciter]!.$2;
  return 'https://cdn.islamic.network/quran/audio/${kbps == 0 ? 128 : kbps}/${kbps == 0 ? 'ar.alafasy' : reciter}/${url.split('/').last}';
}

// Alafasy keeps the old file names, so earlier downloads still work.
File local(String url) {
  final p = url.split('/');
  final r = p[p.length - 2];
  return File('$audioDir/${r == 'ar.alafasy' ? '' : '${r}_'}${p.last}');
}

Source audioSource(String au) {
  final url = chosen(au);
  return audioDir != null && local(url).existsSync() ? DeviceFileSource(local(url).path) : UrlSource(url);
}

class Download extends StatefulWidget {
  const Download({super.key, required this.name, required this.ayahs});
  final String name;
  final List<dynamic> ayahs;
  @override
  State<Download> createState() => _DownloadState();
}

class _DownloadState extends State<Download> {
  bool busy = false, failed = false;

  int get saved => widget.ayahs.where((a) => audioDir != null && local(chosen(a['au'])).existsSync()).length;

  Future<void> download() async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      for (final a in widget.ayahs) {
        if (!mounted) return;
        final url = chosen(a['au']);
        final file = local(url);
        if (file.existsSync()) continue;
        final r = await http.get(Uri.parse(url));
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

// One continuous recording per surah, from mp3quran.net.
final servers = <String, String>{
  'ar.alafasy': 'server8.mp3quran.net/afs',
  'ar.husary': 'server13.mp3quran.net/husr',
  'ar.minshawi': 'server10.mp3quran.net/minsh',
  'ar.abdulbasitmurattal': 'server7.mp3quran.net/basit',
  'ar.abdurrahmaansudais': 'server11.mp3quran.net/sds',
  'ar.mahermuaiqly': 'server12.mp3quran.net/maher',
  'ar.hudhaify': 'server9.mp3quran.net/hthfi',
  'ar.ahmedajamy': 'server10.mp3quran.net/ajm/128',
  'ar.muhammadayyoub': 'server8.mp3quran.net/ayyub',
  'ar.saoodshuraym': 'server7.mp3quran.net/shur',
  'ghamdi': 'server7.mp3quran.net/s_gmd',
  'qatami': 'server6.mp3quran.net/qtm',
};

// Reciters picked from the full mp3quran list, saved as "id|name|server".
void addReciter(String saved) {
  final p = saved.split('|');
  reciters[p[0]] = (p[1], 0);
  servers[p[0]] = p[2];
}

// Reciters with word timings on Quran.com (app key to Quran.com id).
const qdc = {'ar.alafasy': 7, 'ar.husary': 6, 'ar.minshawi': 9, 'ar.abdulbasitmurattal': 2, 'ar.abdurrahmaansudais': 3, 'ar.saoodshuraym': 10};
String? qdcTemplate; // set when that reciter's Quran.com audio is in use
String timingUrl(int s) => 'https://api.quran.com/api/v4/chapter_recitations/${qdc[reciter]}/$s?segments=true';
