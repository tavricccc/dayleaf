// Formulas between `$` and `$$`. KaTeX loads with the first one; the source shows while the caret is in it.
import { syntaxTree } from "@codemirror/language";
import { StateField } from "@codemirror/state";
import { Decoration, EditorView, WidgetType } from "@codemirror/view";

const INLINE = /(?<![\\$])\$(?![\s$])((?:\\.|[^\\$\n])*?[^\s\\$]|(?:\\.)+)\$(?![\d$])/g;
const BLOCK = /^[ \t]*\$\$([\s\S]+?)\$\$[ \t]*$/gm;

let katex;
function loadKatex() {
  if (!katex) {
    const style = document.createElement("link");
    Object.assign(style, { rel: "stylesheet", href: "/katex/katex.css" });
    document.head.append(style);
    katex = import("katex").then((module) => module.default);
  }
  return katex;
}

class Formula extends WidgetType {
  constructor(source, block) {
    super();
    Object.assign(this, { source, block });
  }
  eq(other) {
    return other.source === this.source && other.block === this.block;
  }
  toDOM(view) {
    const box = document.createElement(this.block ? "div" : "span");
    box.className = this.block ? "md-math is-block" : "md-math";
    const inner = document.createElement("span");
    inner.textContent = this.source;
    box.append(inner);
    loadKatex().then((library) => {
      library.render(this.source, inner, { displayMode: this.block, throwOnError: false, errorColor: "var(--danger)" });
      view.requestMeasure();
    }, () => {});
    return box;
  }
  ignoreEvent() {
    return false;
  }
}

export function* inlineMath(text, offset) {
  for (const match of text.matchAll(INLINE)) {
    const start = offset + match.index;
    yield { start, end: start + match[0].length, widget: new Formula(match[1], false) };
  }
}

function findBlocks(state) {
  const text = state.doc.toString();
  if (!text.includes("$$")) return [];
  return [...text.matchAll(BLOCK)]
    .map((match) => ({ from: match.index, to: match.index + match[0].length, source: match[1].trim() }))
    .filter(({ from, source }) => source && !/Code/.test(syntaxTree(state).resolveInner(from + 1, 1).name));
}

const draw = (state, blocks) => Decoration.set(blocks
  .filter(({ from, to }) => !state.selection.ranges.some((range) => range.from <= to && range.to >= from))
  .map(({ from, to, source }) => Decoration.replace({ widget: new Formula(source, true), block: true }).range(from, to)));

/** Formulas of whole lines. They replace line breaks, which only a state field may do. */
export const mathBlocks = StateField.define({
  create(state) {
    const blocks = findBlocks(state);
    return { blocks, shown: draw(state, blocks) };
  },
  update(value, tr) {
    const parsed = tr.docChanged || syntaxTree(tr.startState) !== syntaxTree(tr.state);
    if (!parsed && !tr.selection) return value;
    const blocks = parsed ? findBlocks(tr.state) : value.blocks;
    return blocks.length || value.blocks.length ? { blocks, shown: draw(tr.state, blocks) } : value;
  },
  provide: (field) => EditorView.decorations.from(field, ({ shown }) => shown),
});
