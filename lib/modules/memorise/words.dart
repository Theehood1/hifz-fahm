import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// The anon key is public by design. The Quran Foundation secret stays on Supabase.
const wordsUrl = 'https://hkwnetdohoxckdopyyvi.supabase.co/functions/v1/quran-words';
const anonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imhrd25ldGRvaG94Y2tkb3B5eXZpIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTgwMDU0NzYsImV4cCI6MjExMzU4MTQ3Nn0.Ld9dTya_3Xg_hxUZaq7oLMkWB-VAdQM09m5JgHMCYBA';

class Words extends StatefulWidget {
  const Words({super.key, required this.surah, required this.ayah});
  final int surah, ayah;
  @override
  State<Words> createState() => _WordsState();
}

class _WordsState extends State<Words> {
  List<dynamic>? words;
  String message = 'Loading…';

  Future<void> load() async {
    if (words != null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      var saved = prefs.getString('q${widget.surah}');
      if (saved == null) {
        final r = await http.get(Uri.parse('$wordsUrl?surah=${widget.surah}'), headers: {'Authorization': 'Bearer $anonKey', 'apikey': anonKey});
        if (r.statusCode == 503) throw 'Word meanings are not set up yet.';
        if (r.statusCode != 200) throw 'Could not load word meanings (${r.statusCode}).';
        saved = utf8.decode(r.bodyBytes);
        await prefs.setString('q${widget.surah}', saved);
      }
      final list = jsonDecode(saved)['words'][widget.ayah];
      if (mounted) setState(() => words = list);
    } catch (e) {
      if (mounted) setState(() => message = e is String ? e : 'Could not load. Check your internet.');
    }
  }

  @override
  Widget build(BuildContext context) => ExpansionTile(
        title: const Text('Word by word'),
        onExpansionChanged: (open) {
          if (open) load();
        },
        childrenPadding: const EdgeInsets.all(8),
        children: [
          if (words == null)
            Text(message)
          else
            Wrap(textDirection: TextDirection.rtl, spacing: 8, runSpacing: 8, children: [
              for (final w in words!)
                Card(
                    child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(w['a'], textDirection: TextDirection.rtl, style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 24, height: 2)),
                          Text(w['e']),
                        ]))),
            ]),
          if (words != null) const Text('Word meanings: Quran Foundation', style: TextStyle(fontSize: 12)),
        ],
      );
}
