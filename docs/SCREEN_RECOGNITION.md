# ProChess V1 — board recognition and live capture

## Implemented in this branch

- Select a saved screenshot from the Android gallery.
- Run the Fenshot chessboard detector and 13-class tile CNN locally in Android WebView using ONNX Runtime Web.
- Bundle the 1.3 MB ONNX model and single-threaded WebAssembly runtime into the APK.
- Detect the board, classify its 64 squares, estimate orientation, and compose a FEN.
- Show mean and minimum tile confidence. Low-confidence results are not silently accepted.
- Send recognized FEN positions to the existing Stockfish analysis flow.
- Android live screen capture through MediaProjection, with an explicit Android consent dialog and persistent foreground notification.
- Stream a reduced JPEG frame to Flutter approximately every 1.8 seconds; scan frames locally and refresh the FEN when a reliable board position is found.
- Track board changes and toggle the side to move after a detected move. The side to move can also be selected manually.
- Keep manual FEN entry and screenshot import available.

## Privacy and permission behavior

- Screen capture is opt-in. Android displays its own system permission prompt; ProChess cannot bypass it.
- A persistent Android foreground-service notification remains visible while capture is active. The user can stop capture in ProChess or from Android system controls.
- Frames are processed on the device. They are not uploaded to a ProChess server.
- Capture ends when the user stops it or Android revokes the MediaProjection session.

## Important limitations

- The recognizer targets 2D, approximately axis-aligned screenshots and diagrams. Physical boards, 3D piece sets with perspective overhang, partial boards, protected/blanked content, and unusual themes may fail.
- The recognizer updates only when a reliable board is visible in the captured frame. It is not a guaranteed game-state feed.
- A screenshot cannot reveal move history, en-passant rights, clocks, or actual castling history. FEN castling rights are inferred from king/rook home squares and move counters use neutral defaults.
- Side-to-move is initialized from the app's selection and toggled when a changed board is detected. If multiple moves happen between readable frames, or a move animation is captured, verify the FEN manually.
- Confidence scores are per-tile model scores, not a guarantee that the complete position is correct. Always review uncertain scans before engine analysis.
- The capture API is Android-only. iOS system-wide screen capture is not implemented.
- Use live observation for bot games, puzzles, training, and analysis—not to obtain assistance during active rated human games.

## Third-party recognition component

The bundled recognition pipeline uses `@scoriiu/fenshot` and `onnxruntime-web`. Fenshot is MIT-licensed. Its model and WebAssembly assets are copied into Flutter assets by `recognizer/build.mjs` during the Android GitHub Actions build. See https://github.com/scoriiu/fenshot

## Still to do

- Add a 64-square correction editor for uncertain scans.
- Add a stronger move-state tracker using consecutive position diffs and move legality.
- Test the full MediaProjection and recognition flow on physical Android devices and different Chess.com/Lichess themes.
- Implement the ProChess V1 search engine and another independent chess engine.
- ChatGPT / Claude integrations require API credentials and a secure backend; API keys must never be embedded in the APK.
