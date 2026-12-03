# ProChess V1

ProChess is an open-source Flutter chess study and analysis app.

## Current branch: screen capture and engine foundation

- Import a saved screenshot from the device gallery.
- Enter a chess position as FEN.
- Run Stockfish on-device using UCI and request three principal variations.
- Validate the basic FEN structure before sending it to the engine.
- GitHub Actions generates the Android platform scaffold, runs Flutter analysis, builds a release APK, and uploads it as an artifact.

## Important status

Screenshot import is implemented, but automatic chessboard localization and piece recognition are **not implemented yet**. The app does not pretend to infer a board from pixels without a trained model. Live Android screen capture (MediaProjection), a chess-piece recognition model, and a correction UI remain future work.

ChatGPT and Claude require separate API credentials and a secure backend. Never put API keys directly in the APK.

## Build

The workflow creates the Android platform scaffold and builds the APK. Locally, after creating the Android platform once:

```bash
flutter pub get
flutter analyze
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`.
