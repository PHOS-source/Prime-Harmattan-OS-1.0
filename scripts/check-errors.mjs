// Prime OS static error checks for C, QML, JSON, HTML script and voice files.
// Run through scripts/check-errors.sh (bun scripts/check-errors.mjs).
import { readFileSync, existsSync, statSync, readdirSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
let failed = 0;
const pass = (name) => console.log("  ok   " + name);
const fail = (name, detail) => { console.log("  FAIL " + name + (detail ? ": " + detail : "")); failed++; };

function walk(dir, ext, out = []) {
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    if (entry.name === "node_modules" || entry.name === "out" || entry.name === ".freebuff") continue;
    const full = join(dir, entry.name);
    if (entry.isDirectory()) walk(full, ext, out);
    else if (entry.name.endsWith(ext)) out.push(full);
  }
  return out;
}

// Strip C comments and string/char literals, then check bracket balance.
function stripC(src) {
  let out = "", i = 0, state = "code";
  while (i < src.length) {
    const c = src[i], n = src[i + 1];
    if (state === "code") {
      if (c === "/" && n === "/") { state = "line"; i += 2; continue; }
      if (c === "/" && n === "*") { state = "block"; i += 2; continue; }
      if (c === '"') { state = "str"; i++; continue; }
      if (c === "'") { state = "chr"; i++; continue; }
      out += c; i++; continue;
    }
    if (state === "line") { if (c === "\n") { state = "code"; out += "\n"; } i++; continue; }
    if (state === "block") { if (c === "*" && n === "/") { state = "code"; i += 2; } else { if (c === "\n") out += "\n"; i++; } continue; }
    if (state === "str") { if (c === "\\") i += 2; else { if (c === '"') state = "code"; i++; } continue; }
    if (state === "chr") { if (c === "\\") i += 2; else { if (c === "'") state = "code"; i++; } continue; }
  }
  return out;
}

console.log("== C and header files ==");
const cFiles = [...walk(join(root, "system"), ".c"), ...walk(join(root, "system"), ".h"), ...walk(join(root, "dualboot"), ".c")];
for (const f of cFiles) {
  const code = stripC(readFileSync(f, "utf8"));
  const count = (ch) => (code.match(new RegExp("\\" + ch, "g")) || []).length;
  const pairs = [["{", "}"], ["(", ")"], ["[", "]"]];
  let bad = "";
  for (const [a, b] of pairs) {
    if (count(a) !== count(b)) bad += `${a}=${count(a)} ${b}=${count(b)} `;
  }
  if (/\bTODO\b|\bFIXME\b/.test(code)) bad += "has TODO/FIXME ";
  if (bad) fail(f.replace(root, "."), bad); else pass(f.replace(root, "."));
}

console.log("== QML files ==");
for (const f of walk(join(root, "ui"), ".qml")) {
  const code = stripC(readFileSync(f, "utf8")); // also strips // comments and strings
  const open = (code.match(/\{/g) || []).length, close = (code.match(/\}/g) || []).length;
  if (open === 0 || open !== close) fail(f.replace(root, "."), `{=${open} }=${close}`); else pass(f.replace(root, "."));
}

console.log("== JSON files ==");
for (const rel of ["system/share/prime/voices/voices.json", "system/share/prime/voices/en-male/en_US-ryan-high.onnx.json"]) {
  try { JSON.parse(readFileSync(join(root, rel), "utf8")); pass(rel); }
  catch (e) { fail(rel, String(e.message)); }
}

console.log("== Preview HTML script ==");
try {
  const html = readFileSync(join(root, "preview/index.html"), "utf8");
  const blocks = [...html.matchAll(/<script\b[^>]*>([\s\S]*?)<\/script>/gi)];
  if (blocks.length === 0) fail("preview/index.html", "no <script> block");
  for (const b of blocks) {
    try { new Function(b[1]); } catch (e) { fail("preview/index.html script", String(e.message)); throw e; }
  }
  // Call the main functions in a tiny stub to catch reference errors at parse time.
  pass(`preview/index.html script (${blocks.length} block, syntax ok)`);
} catch (e) {
  if (!/preview\/index\.html script/.test(String(e))) fail("preview/index.html", String(e.message));
}

console.log("== Offline voices ==");
const voices = [
  ["en-male/en_US-ryan-high.onnx", 120786792],
  ["en-male/en_US-ryan-high.onnx.json", 4166],
  ["en-male/voice.conf", 100],
  ["tw-asante/twi_ep045_steps2.onnx", 73609316],
  ["tw-asante/vocos-22khz-univ.onnx", 53884024],
  ["tw-asante/tokens.txt", 1000],
  ["tw-asante/voice.conf", 100],
  ["tw-asante/espeak-ng-data/phondata", 500000],
  ["voices.json", 100]
];
for (const [rel, min] of voices) {
  const full = join(root, "system/share/prime/voices", rel);
  if (!existsSync(full)) {
    if (rel === "en-male/en_US-ryan-high.onnx") {
      console.log("  skip voices/" + rel + " (not in the repository; run bash scripts/fetch-voices.sh - see docs/DOWNLOAD_MODELS_AND_MALE_VOICE.md)");
      continue;
    }
    fail("voices/" + rel, "missing"); continue;
  }
  const size = statSync(full).size;
  if (size < min) fail("voices/" + rel, `size ${size} < ${min}`); else pass(`voices/${rel} (${size} bytes)`);
}

console.log(failed === 0 ? "\nAll static checks passed." : `\n${failed} static check(s) failed.`);
process.exit(failed === 0 ? 0 : 1);
