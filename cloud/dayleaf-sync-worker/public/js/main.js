// The app: where someone is, what stands around the pages, the floating plus button + add panel, and shortcuts.
import { h, icon } from "./ui.js";
import * as store from "./store.js";
import { appendBlocks, isStamp, thoughtSource, thoughtsPath, timeIn, todayIn } from "./days.mjs";
import { INBOX, appendTask, taskSource } from "./tasks.mjs";
import { readTask } from "./words.mjs";
import * as pages from "./pages.js";

const app = document.querySelector("[data-app]");
const PLACES = [
  ["today", "今天", "leaf"],
  ["calendar", "日曆", "calendar"],
  ["tasks", "待辦", "tasks"],
  ["notes", "筆記", "notes"],
];

const parts = () => location.hash.slice(2).split("/").map((part) => {
  try {
    return decodeURIComponent(part);
  } catch {
    return part;
  }
});
const placeOf = ([name]) => ({ day: "today", note: "notes" })[name] ?? name;
const activeDay = () => {
  const [name, wanted] = parts();
  if (name === "day" && isStamp(wanted ?? "")) return wanted;
  return todayIn();
};

const side = h("aside.side");
const sheet = h("main.sheet");
const tabs = h("nav.tabs", { "aria-label": "主要導覽" });
const plusBtn = h("button.plus-btn", { "aria-label": "新增", onclick: () => openAdd() }, icon("plus"));
app.append(side, sheet, tabs, plusBtn);

let page = null;
let shown = "";
let addOpen = false;
let addOverlay = null;
/** Where each page was scrolled to, so that going back returns to the same place. */
const places = new Map();

function link([name, text, shape], current, count, phone = false) {
  return h("a", {
    href: `#/${name}`,
    "aria-label": phone ? text : undefined,
    "aria-current": current === name && "page",
  }, icon(shape), !phone && h("span.text", text), !phone && count > 0 && h("span.count.num", String(count)));
}

function drawAround() {
  const route = parts();
  const current = placeOf(route);
  const openTasks = store.tasks().filter((task) => !task.done).length;
  const recent = store.all().filter(({ path }) => pages.isOwnNote(path)).sort((a, b) => b.modified - a.modified).slice(0, 8);
  const status = { offline: "離線", saving: "", waiting: "", idle: "" }[store.syncStatus()];
  const list = h("div.scroll",
    recent.length > 0 && h("h2", "最近的筆記"),
    recent.map(({ path }) => h("a", {
      href: pages.toNote(path),
      "aria-current": route[0] === "note" && route.slice(1).join("/") === path && "page",
    }, h("span.text", store.nameOf(path)))));
  const at = side.querySelector(".scroll")?.scrollTop ?? 0;
  side.replaceChildren(
    h("a.find", { href: "#/search", "aria-current": current === "search" && "page" }, icon("search"), h("span.text", "搜尋")),
    h("nav", { "aria-label": "主要導覽" }, PLACES.map((place) => link(place, current, place[0] === "tasks" ? openTasks : 0))),
    list,
    h("div.foot",
      h("a", { href: "#/settings", "aria-current": current === "settings" && "page" }, icon("settings"), h("span.text", "設定")),
      status && h("span.state", status)),
  );
  list.scrollTop = at;
  tabs.replaceChildren(...PLACES.map((place) => link(place, current, 0, true)));
}

// ---------- Floating add panel

const escapeHtml = (text) => text.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));

function highlightAdd(text, kind, today) {
  if (!text) return "";
  if (kind !== "task") return escapeHtml(text);
  const read = readTask(text, today);
  let out = escapeHtml(text);
  // Highlight understood tags
  for (const tag of read.tags) {
    out = out.replace(new RegExp(`#${escapeHtml(tag).replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}(?=\\s|$)`, "g"), (m) => `<em>${m}</em>`);
  }
  // Highlight understood date keywords
  if (read.day) {
    out = out.replace(/(大後天|後天|明天|明日|今天|今日|今晚|(?:下)?(?:週|周|星期|禮拜)[一二三四五六日天]|@?\d{4}-\d{2}-\d{2}|\d{1,2}(?:\/|月)\d{1,2}日?)/, "<em>$1</em>");
  }
  return out;
}

function closeAdd() {
  if (!addOpen) return;
  addOpen = false;
  addOverlay?.forEach((el) => el.remove());
  addOverlay = null;
}

function openAdd(defaultKind) {
  if (addOpen) return closeAdd();
  const current = placeOf(parts());
  let kind = defaultKind ?? (current === "tasks" ? "task" : current === "notes" ? "note" : "thought");
  const names = { thought: "隨手記", task: "待辦", note: "筆記" };
  const placeholders = { thought: "想到什麼就寫下來", task: "要做什麼？可以寫「明天」或 #標籤", note: "寫下筆記標題…" };
  const order = ["thought", "task", "note"];

  const mirror = h("div.add-mirror", { "aria-hidden": "true" });
  const input = h("textarea.add-input", {
    rows: 2,
    "aria-label": names[kind],
    autocomplete: "off",
    value: sessionStorage.getItem("dayleaf.add") ?? "",
  });
  const dateInput = h("input.add-date-input", { type: "date", "aria-label": "日期" });
  const rightTools = h("span.add-right");
  const segButtons = order.map((k) => h("button.seg", {
    dataset: { t: k },
    "aria-pressed": String(k === kind),
    onclick: () => {
      kind = k;
      syncLook();
      input.focus();
    },
  }, names[k]));

  const syncLook = () => {
    const val = input.value;
    input.setAttribute("aria-label", `新增${names[kind]}`);
    segButtons.forEach((btn) => btn.setAttribute("aria-pressed", String(btn.dataset.t === kind)));
    mirror.innerHTML = val
      ? highlightAdd(val, kind, todayIn()) + (val.endsWith("\n") ? " " : "")
      : `<span class="add-ph">${placeholders[kind]}</span>`;
    rightTools.replaceChildren();
    if (kind === "task") {
      rightTools.append(
        h("button.add-tool", { "aria-label": "選擇日期", onclick: () => (dateInput.showPicker ? dateInput.showPicker() : dateInput.click()) }, icon("calendar")),
        h("button.add-tool", { "aria-label": "插入標籤", onclick: () => {
          const pos = input.selectionStart ?? input.value.length;
          const prefix = pos > 0 && !/\s/.test(input.value[pos - 1]) ? " #" : "#";
          input.setRangeText(prefix, pos, input.selectionEnd ?? pos, "end");
          sessionStorage.setItem("dayleaf.add", input.value);
          syncLook();
          input.focus();
        } }, icon("hash")),
      );
    } else if (kind === "note") {
      rightTools.append(
        h("button.add-tool", { "aria-label": "在完整視窗繼續", onclick: () => {
          const text = input.value.trim();
          sessionStorage.removeItem("dayleaf.add");
          closeAdd();
          pages.createFromText(text, parts()[0] === "notes" ? parts().slice(1).filter(Boolean).join("/") : "");
        } }, icon("expand")),
      );
    }
  };

  dateInput.addEventListener("change", () => {
    if (!dateInput.value) return;
    input.value = `${input.value.trim()} ${dateInput.value}`.trim();
    sessionStorage.setItem("dayleaf.add", input.value);
    syncLook();
    input.focus();
  });

  const submit = () => {
    const raw = input.value.trim();
    if (!raw) return;
    const day = activeDay();
    if (kind === "task") {
      const read = readTask(raw, todayIn());
      store.write(INBOX, appendTask(store.textOf(INBOX) ?? "", taskSource({ ...read, day: read.day ?? (placeOf(parts()) === "today" ? day : null) })));
      input.value = "";
      sessionStorage.removeItem("dayleaf.add");
      syncLook();
      input.focus();
    } else if (kind === "thought") {
      const path = thoughtsPath(day);
      store.write(path, appendBlocks(store.textOf(path) ?? "", thoughtSource(raw, timeIn())));
      input.value = "";
      sessionStorage.removeItem("dayleaf.add");
      syncLook();
      input.focus();
    } else {
      sessionStorage.removeItem("dayleaf.add");
      closeAdd();
      pages.createFromText(raw, parts()[0] === "notes" ? parts().slice(1).filter(Boolean).join("/") : "");
    }
  };

  input.addEventListener("input", () => {
    sessionStorage.setItem("dayleaf.add", input.value);
    syncLook();
  });
  input.addEventListener("keydown", (event) => {
    if (event.key === "Escape") {
      event.preventDefault();
      closeAdd();
    } else if (event.key === "Tab" && !event.shiftKey) {
      event.preventDefault();
      kind = order[(order.indexOf(kind) + 1) % order.length];
      syncLook();
    } else if (event.key === "Enter" && !event.shiftKey && !event.isComposing && kind !== "note") {
      event.preventDefault();
      submit();
    }
  });

  const dim = h("div.add-dim", { onclick: closeAdd });
  const panel = h("div.add-panel", { role: "dialog", "aria-label": "新增內容" },
    h("div.add-input-wrap", mirror, input),
    h("div.add-tools", segButtons, rightTools,
      h("button.send-btn", { "aria-label": "送出", onclick: submit }, icon("send"))),
    dateInput);

  syncLook();
  addOpen = true;
  addOverlay = [dim, panel];
  app.append(dim, panel);
  input.focus();
}

function show() {
  const route = parts();
  if (!route[0]) return location.replace("#/today");
  const key = location.hash;
  if (page && key !== shown) {
    places.set(shown, page.el.querySelector(".scroll")?.scrollTop ?? 0);
    page.leave?.();
  }
  shown = key;
  const make = pages[{ today: "today", day: "today", calendar: "calendar", tasks: "tasks", notes: "library", note: "note", search: "search", settings: "settings" }[route[0]] ?? "today"];
  page = make(route.slice(1));
  sheet.replaceChildren(page.el);
  const scroller = page.el.querySelector(".scroll");
  if (scroller && places.has(key)) scroller.scrollTop = places.get(key);
  page.entered?.();
  document.title = page.title ? `${page.title} · Dayleaf` : "Dayleaf";
  drawAround();
}

addEventListener("hashchange", show);
store.onChange((paths) => {
  drawAround();
  if (paths) page?.update?.(paths);
});

app.addEventListener("focusin", (event) => app.classList.toggle("is-typing", event.target.matches("input:not([type=date]), textarea, [contenteditable=true]")));
app.addEventListener("focusout", () => app.classList.remove("is-typing"));

addEventListener("keydown", (event) => {
  const mod = event.ctrlKey || event.metaKey;
  if (mod && !event.shiftKey && !event.altKey) {
    const key = event.key.toLowerCase();
    if (key === "k" || key === "p") location.hash = "#/search";
    else if (["1", "2", "3", "4"].includes(key)) location.hash = `#/${PLACES[key - 1][0]}`;
    else if (key === "s") store.flush();
    else return;
    event.preventDefault();
    return;
  }
  if (event.target.closest("input, textarea, select, [contenteditable=true], dialog, [popover], .add-panel")) return;
  if (event.key === "n") {
    event.preventDefault();
    openAdd();
    return;
  }
  page?.key?.(event);
});

// The day changes while the app stays open.
let day = todayIn();
setInterval(() => {
  if (todayIn() === day) return;
  day = todayIn();
  if (parts()[0] === "today" && !document.activeElement?.closest(".editor, .add-panel")) show();
}, 20_000);

await store.start();
show();
