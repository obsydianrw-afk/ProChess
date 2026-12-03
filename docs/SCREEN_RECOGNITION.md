# Screen recognition roadmap

## Safe study workflow

ProChess V1 is being built for analysis of user-authorized screen captures, saved screenshots, and completed games. It must not provide move suggestions during an active rated/competitive online game.

## Pipeline

1. Android MediaProjection asks the user for explicit screen-capture permission.
2. Frames are delivered to the Flutter app through the `prochess/screen_frames` EventChannel.
3. Board localization finds the four board corners and rectifies the board to a square image.
4. The board is split into 64 square crops.
5. Piece recognition produces a candidate placement and confidence per square.
6. Chess legality checks validate the placement; uncertain squares are flagged for correction.
7. A validated position is serialized to FEN.
8. Analysis engines receive the FEN and return candidate moves and evaluations.
9. Candidate moves are drawn as colored arrows, respecting global and per-engine arrow limits.

## Current implementation status

- [x] Flutter app shell and capture controls
- [x] Flutter MethodChannel/EventChannel contract
- [ ] Android MediaProjection implementation and lifecycle service
- [ ] Board detection and perspective correction
- [ ] Piece recognition model
- [ ] FEN validation and manual correction UI
- [ ] UCI engine integration
- [ ] Arrow overlay and per-engine/global limits
- [ ] Tests on physical Android devices

## Important

A screen-capture permission prompt is required by Android. The app should show a clear indicator while capturing and stop capture immediately when the user requests it. No screen data should be uploaded unless the user explicitly enables a remote analysis feature.
