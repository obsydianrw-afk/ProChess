import { build } from "esbuild";
import { cp, mkdir } from "node:fs/promises";
import { join, resolve } from "node:path";

const root = resolve("..");
const out = join(root, "assets/chess_recognition");
const fenshotRoot = resolve("node_modules/@scoriiu/fenshot");
const ortDist = resolve("node_modules/onnxruntime-web/dist");
await mkdir(out, { recursive: true });
await mkdir(join(out, "models"), { recursive: true });
await mkdir(join(out, "ort"), { recursive: true });
await cp(resolve("index.html"), join(out, "index.html"));
await build({
  entryPoints: [resolve("scanner.js")],
  outfile: join(out, "scanner.bundle.js"),
  bundle: true,
  format: "iife",
  platform: "browser",
  target: ["es2020"],
});
await cp(join(fenshotRoot, "model/chess-tiles-v2.onnx"), join(out, "models/chess-tiles-v2.onnx"));
await cp(join(ortDist, "ort-wasm-simd.mjs"), join(out, "ort/ort-wasm-simd.mjs"));
await cp(join(ortDist, "ort-wasm-simd.wasm"), join(out, "ort/ort-wasm-simd.wasm"));
console.log("ProChess offline recognizer assets prepared.");
