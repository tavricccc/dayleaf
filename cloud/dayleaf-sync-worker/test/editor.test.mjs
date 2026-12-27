// The bundled files of the editor: what they load must be there and served by the app itself.
import assert from "node:assert/strict";
import { existsSync, readFileSync, readdirSync } from "node:fs";
import { test } from "node:test";

const root = new URL("../public/", import.meta.url);
const read = (path) => readFileSync(new URL(path, root), "utf8");

test("every part of the editor is there, and none is left over", () => {
  const parts = readdirSync(new URL("js/editor/", root));
  const sources = [read("js/editor.js"), ...parts.map((part) => read(`js/editor/${part}`))].join("\n");
  for (const part of parts) assert.ok(sources.includes(`/${part}`), `${part} is not used`);
  for (const [, part] of read("js/editor.js").matchAll(/"\.\/editor\/([^"]+\.js)"/g)) assert.ok(parts.includes(part), part);
});

test("the fonts of formulas come from the app", () => {
  const urls = [...read("katex/katex.css").matchAll(/url\(([^)]+)\)/g)].map(([, url]) => url);
  assert.ok(urls.length > 10);
  for (const url of urls) assert.ok(existsSync(new URL(`katex/${url}`, root)), url);
});
