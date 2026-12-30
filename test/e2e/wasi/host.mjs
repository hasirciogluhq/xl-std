// Runs a WASI preview 1 module in Node: node --no-warnings host.mjs MODULE.wasm DIRECTORY [ARGUMENTS]
// The module sees DIRECTORY as `/` and an empty directory of its own as `/tmp`. The exit status is that of the module; a trap is 250.
import { mkdirSync, mkdtempSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { WASI } from "node:wasi";

const [image, directory, ...rest] = process.argv.slice(2);
mkdirSync(directory, { recursive: true });
const temporary = mkdtempSync(join(tmpdir(), "xl-std-wasi-"));
process.on("exit", () => rmSync(temporary, { recursive: true, force: true }));

const wasi = new WASI({
  version: "preview1",
  returnOnExit: true,
  args: ["program", ...rest],
  env: { HOME: "/home", XL_EMPTY: "", XL_SET: "a=b" },
  preopens: { "/": directory, "/tmp": temporary },
});
try {
  const { instance } = await WebAssembly.instantiate(readFileSync(image), wasi.getImportObject());
  process.exitCode = wasi.start(instance);
} catch (e) {
  console.error(e.stack);
  process.exitCode = 250;
}
