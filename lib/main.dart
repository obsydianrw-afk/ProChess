import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() => runApp(const ProChessApp());

class ProChessApp extends StatelessWidget {
  const ProChessApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ProChess V1',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6750A4),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const AnalysisHomePage(),
    );
  }
}

class AnalysisHomePage extends StatefulWidget {
  const AnalysisHomePage({super.key});

  @override
  State<AnalysisHomePage> createState() => _AnalysisHomePageState();
}

class _AnalysisHomePageState extends State<AnalysisHomePage> {
  static const _capture = MethodChannel('prochess/screen_capture');
  static const _frames = EventChannel('prochess/screen_frames');

  Stream<Uint8List>? _frameStream;
  Uint8List? _latestFrame;
  String _status = 'Gotowy do przechwytywania';
  bool _capturing = false;

  Future<void> _startCapture() async {
    try {
      final granted = await _capture.invokeMethod<bool>('start') ?? false;
      if (!granted) {
        setState(() => _status = 'Nie przyznano zgody na przechwytywanie');
        return;
      }
      _frameStream ??= _frames.receiveBroadcastStream().map(
        (event) => Uint8List.fromList(List<int>.from(event as List)),
      );
      _frameStream!.listen((frame) {
        if (!mounted) return;
        setState(() => _latestFrame = frame);
      });
      setState(() {
        _capturing = true;
        _status = 'Przechwytywanie aktywne — oczekiwanie na klatkę';
      });
    } on PlatformException catch (error) {
      setState(() => _status = 'Błąd przechwytywania: ${error.message}');
    }
  }

  Future<void> _stopCapture() async {
    try {
      await _capture.invokeMethod<void>('stop');
    } on PlatformException catch (error) {
      setState(() => _status = 'Nie udało się zatrzymać: ${error.message}');
    }
    setState(() {
      _capturing = false;
      _status = 'Przechwytywanie zatrzymane';
    });
  }

  @override
  void dispose() {
    if (_capturing) {
      _capture.invokeMethod<void>('stop');
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ProChess V1')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('SCREEN CAPTURE',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(_status),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _capturing ? null : _startCapture,
                          icon: const Icon(Icons.screen_share),
                          label: const Text('Rozpocznij'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _capturing ? _stopCapture : null,
                          icon: const Icon(Icons.stop),
                          label: const Text('Zatrzymaj'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: _latestFrame == null
                  ? const Center(
                      child: Text('Podgląd przechwyconego ekranu pojawi się tutaj'),
                    )
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(_latestFrame!, fit: BoxFit.contain),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          const Text('Analiza pozycji',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Następny etap: wykrycie planszy 8×8, rozpoznanie figur, '
                'weryfikacja pozycji i zapis FEN. Dopiero zweryfikowany FEN '
                'zostanie przekazany do silników.',
              ),
            ),
          ),
          const Text('Silniki (interfejs planowany)'),
          const ListTile(
            leading: Icon(Icons.memory),
            title: Text('ProChess V1'),
            subtitle: Text('Oczekuje na moduł analizy'),
          ),
          const ListTile(
            leading: Icon(Icons.bolt),
            title: Text('Stockfish'),
            subtitle: Text('Oczekuje na integrację UCI'),
          ),
          const ListTile(
            leading: Icon(Icons.psychology),
            title: Text('Silnik 3 / ChatGPT / Claude'),
            subtitle: Text('Integracje będą konfigurowane osobno'),
          ),
        ],
      ),
    );
  }
}
