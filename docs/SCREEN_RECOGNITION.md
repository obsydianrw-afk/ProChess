# ProChess V1 — recognition and engine status

## Implemented in this branch
- Local image selection for importing a saved screenshot.
- Stockfish Flutter FFI dependency and UCI startup.
- FEN input with structural validation.
- Stockfish MultiPV analysis request (three principal variations) at depth 14.
- Analysis output and best-move display.

## Not implemented yet
- Android live screen capture / MediaProjection.
- Chessboard localization and perspective correction.
- Piece-recognition model. Imported screenshots are displayed, not automatically interpreted.
- FEN generation from an image and confidence-based square correction.
- ProChess V1 search engine and third independent engine.
- ChatGPT / Claude integrations. These require the user's own API credentials and a secure backend; API keys must never be embedded in the APK.

## Recognition plan
A genuine chess-piece recognizer needs a trained model or a verified template dataset. Generic image heuristics are not reliable enough to infer a board state. The app must not silently invent a FEN from an uncertain image. The next implementation step is board localization, square extraction, model inference, and a 64-square correction screen.

## Intended use
Analysis of saved screenshots, study positions, and completed games. No move assistance during an active rated online game.
