import { createRecognizer, resolveOrientation, placementToFen } from "@scoriiu/fenshot";
import * as ort from "onnxruntime-web";

ort.env.wasm.wasmPaths = "./ort/";
ort.env.wasm.numThreads = 1;
const recognizer = createRecognizer({
  modelUrl: "./models/chess-tiles-v2.onnx",
  wasmPaths: "./ort/",
});

window.proChessScan = async (dataUrl, turn = 'w') => {
  try {
    recognizer.warmUp();
    const image = new Image();
    image.src = dataUrl;
    await image.decode();
    const result = await recognizer.recognize(image);
    if (!result) {
      window.ProChess.postMessage(JSON.stringify({ ok: false, error: "Nie znaleziono szachownicy. Upewnij się, że cała plansza jest widoczna." }));
      return;
    }
    const oriented = resolveOrientation(result.placement);
    const fen = placementToFen(oriented.placement, turn);
    window.ProChess.postMessage(JSON.stringify({
      ok: true,
      fen,
      reliable: result.reliable,
      meanConfidence: result.meanConfidence,
      minConfidence: result.minConfidence,
      orientation: oriented.orientation,
      corners: result.corners,
    }));
  } catch (error) {
    window.ProChess.postMessage(JSON.stringify({ ok: false, error: String(error) }));
  }
};
