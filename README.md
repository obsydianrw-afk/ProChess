# ProChess V1

ProChess is an open-source Flutter chess study and analysis app.

## Current branch: Android live board observation

- Import a saved screenshot from the device gallery.
- Detect a 2D chessboard in a screenshot and classify its 64 squares with the bundled Fenshot ONNX model.
- Generate a FEN and show recognition confidence.
- Start Android MediaProjection screen sharing with explicit Android consent and a persistent foreground notification.
- Read a reduced screen frame locally about every 1.8 seconds and refresh the FEN when a reliable chessboard position is found.
- Track board changes to toggle the side to move; allow manual side-to-move selection.
- Enter or correct a FEN manually.
- Run Stockfish on-device using UCI and request three principal variations.
- GitHub Actions builds the offline recognizer assets, generates the Android platform scaffold, runs Flutter analysis, builds a release APK, and uploads it as an artifact.

## Important status and limitations

Live capture is Android-only and requires the user to approve Android's screen-sharing prompt. A persistent notification is shown while capture is active. Frames are processed locally and are not uploaded to a server.

The recognizer is intended for 2D, approximately axis-aligned chessboard screenshots. It may fail on 3D perspective boards, partial boards, protected content, or unusual themes. A screenshot cannot reveal move history, en-passant rights, clocks, or actual castling history. Side-to-move tracking toggles when a changed position is detected; verify the FEN if multiple moves occur between readable frames or a move animation is captured.

Use live observation for bot games, puzzles, training, and analysis—not to obtain assistance during active rated human games.

ChatGPT and Claude require separate API credentials and a secure backend. Never put API keys directly in the APK. The custom ProChess V1 search engine and another independent engine are still future work.

## Build

GitHub Actions builds the recognizer assets and Android APK. Locally:

```bash
cd recognizer
npm install
npm run build
cd ..
flutter pub get
flutter analyze
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`.
