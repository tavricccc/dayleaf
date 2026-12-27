// Bundles the editor into public/js/editor.js, and what it only sometimes needs into public/js/editor/.
import { build } from "esbuild";
import { cp, mkdir, readFile, rm, writeFile } from "node:fs/promises";

// The menu of the tables only speaks English, and has no setting for that.
const MENU = [
  ["wt(\"Align left\")", "wt(\"靠左\")"],
  ["wt(\"Align center\")", "wt(\"置中\")"],
  ["wt(\"Align right\")", "wt(\"靠右\")"],
  ["`Add ${f(R) ?? \"\"} ${f(R) === \"row\" ? \"above\" : \"before\"}`", "(f(R) === \"row\" ? \"在上方加一列\" : \"在左邊加一欄\")"],
  ["`Add ${f(R) ?? \"\"} ${f(R) === \"row\" ? \"below\" : \"after\"}`", "(f(R) === \"row\" ? \"在下方加一列\" : \"在右邊加一欄\")"],
  ["`Move ${f(R) ?? \"\"} ${f(R) === \"row\" ? \"up\" : \"left\"}`", "(f(R) === \"row\" ? \"上移\" : \"左移\")"],
  ["`Move ${f(R) ?? \"\"} ${f(R) === \"row\" ? \"down\" : \"right\"}`", "(f(R) === \"row\" ? \"下移\" : \"右移\")"],
  ["`Duplicate ${f(R) ?? \"\"}`", "\"再製\""],
  ["`Delete ${f(R) ?? \"\"}`", "(f(R) === \"row\" ? \"刪除這一列\" : \"刪除這一欄\")"],
  ["wt(\"Align none\")", "wt(\"預設對齊\")"],
  ["`Clear ${f(R) ?? \"\"}`", "\"清空\""],
];
const translateTables = {
  name: "translate-tables",
  setup({ onLoad }) {
    onLoad({ filter: /codemirror-markdown-tables\.js$/ }, async ({ path }) => {
      let contents = await readFile(path, "utf8");
      for (const [from, to] of MENU) {
        if (!contents.includes(from)) throw new Error(`The table menu changed, translate it again: ${from}`);
        contents = contents.replace(from, () => to);
      }
      // How the library names its own changes, which it keeps to itself. See `isQuiet` in editor.js.
      if (!contents.includes("return e.annotation(ui);") || !contents.includes('ue("table.format")')) throw new Error("The events of the tables changed");
      contents += "\nexport const tableEvent = ui;";
      return { contents, loader: "js" };
    });
  },
};

await rm("public/js/editor", { recursive: true, force: true });
await rm("public/katex", { recursive: true, force: true });
await build({
  entryPoints: ["web/editor.js"], outdir: "public/js", chunkNames: "editor/[name]-[hash]",
  bundle: true, splitting: true, minify: true, format: "esm", target: "es2022", legalComments: "eof", plugins: [translateTables],
});

const katex = "node_modules/katex/dist";
const css = await readFile(`${katex}/katex.min.css`, "utf8");
await mkdir("public/katex/fonts", { recursive: true });
await writeFile("public/katex/katex.css", css.replace(/,url\([^)]+\.(?:woff|ttf)\) format\("[a-z]+"\)/g, ""));
await cp(`${katex}/fonts`, "public/katex/fonts", { recursive: true, filter: (path) => !/\.(woff|ttf)$/.test(path) });
await cp("node_modules/katex/LICENSE", "public/katex/LICENSE");
