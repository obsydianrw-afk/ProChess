import { build } from "esbuild";
import { cp, mkdir } from "node:fs/promises";
import { createRequire } from "node:module";
import { dirname, join, resolve } from "node:path";

const require = createRequire(import.meta.url);
const root = resolve("..");
const out = join(root, "assets/chess_recognition");
const fenshotEntry = require.resolve("@scoriiu/fenshot");
const fenshotRoot = resolve(dirname(fenshotEntry), "..");
const ortDist = dirname(require.resolve("onnxruntime-web"));
await mkdir(out, { recursive: true });
await mkdir(join(out, "models"), { recursive: true });
await mkdir(join(out, "ort"), { recursive: true });
await build({
  entryPoints: [resolve("scanner.js")],
  outfile: join(out, "scanner.bundle.js"),
  bundle: true,
  format: "iife",
  platform: "browser",
  target: ["es2020"],
});
await cp(join(fenshotRoot, "model/chess-tiles-v2.onnx"), join(out, "models/chess-tiles-v2.onnx"));
await cp(join(ortDist, "ort-wasm-simd-threaded.mjs"), join(out, "ort/ort-wasm-simd-threaded.mjs"));
await cp(join(ortDist, "ort-wasm-simd-threaded.wasm"), join(out, "ort/ort-wasm-simd-threaded.wasm"));
console.log("ProChess offline recognizer assets prepared.");
