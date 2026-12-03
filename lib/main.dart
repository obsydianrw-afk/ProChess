import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:stockfish/stockfish.dart';
import 'package:webview_flutter/webview_flutter.dart';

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
  late final WebViewController _recognizerController;
  Stockfish? _stockfish;
  StreamSubscription<dynamic>? _screenFramesSubscription;
  bool _liveCapture = false;
  bool _liveScanBusy = false;
  String _sideToMove = 'w';
  String? _lastLivePlacement;
  String? _lastAnalyzedFen;
  int _analysisRequestId = 0;
  StreamSubscription<String>? _engineSubscription;
  File? _screenshot;
  String? _pendingImageData;
  String _engineStatus = 'Silnik nieuruchomiony';
  String _analysis = '';
  String _captureStatus = 'Wczytaj zrzut ekranu z widoczną szachownicą.';
  String _recognitionDetails = '';
  bool _recognizerLoaded = false;
  bool _recognizing = false;
  bool _thinking = false;

  @override
  void initState() {
    super.initState();
    _recognizerController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'ProChess',
        onMessageReceived: _handleRecognitionMessage,
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            _recognizerLoaded = true;
            final pending = _pendingImageData;
            if (pending != null) {
              _pendingImageData = null;
              _runRecognition(pending);
            }
          },
        ),
      );
    _screenFramesSubscription = const EventChannel('prochess/screen_frames').receiveBroadcastStream().listen(_handleScreenFrame, onError: (Object error) { if (mounted) setState(() => _captureStatus = 'Błąd przechwytywania: $error'); });
    _loadRecognizer();
  }

  Future<void> _loadRecognizer() async {
    try {
      await _recognizerController.loadFlutterAsset(
        'assets/chess_recognition/index.html',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _captureStatus = 'Nie udało się uruchomić modułu rozpoznawania: $error';
      });
    }
  }

  void _handleScreenFrame(dynamic event) {
    if (!mounted) return;
    if (event is Map) {
      final type = event['type']?.toString();
      if (type == 'status' || type == 'error') setState(() { _captureStatus = event['message']?.toString() ?? 'Przechwytywanie ekranu'; if (_captureStatus.contains('zatrzymane')) _liveCapture = false; });
      return;
    }
    if (event is! Uint8List || _liveScanBusy || _recognizing) return;
    _liveScanBusy = true;
    final dataUrl = 'data:image/jpeg;base64,' + base64Encode(event);
    if (_recognizerLoaded) { _runRecognition(dataUrl); } else { _pendingImageData = dataUrl; }
  }

  Future<void> _startLiveCapture() async {
    try {
      final started = await const MethodChannel('prochess/screen_capture').invokeMethod<bool>('start');
      if (!mounted) return;
      setState(() { _liveCapture = started == true; _captureStatus = _liveCapture ? 'Obserwowanie aktywne. Otwórz Chess.com lub Lichess; plansza będzie odczytywana co około 2 sekundy.' : 'Nie udzielono zgody na przechwytywanie ekranu.'; });
    } catch (error) { if (mounted) setState(() => _captureStatus = 'Nie można uruchomić obserwowania: $error'); }
  }

  Future<void> _stopLiveCapture() async {
    try { await const MethodChannel('prochess/screen_capture').invokeMethod<bool>('stop'); }
    finally { if (mounted) setState(() { _liveCapture = false; _liveScanBusy = false; _captureStatus = 'Obserwowanie ekranu zatrzymane.'; }); }
  }
  Future<void> _pickScreenshot() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 95,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final extension = file.name.toLowerCase().split('.').last;
    final mime = extension == 'png' ? 'image/png' : extension == 'webp' ? 'image/webp' : 'image/jpeg';
    final dataUrl = 'data:$mime;base64,${base64Encode(bytes)}';
    setState(() {
      _screenshot = File(file.path);
      _recognitionDetails = '';
      _captureStatus = 'Analizuję obraz lokalnie na urządzeniu…';
      _recognizing = true;
    });
    if (_recognizerLoaded) {
      await _runRecognition(dataUrl);
    } else {
      _pendingImageData = dataUrl;
    }
  }

  Future<void> _runRecognition(String dataUrl) async {
    try {
      await _recognizerController.runJavaScript(
        'window.proChessScan(' + jsonEncode(dataUrl) + ', ' + jsonEncode(_sideToMove) + ');',
      );
    } catch (error) {
      _liveScanBusy = false;
      if (!mounted) return;
      setState(() {
        _recognizing = false;
        _captureStatus = 'Błąd rozpoznawania: $error';
      });
    }
  }

  void _handleRecognitionMessage(JavaScriptMessage message) {
    if (!mounted) return;
    _liveScanBusy = false;
    try {
      final result = jsonDecode(message.message) as Map<String, dynamic>;
      if (result['ok'] != true) {
        setState(() {
          _recognizing = false;
          _captureStatus = result['error']?.toString() ??
              'Nie udało się odczytać szachownicy.';
        });
        return;
      }
      var fen = result['fen'] as String;
      final reliable = result['reliable'] == true;
      if (reliable && _liveCapture) {
        final fields = fen.split(' ');
        if (_lastLivePlacement != null && fields[0] != _lastLivePlacement) {
          _sideToMove = _sideToMove == 'w' ? 'b' : 'w';
          fields[1] = _sideToMove;
          fen = fields.join(' ');
        }
        _lastLivePlacement = fields[0];
      }
      final mean = ((result['meanConfidence'] as num?) ?? 0).toDouble();
      final minimum = ((result['minConfidence'] as num?) ?? 0).toDouble();
      final shouldAutoAnalyse = reliable && _liveCapture && fen != _lastAnalyzedFen;
      setState(() {
        _recognizing = false;
        if (reliable) _fenController.text = fen;
        _captureStatus = reliable ? (_liveCapture ? 'Pozycja odczytana na żywo. Po kolejnym ruchu FEN zostanie odświeżony.' : 'Rozpoznano szachownicę. Sprawdź stronę na ruchu i prawa roszady.') : 'Odczyt niepewny. Nie aktualizuję FEN.';
        _recognitionDetails =
            'Pewność średnia: ${(mean * 100).toStringAsFixed(1)}% · '
            'najsłabsze pole: ${(minimum * 100).toStringAsFixed(1)}% · '
            'widok: ${result['orientation'] ?? 'biały od dołu'}';
      });
      if (shouldAutoAnalyse) unawaited(_analyse());
    } catch (error) {
      setState(() {
        _recognizing = false;
        _captureStatus = 'Nieprawidłowa odpowiedź modułu rozpoznawania: $error';
      });
    }
  }

  Future<void> _startStockfish() async {
    final existing = _stockfish;
    if (existing != null) {
      for (var i = 0; i < 80; i++) {
        if (existing.state.value == StockfishState.ready) return;
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      throw StateError('Stockfish nie osiągnął stanu ready');
    }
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
    final requestId = ++_analysisRequestId;
    final fen = _fenController.text.trim();
    if (!_isValidFen(fen)) {
      setState(() => _analysis = 'Nieprawidłowy FEN. Sprawdź 8 rzędów i pola FEN.');
      return;
    }
    await _startStockfish();
    if (requestId != _analysisRequestId) return;
    final engine = _stockfish;
    if (engine == null || engine.state.value != StockfishState.ready) return;
    final wasThinking = _thinking;
    if (wasThinking) engine.stdin = 'stop';
    setState(() {
      _thinking = true;
      _analysis = 'Stockfish analizuje pozycję…';
    });
    _lastAnalyzedFen = fen;
    engine.stdin = 'setoption name MultiPV value 3';
    engine.stdin = 'position fen $fen';
    engine.stdin = 'go depth 14';
  }

  @override
  void dispose() {
    _fenController.dispose();
    _engineSubscription?.cancel();
    _screenFramesSubscription?.cancel();
    if (_liveCapture) { const MethodChannel('prochess/screen_capture').invokeMethod<void>('stop'); }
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
        body: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('ROZPOZNAWANIE SZACHOWNICY',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text(_captureStatus),
                        if (_recognitionDetails.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(_recognitionDetails,
                              style: const TextStyle(color: Colors.lightBlueAccent)),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(child: FilledButton.icon(
                              onPressed: _liveCapture ? null : _startLiveCapture,
                              icon: const Icon(Icons.screen_share),
                              label: const Text('Obserwuj ekran na żywo'),
                            )),
                            const SizedBox(width: 8),
                            IconButton.filledTonal(
                              onPressed: _liveCapture ? _stopLiveCapture : null,
                              icon: const Icon(Icons.stop),
                              tooltip: 'Zatrzymaj obserwowanie',
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Android poprosi o zgodę na udostępnianie ekranu i pokaże stałe powiadomienie. '
                          'Po udzieleniu zgody możesz przejść do Chess.com lub Lichess. '
                          'ProChess odczytuje ekran lokalnie co około 2 sekundy.',
                          style: TextStyle(color: Colors.lightBlueAccent),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _recognizing ? null : _pickScreenshot,
                          icon: const Icon(Icons.document_scanner),
                          label: Text(_recognizing
                              ? 'Rozpoznaję…'
                              : 'Wczytaj i rozpoznaj zrzut ekranu'),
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
                          'Rozpoznawanie działa lokalnie i offline. Zrzut ekranu nie jest wysyłany na serwer. '
                          'Obraz nie zawiera informacji o ruchu, historii ani prawach roszady — sprawdź je przed analizą.',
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
                            hintText: 'Rozpoznany FEN lub wklej własny',
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Text('Na ruchu:'),
                            const SizedBox(width: 12),
                            DropdownButton<String>(
                              value: _sideToMove,
                              items: const [
                                DropdownMenuItem(value: 'w', child: Text('Białe')),
                                DropdownMenuItem(value: 'b', child: Text('Czarne')),
                              ],
                              onChanged: (value) {
                                if (value != null) setState(() => _sideToMove = value);
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _thinking || _recognizing ? null : _analyse,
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
            Positioned(
              left: 0,
              top: 0,
              width: 1,
              height: 1,
              child: WebViewWidget(controller: _recognizerController),
            ),
          ],
        ),
      );
}
