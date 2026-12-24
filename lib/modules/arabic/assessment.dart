import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide Ink;
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:digital_ink_recognition_mlkit/digital_ink_recognition_mlkit.dart';

const _targets = [
  ('بَ', 'ba'), ('بِ', 'bi'), ('بُ', 'bu'), ('مِنْ', 'min'),
  ('قُلْ', 'qul'), ('رَبِّ', 'rabbi'), ('كِتَابٌ', 'kitaabun'),
  ('الشَّمْسُ', 'ash-shamsu'), ('الْقَمَرُ', 'al-qamaru'),
];

String _normaliseArabic(String value) => value
    .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
    .replaceAll(RegExp(r'[\u0623\u0625\u0622\u0671]'), '\u0627')
    .replaceAll(RegExp(r'[^\u0621-\u064A]'), '')
    .trim();

class ArabicAssessmentPage extends StatefulWidget {
  const ArabicAssessmentPage({super.key});
  @override
  State<ArabicAssessmentPage> createState() => _ArabicAssessmentState();
}

class _ArabicAssessmentState extends State<ArabicAssessmentPage> {
  final speech = stt.SpeechToText();
  final strokes = <List<StrokePoint>>[];
  DigitalInkRecognizer? recognizer;
  int targetIndex = 0;
  String recognisedSpeech = '';
  String recognisedWriting = '';
  String status = 'Choose a practice target to begin.';
  bool listening = false, modelReady = false, busy = false;

  String get target => _targets[targetIndex].$1;

  // A new target starts clean, so old results are never marked against it.
  void show(int i) {
    speech.cancel();
    setState(() {
      targetIndex = i;
      listening = false;
      recognisedSpeech = '';
      recognisedWriting = '';
      strokes.clear();
      status = '';
    });
  }

  void add(Offset p, {bool start = false}) => setState(() {
        if (start) strokes.add([]);
        if (strokes.isNotEmpty) strokes.last.add(StrokePoint(x: p.dx, y: p.dy, t: DateTime.now().millisecondsSinceEpoch));
      });

  @override
  void dispose() {
    speech.cancel();
    recognizer?.close();
    super.dispose();
  }

  Future<void> startSpeech() async {
    try {
    final available = await speech.initialize(
      onStatus: (s) { if (mounted) setState(() => listening = s == 'listening'); },
      onError: (e) { if (mounted) setState(() => status = 'Speech recognition: ${e.errorMsg}'); },
    );
    if (!mounted) return;
    if (!available) {
      setState(() => status = 'Speech recognition is unavailable. Check microphone permission and whether Arabic speech recognition is installed on this phone.');
      return;
    }
    final locales = await speech.locales();
    if (!mounted) return;
    final arabic = locales.where((l) => l.localeId.toLowerCase().startsWith('ar')).toList();
    if (arabic.isEmpty) {
      setState(() => status = 'No Arabic speech pack is available on this device. Install an Arabic speech language in your phone settings.');
      return;
    }
    final preferred = arabic.firstWhere(
      (l) => l.localeId.toLowerCase() == 'ar-sa',
      orElse: () => arabic.first,
    );
    setState(() { recognisedSpeech = ''; status = 'Speak the Arabic shown above.'; });
    await speech.listen(
      localeId: preferred.localeId,
      listenFor: const Duration(seconds: 12),
      pauseFor: const Duration(seconds: 3),
      onResult: (r) {
        if (mounted) setState(() => recognisedSpeech = r.recognizedWords);
      },
    );
    } catch (e) {
      if (mounted) setState(() => status = 'Speech recognition failed: $e');
    }
  }

  Future<void> prepareInk() async {
    setState(() { busy = true; status = 'Preparing Arabic handwriting model…'; });
    try {
      recognizer ??= DigitalInkRecognizer(languageCode: 'ar');
      modelReady = await recognizer!.ensureModel();
      if (!mounted) return;
      setState(() => status = modelReady
          ? 'Arabic handwriting model is ready. Write the target in the box.'
          : 'Could not download the Arabic handwriting model. Connect to the internet and try again.');
    } catch (e) {
      if (mounted) setState(() => status = 'Handwriting model unavailable: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> recogniseInk(Size size) async {
    if (!modelReady || recognizer == null || strokes.isEmpty) {
      setState(() => status = 'Load the Arabic handwriting model and write something first.');
      return;
    }
    setState(() { busy = true; status = 'Recognising handwriting…'; });
    try {
      final ink = Ink()..strokes = [
        for (final points in strokes)
          if (points.length > 1) (Stroke()..points = points),
      ];
      final candidates = await recognizer!.recognize(
        ink,
        context: DigitalInkRecognitionContext(
          preContext: '',
          writingArea: WritingArea(width: size.width, height: size.height),
        ),
      );
      if (!mounted) return;
      setState(() {
        recognisedWriting = candidates.isEmpty ? '' : candidates.first.text;
        status = candidates.isEmpty
            ? 'No text recognised. Try writing larger and more slowly.'
            : 'Recognition is a text match only; it does not grade calligraphy or stroke beauty.';
      });
    } catch (e) {
      if (mounted) setState(() => status = 'Could not recognise this writing: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Arabic speaking & handwriting')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Practise one Arabic item at a time. Recognition depends on the phone language services and downloaded models.'),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
          const Text('Practice target'),
          Text(target, textDirection: TextDirection.rtl,
            style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 52, height: 2)),
          Text(_targets[targetIndex].$2),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(onPressed: targetIndex == 0 ? null : () => show(targetIndex - 1), icon: const Icon(Icons.chevron_left)),
            Text('${targetIndex + 1} / ${_targets.length}'),
            IconButton(onPressed: targetIndex == _targets.length - 1 ? null : () => show(targetIndex + 1), icon: const Icon(Icons.chevron_right)),
          ]),
        ]))),
        const SizedBox(height: 12),
        Text('Speaking check', style: Theme.of(context).textTheme.titleLarge),
        FilledButton.icon(
          onPressed: listening ? () => speech.stop() : startSpeech,
          icon: Icon(listening ? Icons.stop : Icons.mic),
          label: Text(listening ? 'Stop listening' : 'Speak in Arabic'),
        ),
        if (recognisedSpeech.isNotEmpty) ...[
          Text('Recognised: $recognisedSpeech', textDirection: TextDirection.rtl),
          Text(_normaliseArabic(recognisedSpeech) == _normaliseArabic(target)
              ? 'Text match. Well done!'
              : 'Not an exact text match. Try again; speech engines may omit or change vowel marks.'),
        ],
        const Divider(height: 28),
        Text('Handwriting recognition', style: Theme.of(context).textTheme.titleLarge),
        OutlinedButton.icon(
          onPressed: busy ? null : prepareInk,
          icon: const Icon(Icons.download),
          label: const Text('Download / prepare Arabic model'),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(builder: (context, constraints) {
          final canvasSize = Size(constraints.maxWidth, 210);
          // Claim the touch at once, so the page does not scroll while writing.
          return RawGestureDetector(
            gestures: {EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(EagerGestureRecognizer.new, (_) {})},
            child: Listener(
              onPointerDown: (d) => add(d.localPosition, start: true),
              onPointerMove: (d) => add(d.localPosition),
              child: Container(
                height: canvasSize.height,
                clipBehavior: Clip.hardEdge,
                decoration: BoxDecoration(color: Colors.white, border: Border.all(color: Colors.grey), borderRadius: BorderRadius.circular(12)),
                child: CustomPaint(painter: _InkPainter(strokes), size: canvasSize),
              ),
            ),
          );
        }),
        Row(children: [
          TextButton(onPressed: () => setState(() { strokes.clear(); recognisedWriting = ''; }), child: const Text('Clear')),
          const Spacer(),
          FilledButton(onPressed: busy ? null : () => recogniseInk(Size(size.width - 32, 210)), child: const Text('Recognise')),
        ]),
        if (recognisedWriting.isNotEmpty) ...[
          Text('Recognised text: $recognisedWriting', textDirection: TextDirection.rtl, style: const TextStyle(fontSize: 24)),
          Text(_normaliseArabic(recognisedWriting) == _normaliseArabic(target) ? 'Letters match. Vowel marks are not checked.' : 'Letters do not match. Try again.'),
        ],
        const SizedBox(height: 8),
        Text(status, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 16),
        const Text('Limitations: speech recognition checks the text returned by your phone; it does not score makharij, Tajweed, accent or vocal quality. Handwriting recognition returns text candidates; it does not score calligraphy. First-time handwriting model download requires internet.'),
      ]),
    );
  }
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.strokes);
  final List<List<StrokePoint>> strokes;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black..strokeWidth = 5..strokeCap = StrokeCap.round;
    for (final stroke in strokes) {
      for (var i = 1; i < stroke.length; i++) {
        canvas.drawLine(Offset(stroke[i - 1].x, stroke[i - 1].y), Offset(stroke[i].x, stroke[i].y), paint);
      }
    }
  }
  @override
  bool shouldRepaint(covariant _InkPainter oldDelegate) => true;
}
