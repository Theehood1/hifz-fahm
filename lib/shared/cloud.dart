import 'dart:convert';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../modules/memorise/words.dart';

const base = 'https://hkwnetdohoxckdopyyvi.supabase.co';

String problem(Object e) => e is String ? e : 'Something went wrong. Check your internet.';

Future<Map<String, dynamic>?> session() async {
  final p = await SharedPreferences.getInstance();
  final saved = p.getString('session');
  if (saved == null) return null;
  final s = jsonDecode(saved) as Map<String, dynamic>;
  if (DateTime.now().millisecondsSinceEpoch < s['until']) return s;
  final r = await http.post(Uri.parse('$base/auth/v1/token?grant_type=refresh_token'),
      headers: {'apikey': anonKey, 'Content-Type': 'application/json'}, body: jsonEncode({'refresh_token': s['refresh']}));
  if (r.statusCode == 200) return keep(jsonDecode(r.body));
  if (r.statusCode == 400 || r.statusCode == 401) {
    await p.remove('session');
    return null;
  }
  throw 'Server is busy. Try again.';
}

Future<Map<String, dynamic>> keep(Map<String, dynamic> j) async {
  final s = <String, dynamic>{
    'token': j['access_token'],
    'refresh': j['refresh_token'],
    'uid': j['user']['id'],
    'until': DateTime.now().millisecondsSinceEpoch + ((j['expires_in'] as int) - 60) * 1000,
  };
  await (await SharedPreferences.getInstance()).setString('session', jsonEncode(s));
  return s;
}

Future<void> signIn(String email, String password, bool create) async {
  final r = await http.post(Uri.parse('$base/auth/v1/${create ? 'signup' : 'token?grant_type=password'}'),
      headers: {'apikey': anonKey, 'Content-Type': 'application/json'}, body: jsonEncode({'email': email, 'password': password}));
  final j = jsonDecode(r.body);
  if (r.statusCode != 200) throw '${j['msg'] ?? j['error_description'] ?? 'Could not sign in.'}';
  if (j['access_token'] == null) throw 'Confirm your email, then sign in.';
  await keep(j);
}

Future<http.Response> api(String method, String path, {Object? body, List<int>? bytes}) async {
  final s = await session();
  if (s == null) throw 'Please sign in again.';
  final q = http.Request(method, Uri.parse('$base/$path'))
    ..headers.addAll({'apikey': anonKey, 'Authorization': 'Bearer ${s['token']}', 'Content-Type': bytes == null ? 'application/json' : 'audio/mp4'});
  if (body != null) q.body = jsonEncode(body);
  if (bytes != null) q.bodyBytes = bytes;
  final r = await http.Response.fromStream(await q.send());
  if (r.statusCode >= 300) {
    String? why;
    try {
      why = jsonDecode(r.body)['message'];
    } catch (_) {}
    throw why ?? 'Failed (${r.statusCode}).';
  }
  return r;
}

Future<List<dynamic>> rows(String query) async => jsonDecode(utf8.decode((await api('GET', 'rest/v1/$query')).bodyBytes));

Future<bool> sendToTeacher(BuildContext context, int surah, File file) async {
  final s = await session();
  var joined = <dynamic>[];
  if (s != null) joined = await rows('members?student=eq.${s['uid']}&select=class_id,classes(name)');
  if (!context.mounted) return false;
  if (joined.isEmpty) {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const ClassPage(names: [])));
    return false;
  }
  // Always confirm, so nothing leaves the phone by accident.
  final id = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(title: const Text('Send this recording to which class?'), children: [
            for (final m in joined) SimpleDialogOption(onPressed: () => Navigator.pop(c, m['class_id'] as String), child: Text(m['classes']['name'])),
          ]));
  if (id == null) return false;
  final path = '${s!['uid']}/${DateTime.now().millisecondsSinceEpoch}.m4a';
  await api('POST', 'storage/v1/object/recordings/$path', bytes: await file.readAsBytes());
  await api('POST', 'rest/v1/submissions', body: {'class_id': id, 'surah': surah, 'path': path});
  return true;
}

class ClassPage extends StatefulWidget {
  const ClassPage({super.key, required this.names});
  final List<dynamic> names;
  @override
  State<ClassPage> createState() => _ClassState();
}

class _ClassState extends State<ClassPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  final player = AudioPlayer();
  String? uid;
  List<dynamic> classes = [], sent = [];
  String message = '';
  bool busy = false;

  @override
  void initState() {
    super.initState();
    run(() async {});
  }

  @override
  void dispose() {
    player.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  // Do one action, then reload the screen.
  Future<void> run(Future<void> Function() action) async {
    setState(() {
      busy = true;
      message = '';
    });
    try {
      await action();
      uid = (await session())?['uid'];
      if (uid != null) {
        classes = await rows('classes?select=id,name,code,teacher&order=name');
        sent = await rows('submissions?select=*,members(name,classes(name,teacher))&order=created_at.desc&limit=100');
      }
    } catch (e) {
      message = problem(e);
    }
    if (mounted) setState(() => busy = false);
  }

  Future<String?> ask(String title, [String start = '']) async {
    final box = TextEditingController(text: start);
    final t = await showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(title: Text(title), content: TextField(controller: box, maxLines: null), actions: [
              TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
              TextButton(onPressed: () => Navigator.pop(c, box.text.trim()), child: const Text('OK')),
            ]));
    return t == null || t.isEmpty ? null : t;
  }

  Future<void> create() async {
    final name = await ask('Class name');
    if (name != null) await run(() => api('POST', 'rest/v1/classes', body: {'name': name}));
  }

  Future<void> join() async {
    final code = await ask('Class code from your teacher');
    if (code == null || !mounted) return;
    final name = await ask('Your name');
    if (name != null) await run(() => api('POST', 'rest/v1/rpc/join_class', body: {'p_code': code, 'p_name': name}));
  }

  Future<void> remove(String question, Future<void> Function() action) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(title: Text(question), actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yes')),
            ]));
    if (yes == true) await run(action);
  }

  Future<void> play(String path) => run(() async {
        final r = await api('GET', 'storage/v1/object/authenticated/recordings/$path');
        final f = File('${(await getTemporaryDirectory()).path}/class.m4a');
        await f.writeAsBytes(r.bodyBytes);
        await player.stop();
        await player.play(DeviceFileSource(f.path));
      });

  String surahName(int n) => widget.names.length == 114 ? widget.names[n - 1] : 'Surah $n';

  Widget card(dynamic x) {
    final mine = x['student'] == uid;
    final teaching = x['members']['classes']['teacher'] == uid;
    return Card(
        child: Column(children: [
      ListTile(
        title: Text('${x['members']['name']}: ${surahName(x['surah'])}'),
        subtitle: Text('${x['members']['classes']['name']}, ${DateTime.parse(x['created_at']).toLocal().toString().substring(0, 16)}\n${x['feedback'] ?? 'No feedback yet'}'),
      ),
      Wrap(children: [
        TextButton(onPressed: busy ? null : () => play(x['path']), child: const Text('Play')),
        TextButton(onPressed: player.stop, child: const Text('Stop')),
        if (teaching)
          TextButton(
              onPressed: busy ? null : () async {
                final t = await ask('Feedback', x['feedback'] ?? '');
                if (t != null) await run(() => api('PATCH', 'rest/v1/submissions?id=eq.${x['id']}', body: {'feedback': t}));
              },
              child: const Text('Feedback')),
        if (mine)
          TextButton(
              onPressed: busy ? null : () => remove('Delete this recording from the class?', () async {
                await api('DELETE', 'storage/v1/object/recordings/${x['path']}');
                await api('DELETE', 'rest/v1/submissions?id=eq.${x['id']}');
              }),
              child: const Text('Delete')),
      ]),
    ]));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Classes'), actions: [
          if (uid != null) IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh), onPressed: busy ? null : () => run(() async {})),
        ]),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          if (busy) const LinearProgressIndicator(),
          if (message.isNotEmpty) Text(message),
          if (uid == null) ...[
            TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
            TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Password (6 or more characters)')),
            const SizedBox(height: 16),
            FilledButton(onPressed: busy ? null : () => run(() => signIn(email.text.trim(), password.text, false)), child: const Text('Sign in')),
            TextButton(onPressed: busy ? null : () => run(() => signIn(email.text.trim(), password.text, true)), child: const Text('Create account')),
          ] else ...[
            FilledButton(onPressed: busy ? null : join, child: const Text('Join a class')),
            OutlinedButton(onPressed: busy ? null : create, child: const Text('Create a class (teacher)')),
            for (final c in classes)
              ListTile(
                title: Text(c['name']),
                subtitle: Text(c['teacher'] == uid ? 'Code: ${c['code']}' : 'Joined'),
                trailing: TextButton(
                    onPressed: busy ? null : () => c['teacher'] == uid
                        ? remove('Delete this class?', () => api('DELETE', 'rest/v1/classes?id=eq.${c['id']}'))
                        : remove('Leave this class?', () => api('DELETE', 'rest/v1/members?class_id=eq.${c['id']}&student=eq.$uid')),
                    child: Text(c['teacher'] == uid ? 'Delete' : 'Leave')),
              ),
            const Divider(),
            for (final x in sent) card(x),
            TextButton(
                onPressed: () async {
                  await (await SharedPreferences.getInstance()).remove('session');
                  if (mounted) setState(() {
                    uid = null;
                    classes = [];
                    sent = [];
                  });
                },
                child: const Text('Sign out')),
          ],
        ]),
      );
}
