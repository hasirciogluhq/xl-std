// The page of page.xl, in Node: node page.mjs MODULE.wasm
// It uses only what a browser has too. A check that fails throws.
import { deepStrictEqual as same, ok, throws } from "node:assert";
import { readFileSync } from "node:fs";

let page;
let said = "";
const bytes = (at, n) => new Uint8Array(page.memory.buffer, at, n);
const imports = {
  page: {
    write: (at, n) => { said += new TextDecoder().decode(bytes(at, n)); },
    now: () => Date.now(),
    random: (at, n) => { crypto.getRandomValues(bytes(at, n)); },
  },
};
const module = new WebAssembly.Module(readFileSync(process.argv[2]));
ok(WebAssembly.Module.imports(module).every((i) => i.module === "page"), "the stdlib imports nothing itself");
page = new WebAssembly.Instance(module, imports).exports;
ok(!("memcpy" in page), "an export of the stdlib is none of the program");
page._initialize();

const heard = () => {
  const text = said;
  said = "";
  return text;
};
const count = (text) => {
  const data = new TextEncoder().encode(text);
  const at = page.take(data.length);
  bytes(at, data.length).set(data);
  return page.count(at, data.length);
};
same(count("ğ b ğ c ğ"), 3);
same(heard(), "5 words, 3 different\n");
same(count("d ğ"), 4);
same(heard(), "2 words, 4 different\n");

same([page.caught(1), page.caught(7)], [2, -1]);
same(heard(), "caught\n");
throws(() => page.uncaught(7), WebAssembly.RuntimeError);
ok(heard().startsWith("panic: "), "the panic reaches the console");
same(page.uncaught(2), 3);

same(page.system(), 0);
ok(page.memory.buffer.byteLength < 32 << 20, `the memory has ${page.memory.buffer.byteLength} bytes`);
console.log("page ok");
