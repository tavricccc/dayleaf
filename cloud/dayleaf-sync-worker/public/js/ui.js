// Small helpers for building the page.

/** `h("button.quiet", { onclick, "aria-label": "…" }, "text", child)`; what is false or null is left out. */
export function h(tag, ...children) {
  const [name, ...classes] = tag.split(".");
  const el = document.createElement(name);
  if (classes.length) el.className = classes.join(" ");
  if (children[0]?.constructor === Object) {
    for (const [key, value] of Object.entries(children.shift())) {
      if (value === false || value == null) continue;
      if (key.startsWith("on")) el.addEventListener(key.slice(2), value);
      else if (key === "style" || key === "dataset") {
        for (const [k, v] of Object.entries(value)) key === "style" ? el.style.setProperty(k, v) : (el.dataset[k] = v);
      } else if (key in el && typeof value !== "string") el[key] = value;
      else if (key === "class") el.className = `${el.className} ${value}`.trim();
      else if (key === "value") el.value = value;
      else el.setAttribute(key, value === true ? "" : value);
    }
    if (name === "button" && !el.hasAttribute("type")) el.type = "button";
  } else if (name === "button") el.type = "button";
  el.append(...children.flat(9).filter((child) => child || child === 0));
  return el;
}

/** What each place showed last, so that its number rolls on from there when the page is drawn again. */
const shownNumbers = new Map();

/**
 * Writes the large number of `place` into `el`. Digits that differ from what stood there roll up, or
 * down when `order` (the number itself unless given) went down.
 */
export function rollNumber(el, place, value, order = value) {
  const before = shownNumbers.get(place);
  shownNumbers.set(place, { value, order });
  if (before?.value === value && el.textContent) return;
  const text = String(value);
  el.textContent = text;
  if (!before || before.value === value) return;
  const old = String(before.value).padStart(text.length).slice(-text.length);
  el.style.setProperty("--roll", order > before.order ? 1 : -1);
  el.replaceChildren(...[...text].map((digit, i) => (digit === old[i]
    ? digit
    : h("span.digit", { style: { "--at": i } },
      h("span.digit-in", digit),
      old[i] !== " " && h("span.digit-out", { "aria-hidden": "true" }, old[i])))));
  // Plain text again, unless it has moved on meanwhile.
  const last = el.lastChild;
  setTimeout(() => el.lastChild === last && (el.textContent = text), 700);
}

const SHAPES = {
  leaf: '<path d="M5 19c0-9 5-14 14.5-14C20 14 15 19.5 8 18.5M5 20.5c1-4 4-7.5 8.5-9.5"/>',
  calendar: '<rect x="4" y="5" width="16" height="15" rx="3.5"/><path d="M4 10h16M8.5 3v3.5M15.5 3v3.5"/>',
  tasks: '<circle cx="12" cy="12" r="8.2"/><path d="m8.5 12.3 2.5 2.5 4.7-5.2"/>',
  notes: '<path d="M7 3.8h7L19 8.8V17a3.2 3.2 0 0 1-3.2 3.2H7A3 3 0 0 1 4.8 17V6.8a3 3 0 0 1 3-3ZM8.5 12h7M8.5 15.8h4.5"/>',
  search: '<circle cx="11" cy="11" r="6.3"/><path d="m16 16 4 4"/>',
  settings: '<path d="M4 8h9m5 0h2M4 16h2m5 0h9"/><circle cx="15.5" cy="8" r="2.5"/><circle cx="8.5" cy="16" r="2.5"/>',
  plus: '<path d="M12 5v14M5 12h14"/>',
  more: '<path d="M6 12h.01M12 12h.01M18 12h.01" stroke-width="2.4"/>',
  back: '<path d="m14.5 6-6 6 6 6"/>',
  forward: '<path d="m9.5 6 6 6-6 6"/>',
  down: '<path d="m6 10 6 6 6-6"/>',
  send: '<path d="M12 19V5M6 11l6-6 6 6" stroke-width="1.8"/>',
  hash: '<path d="M9.5 4 7.5 20M16.5 4l-2 16M4.5 9h16M3.5 15h16"/>',
  expand: '<path d="M13.5 5H19v5.5M10.5 19H5v-5.5M19 5l-6 6M5 19l6-6"/>',
};

export function icon(name) {
  const box = document.createElement("span");
  box.className = "icon";
  box.innerHTML = `<svg viewBox="0 0 24 24" aria-hidden="true">${SHAPES[name]}</svg>`;
  return box;
}

const CHECK = '<svg viewBox="0 0 18 18" aria-hidden="true"><path d="m5 9.4 2.8 2.7L13 6.4"/></svg>';

export function checkbox(done, label, onToggle) {
  const box = h("button.check", { role: "checkbox", "aria-checked": String(done), "aria-label": label });
  box.innerHTML = CHECK;
  box.addEventListener("click", (event) => {
    event.stopPropagation();
    const next = box.getAttribute("aria-checked") !== "true";
    box.setAttribute("aria-checked", String(next));
    onToggle(next);
  });
  return box;
}

/** A line at the bottom that says what happened, and can take it back. */
export function notice(text, undo) {
  document.querySelector(".notice")?.remove();
  const box = h("div.notice", { role: "status" }, h("span", text),
    undo && h("button", { onclick: () => (box.remove(), undo()) }, "復原"));
  document.querySelector("[data-app]").append(box);
  setTimeout(() => {
    box.classList.add("is-leaving");
    setTimeout(() => box.remove(), 200);
  }, undo ? 6000 : 3200);
}

/** Menu below `anchor`. `items`: `{ text, run, danger }`, or `null` for a gap. */
export function menu(anchor, items) {
  const box = h("div.menu", { popover: "auto", role: "menu" },
    items.map((item) => item
      ? h("button", { role: "menuitem", class: item.danger && "is-danger", onclick: () => (box.hidePopover(), item.run()) }, item.text)
      : h("hr")));
  document.querySelector("[data-app]").append(box);
  box.addEventListener("toggle", (event) => event.newState === "closed" && box.remove());
  box.showPopover();
  const at = anchor.getBoundingClientRect();
  const { offsetWidth: w, offsetHeight: tall } = box;
  box.style.left = `${Math.max(8, Math.min(at.right - w, innerWidth - w - 8))}px`;
  const below = at.bottom + 6;
  box.style.top = `${below + tall > innerHeight - 8 ? Math.max(8, at.top - tall - 6) : below}px`;
  box.querySelector("button")?.focus({ preventScroll: true });
  box.addEventListener("keydown", (event) => {
    const step = { ArrowDown: 1, ArrowUp: -1 }[event.key];
    if (!step) return;
    event.preventDefault();
    const all = [...box.querySelectorAll("button")];
    all[(all.indexOf(document.activeElement) + step + all.length) % all.length].focus();
  });
}

/** Asks for one line, or only for a yes when `value` is undefined. Resolves to `null` when cancelled. */
export function ask({ title, detail, value, action, danger, options }) {
  return new Promise((resolve) => {
    let answer = null;
    const field = options
      ? h("select", options.map((option) => h("option", { value: option.value, selected: option.value === value }, option.text)))
      : value !== undefined && h("input", { value, "aria-label": title, autocomplete: "off" });
    const form = h("form", { method: "dialog", onsubmit: (event) => {
      event.preventDefault();
      answer = field ? field.value.trim() : true;
      if (answer || options) box.close();
    } },
    h("h2", title), detail && h("p", detail), field,
    h("div.row", h("button.quiet", { onclick: () => box.close() }, "取消"),
      h("button.main", { type: "submit", class: danger && "is-danger" }, action)));
    const box = h("dialog", { onclose: () => (box.remove(), resolve(answer)),
      onclick: (event) => event.target === box && box.close() }, form);
    document.querySelector("[data-app]").append(box);
    box.showModal();
    field?.select?.();
  });
}
