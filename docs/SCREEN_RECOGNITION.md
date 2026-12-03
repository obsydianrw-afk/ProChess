# ProChess V1 — screenshot recognition

## Implemented in this branch

- Select a saved screenshot from the Android gallery.
- Run the Fenshot chessboard detector and 13-class tile CNN locally in Android WebView using ONNX Runtime Web.
- Bundle the 1.3 MB ONNX model and WebAssembly runtime into the APK; recognition does not upload the image or require a network connection.
- Detect the board, classify its 64 squares, estimate orientation, and compose a FEN.
- Show mean and minimum tile confidence. Low-confidence results are explicitly marked as needing correction instead of being presented as reliable.
- Send the recognized FEN directly to the existing Stockfish analysis flow.
- Keep manual FEN entry available as a fallback.

## Recognition limitations

- The recognizer targets 2D, approximately axis-aligned screenshots and diagrams. Physical boards, 3D boards with perspective/overhanging pieces, partially hidden boards, and unusual themes may fail.
- A screenshot cannot reveal the full game state. The generated FEN uses White to move by default, infers castling rights from the current king/rook squares, and uses neutral en-passant and move counters. Verify these fields before relying on engine analysis.
- A confidence score is a per-tile model score, not a guarantee that the complete position is correct. Always review the FEN, especially when the app marks the scan as uncertain.
- Live Android screen capture / MediaProjection and continuous board tracking are not implemented. The current flow imports a saved screenshot.
- The recognizer is intended for study positions, puzzles, and completed games—not for assistance during active rated online games.

## Third-party recognition component

The bundled recognition pipeline uses `@scoriiu/fenshot` and `onnxruntime-web`. Fenshot is MIT-licensed. Its model and WebAssembly assets are copied into Flutter assets by `recognizer/build.mjs` during the Android GitHub Actions build. See the upstream project for its model details and limitations: https://github.com/scoriiu/fenshot

## Still to do

- Add a 64-square correction editor for uncertain scans.
- Add an explicit side-to-move selector and editable castling rights.
- Implement Android live screen capture / MediaProjection if needed.
- Implement the ProChess V1 search engine and another independent chess engine.
- ChatGPT / Claude integrations require API credentials and a secure backend; API keys must never be embedded in the APK.
