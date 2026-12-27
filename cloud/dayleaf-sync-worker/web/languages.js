// Colours for code blocks. The grammars are a file of their own, which loads with the first code block.
import { LanguageDescription } from "@codemirror/language";

const language = (name, alias = []) =>
  LanguageDescription.of({ name, alias, load: () => import("./grammars.js").then(({ grammars }) => grammars[name]()) });

export const codeLanguages = [
  language("javascript", ["js", "mjs", "jsx"]),
  language("typescript", ["ts", "tsx"]),
  language("python", ["py"]),
  language("cpp", ["c", "c++", "h", "hpp", "arduino", "ino"]),
  language("java"),
  language("csharp", ["cs", "c#"]),
  language("kotlin", ["kt"]),
  language("swift"),
  language("rust", ["rs"]),
  language("go", ["golang"]),
  language("json", ["jsonc"]),
  language("css"),
  language("html", ["xml", "svg", "vue"]),
  language("sql"),
  language("shell", ["sh", "bash", "zsh", "console"]),
  language("powershell", ["ps1", "pwsh"]),
  language("yaml", ["yml"]),
  language("toml"),
];
