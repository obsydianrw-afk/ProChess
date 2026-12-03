import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:stockfish/stockfish.dart';

void main() => runApp(const ProChessApp());

class ProChessApp extends StatelessWidget {
  const ProChessApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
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

class AnalysisHomePage extends StatefulWidget {
  const AnalysisHomePage({super.key});

  @override
  State<AnalysisHomePage> createState() => _AnalysisHomePageState();
}

class _AnalysisHomePageState extends State<AnalysisHomePage> {
  final _fenController = TextEditingController(
    text: 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
  );
  final _picker = ImagePicker();
  Stockfish? _stockfish;
  StreamSubscription<String>? _engineSubscription;
  File? _screenshot;
  String _engineStatus = 'Silnik nieuruchomiony';
  String _analysis = '';
  String _captureStatus = 'Wybierz zapisany zrzut ekranu do analizy';
  bool _thinking = false;

  Future<void> _pickScreenshot() async {
    final file = await _picker.pickImage(source: ImageSource.gallery);
    if (file == null) return;
    setState(() {
      _screenshot = File(file.path);
      _captureStatus =
          'Zrzut wczytany. Automatyczne rozpoznawanie figur wymaga jeszcze modelu CV.';
    });
  }

  Future<void> _startStockfish() async {
    if (_stockfish != null) return;
    setState(() => _engineStatus = 'Uruchamianie Stockfisha…');
    try {
      final engine = Stockfish();
      if (engine == null) {
        setState(() => _engineStatus = 'Stockfish jest już uruchomiony');
        return;
      }
      _stockfish = engine;
      _engineSubscription = engine.stdout.listen((line) {
        if (!mounted) return;
        if (line.startsWith('info ')) {
          setState(() => _analysis = line);
        }
        if (line.startsWith('bestmove ')) {
          setState(() {
            _thinking = false;
            _analysis = '$line\n\nAnaliza zakończona.';
          });
        }
      });
      for (var i = 0; i < 80; i++) {
        if (engine.state.value == StockfishState.ready) break;
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      if (engine.state.value != StockfishState.ready) {
        throw StateError('Silnik nie osiągnął stanu ready');
      }
      engine.stdin = 'uci';
      engine.stdin = 'isready';
      setState(() => _engineStatus = 'Stockfish gotowy');
    } catch (error) {
      setState(() => _engineStatus = 'Błąd Stockfisha: $error');
    }
  }

  bool _isValidFen(String fen) {
    final parts = fen.trim().split(RegExp(r'\s+'));
    if (parts.length != 6) return false;
    final ranks = parts[0].split('/');
    if (ranks.length != 8) return false;
    for (final rank in ranks) {
      var squares = 0;
      for (final char in rank.split('')) {
        final empty = int.tryParse(char);
        if (empty != null && empty >= 1 && empty <= 8) {
          squares += empty;
        } else if ('prnbqkPRNBQK'.contains(char)) {
          squares++;
        } else {
          return false;
        }
      }
      if (squares != 8) return false;
    }
    return (parts[1] == 'w' || parts[1] == 'b') &&
        RegExp(r'^[KQkq-]+$').hasMatch(parts[2]) &&
        RegExp(r'^(?:[a-h][36]|-)$').hasMatch(parts[3]) &&
        int.tryParse(parts[4]) != null &&
        int.tryParse(parts[5]) != null;
  }

  Future<void> _analyse() async {
    final fen = _fenController.text.trim();
    if (!_isValidFen(fen)) {
      setState(() => _analysis = 'Nieprawidłowy FEN. Sprawdź 8 rzędów i pola FEN.');
      return;
    }
    await _startStockfish();
    final engine = _stockfish;
    if (engine == null || engine.state.value != StockfishState.ready) return;
    setState(() {
      _thinking = true;
      _analysis = 'Stockfish analizuje pozycję…';
    });
    engine.stdin = 'setoption name MultiPV value 3';
    engine.stdin = 'position fen $fen';
    engine.stdin = 'go depth 14';
  }

  @override
  void dispose() {
    _fenController.dispose();
    _engineSubscription?.cancel();
    _stockfish?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('ProChess V1'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Text(
                  _engineStatus,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('ZDJĘCIE / ZRZUT EKRANU',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text(_captureStatus),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _pickScreenshot,
                      icon: const Icon(Icons.image_search),
                      label: const Text('Wczytaj zrzut ekranu'),
                    ),
                    if (_screenshot != null) ...[
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(_screenshot!, fit: BoxFit.contain),
                      ),
                    ],
                    const SizedBox(height: 8),
                    const Text(
                      'Uwaga: obraz jest wczytywany lokalnie. Rozpoznawanie '
                      'szachownicy i figur przez model AI nie jest jeszcze '
                      'podłączone — nie będziemy zgadywać pozycji.',
                      style: TextStyle(color: Colors.orangeAccent),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('POZYCJA FEN',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _fenController,
                      minLines: 2,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        hintText: 'Wklej FEN pozycji do analizy',
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _thinking ? null : _analyse,
                      icon: const Icon(Icons.analytics),
                      label: Text(_thinking ? 'Analizuję…' : 'Analizuj Stockfishem'),
                    ),
                    const SizedBox(height: 12),
                    SelectableText(
                      _analysis.isEmpty ? 'Wyniki analizy pojawią się tutaj.' : _analysis,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text('SILNIKI', style: TextStyle(fontWeight: FontWeight.bold)),
            const Card(
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(Icons.memory, color: Colors.lightBlue),
                    title: Text('ProChess V1'),
                    subtitle: Text('Własny silnik — kolejny etap implementacji'),
                  ),
                  Divider(height: 1),
                  ListTile(
                    leading: Icon(Icons.bolt, color: Colors.green),
                    title: Text('Stockfish'),
                    subtitle: Text('Zintegrowany silnik UCI na urządzeniu'),
                  ),
                  Divider(height: 1),
                  ListTile(
                    leading: Icon(Icons.psychology, color: Colors.purple),
                    title: Text('Silnik 3 / ChatGPT / Claude'),
                    subtitle: Text('Wymagają osobnych silników lub kluczy API'),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}
