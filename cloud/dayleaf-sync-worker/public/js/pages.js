// The pages of the app. Each returns { el, title, update(paths), entered(), leave(), key(event) }.
import { createEditor } from "./editor.js";
import { ask, checkbox, h, icon, menu, notice, rollNumber } from "./ui.js";
import * as store from "./store.js";
import { addDays, dayOf, diaryPath, isStamp, parseThoughts, removeThought, replaceThought, thoughtsPath, todayIn, weekday } from "./days.mjs";
import { INBOX, appendTask, removeTask, replaceTask, setDone, taskSource } from "./tasks.mjs";
import { dateName, dayName, readTask, weekdayName } from "./words.mjs";

export const toNote = (path) => `#/note/${path.split("/").map(encodeURIComponent).join("/")}`;
const toDay = (day) => (day === todayIn() ? "#/today" : `#/day/${day}`);
const open = (path) => (location.hash = dayOf(path)?.part === "diary" ? toDay(dayOf(path).day) : toNote(path));
const isNote = (path) => /\.(md|markdown|txt|typ)$/i.test(path);
export const isOwnNote = (path) => isNote(path) && !dayOf(path) && path !== INBOX;

/** Finds the note that `[[name]]` or a relative link means. */
function resolve(target, from) {
  const name = target.split("#")[0].trim();
  if (!name) return null;
  const ends = [name, `${name}.md`];
  const near = store.folderOf(from);
  for (const end of ends) {
    for (const path of [near && `${near}/${end}`, end]) if (path && store.exists(clean(path))) return clean(path);
  }
  return store.all().map((note) => note.path).find((path) => ends.some((end) => path.endsWith(`/${end}`))) ?? null;
}
function clean(path) {
  const parts = [];
  for (const part of path.split("/")) part === ".." ? parts.pop() : part !== "." && parts.push(part);
  return parts.join("/");
}

/** An editor for the note at `path`, which may not exist yet. */
function noteEditor(parent, path, options = {}) {
  return createEditor(parent, store.textOf(path) ?? "", {
    ...options,
    onChange(text) {
      if (text || store.exists(path)) store.write(path, text);
      options.onText?.(text);
    },
    onOpen({ note, link }) {
      if (link && /^(https?:|mailto:)/i.test(link)) return window.open(link, "_blank", "noopener");
      const target = resolve(decodeURIComponent(note ?? link ?? ""), path);
      if (target) open(target);
      else if (note) create(note.replace(/#.*$/, ""), store.folderOf(path));
    },
    picture(source) {
      if (/^https?:/i.test(source)) return source;
      const name = clean(source);
      const near = clean(`${store.folderOf(path)}/${source}`).replace(/^\//, "");
      const file = store.files.find((file) => file.path === near || file.path === name)
        ?? store.files.find((file) => file.path.endsWith(`/${name}`));
      return store.fileURL(file?.path ?? near);
    },
    async onFiles(list) {
      const depth = path.split("/").length - 1;
      try {
        const paths = [];
        for (const file of list) paths.push(await store.addPicture(file));
        return paths.map((picture) => `![](<${"../".repeat(depth)}${picture}>)`).join("\n\n");
      } catch (error) {
        notice(`圖片沒有存進去：${error.message}`);
        return "";
      }
    },
  });
}

async function create(name, folder = "", body = "") {
  const base = `${folder ? `${folder}/` : ""}${name.replace(/[\\:*?"<>|]/g, "-") || "未命名"}`;
  let path = `${base}.md`;
  for (let n = 2; store.exists(path); n++) path = `${base} ${n}.md`;
  store.write(path, body, { now: true });
  fresh = path;
  location.hash = toNote(path);
}
export function createFromText(raw, folder = "") {
  const lines = raw.split("\n");
  const title = (lines[0] ?? "").trim();
  const body = lines.slice(1).join("\n").trimStart();
  create(title, folder, body);
}
/** The note that was just made: its name waits to be written. */
let fresh = null;

/** Phone-only quiet icons in the top-right corner of main pages. */
const phoneActs = () => [
  h("a.round.only-phone", { href: "#/search", "aria-label": "搜尋" }, icon("search")),
  h("a.round.only-phone", { href: "#/settings", "aria-label": "設定" }, icon("settings")),
];

// ---------- Tasks

function change(task, next) {
  const text = store.textOf(task.path);
  const changed = text === null ? null : next(text);
  if (changed === null) return notice("這項待辦剛剛在別處改過了");
  store.write(task.path, changed);
  return text;
}

function taskRow(task, { today = todayIn(), hideDay } = {}) {
  const late = !task.done && task.day && task.day < today;
  const words = task.body.replace(/\[\[(?:[^\]|]*\|)?([^\]]*)\]\]/g, "$1").replace(/!?\[([^\]]*)\]\([^)]*\)/g, "$1").replace(/[*_`~=]{2,}|`/g, "");
  const metaRight = task.day && task.day !== hideDay
    ? h("span.num", { class: late && "late" }, dayName(task.day, today))
    : task.tags.length > 0 && h("span", task.tags[0]);
  const row = h("div.task", { class: task.done && "is-done" },
    checkbox(task.done, words, (done) => {
      row.classList.toggle("is-done", done);
      setTimeout(() => change(task, (text) => setDone(text, task.line, task.source, done)), 220);
    }),
    h("button.text", { onclick: () => edit() }, words),
    h("div.meta", metaRight));
  function edit() {
    const field = h("input", { value: [task.body, ...task.tags.map((tag) => `#${tag}`)].join(" "), "aria-label": "待辦" });
    const date = h("input", { type: "date", value: task.day ?? "", "aria-label": "日期" });
    let closed = false;
    const close = (save) => {
      if (closed) return;
      closed = true;
      form.replaceWith(...old);
      const read = readTask(field.value, today);
      const day = read.day ?? (date.value || null);
      if (!save || !read.body) return;
      const own = dayOf(task.path)?.day;
      const source = taskSource({ ...read, day: day === own ? null : day }, task.source);
      if (source !== task.source) change(task, (text) => replaceTask(text, task.line, task.source, source));
    };
    const form = h("form", {
      onsubmit: (event) => (event.preventDefault(), close(true)),
      onkeydown: (event) => event.key === "Escape" && close(false),
      onfocusout: (event) => !form.contains(event.relatedTarget) && setTimeout(() => !form.contains(document.activeElement) && document.hasFocus() && close(true)),
    }, field, h("div.tools", date,
      h("button.chip", { onclick: () => (close(false), open(task.path)) }, store.nameOf(task.path)),
      h("button.chip.is-danger", { onclick: () => {
        close(false);
        const old = change(task, (text) => removeTask(text, task.line, task.source));
        if (old) notice("已刪除待辦", () => store.write(task.path, old));
      } }, "刪除")));
    const old = [...row.children].slice(1);
    old.forEach((child) => child.remove());
    row.append(form);
    field.focus();
  }
  return row;
}

const byDay = (a, b) => (a.day ?? "9").localeCompare(b.day ?? "9");
const charsOf = (day) => (store.textOf(diaryPath(day)) ?? "").trim().length
  + parseThoughts(store.textOf(thoughtsPath(day)) ?? "").reduce((sum, t) => sum + t.text.length, 0);

// ---------- Today

export function today([wanted]) {
  const now = todayIn();
  const day = isStamp(wanted ?? "") ? wanted : now;
  const path = diaryPath(day);
  const year = Number(day.slice(0, 4));
  const month = Number(day.slice(5, 7));
  const daysInMonth = new Date(year, month, 0).getDate();
  const currentNum = Number(day.slice(8));
  const monthStamp = (n) => `${day.slice(0, 7)}-${String(n).padStart(2, "0")}`;

  const rhythm = h("div.rhythm", {
    role: "slider",
    tabindex: "0",
    "aria-label": "這個月每天寫了多少",
    "aria-valuemin": "1",
    "aria-valuemax": String(daysInMonth),
    "aria-valuenow": String(currentNum),
  });
  const aside = h("div.scroll");
  const holder = h("div.editor");

  function drawRhythm() {
    const due = new Set(store.tasks().filter((t) => !t.done && t.day).map((t) => t.day));
    rhythm.setAttribute("aria-valuenow", String(currentNum));
    rhythm.replaceChildren(
      ...Array.from({ length: daysInMonth }, (_, i) => {
        const n = i + 1;
        const stamp = monthStamp(n);
        const chars = charsOf(stamp);
        const height = chars > 0 ? Math.round(5 + 33 * Math.sqrt(Math.min(chars, 800) / 800)) : 2;
        const classes = [chars > 0 ? "w" : "e"];
        if (stamp === day) classes.push("now");
        if (due.has(stamp)) classes.push("t");
        return h("i", { class: classes.join(" "), style: { "--h": `${height}px` } });
      }),
    );
  }

  let dragging = false;
  const pickFromPointer = (clientX) => {
    const rect = rhythm.getBoundingClientRect();
    const ratio = Math.max(0, Math.min(1, (clientX - rect.left) / Math.max(1, rect.width)));
    const n = Math.min(daysInMonth, Math.max(1, Math.round(ratio * (daysInMonth - 1)) + 1));
    const target = monthStamp(n);
    if (target !== day) location.hash = toDay(target);
  };
  rhythm.addEventListener("pointerdown", (event) => {
    dragging = true;
    rhythm.setPointerCapture(event.pointerId);
    pickFromPointer(event.clientX);
  });
  rhythm.addEventListener("pointermove", (event) => dragging && pickFromPointer(event.clientX));
  rhythm.addEventListener("pointerup", () => (dragging = false));
  rhythm.addEventListener("pointercancel", () => (dragging = false));
  rhythm.addEventListener("keydown", (event) => {
    const step = { ArrowLeft: -1, ArrowRight: 1 }[event.key];
    if (!step) return;
    event.preventDefault();
    location.hash = toDay(addDays(day, step));
  });

  function drawAside() {
    const tasks = store.tasks();
    const due = tasks.filter((task) => task.day === day || (day === now && !task.done && task.day && task.day < now))
      .sort((a, b) => a.done - b.done || byDay(a, b));
    const thoughts = parseThoughts(store.textOf(thoughtsPath(day)) ?? "");
    const at = aside.scrollTop;
    aside.replaceChildren(
      h("section.group", due.length ? due.map((task) => taskRow(task, { today: now, hideDay: day })) : h("p.none", day < now ? "這天沒有待辦" : "沒有要做的事")),
      thoughts.length > 0 && h("section.group", thoughts.map(thoughtRow)));
    aside.scrollTop = at;
  }

  function thoughtRow(thought) {
    const file = thoughtsPath(day);
    const more = h("button.round", { "aria-label": "更多", onclick: () => menu(more, [
      { text: "編輯", run: async () => {
        const text = await ask({ title: "隨手記", value: thought.text, action: "儲存" });
        if (text) store.write(file, replaceThought(store.textOf(file), thought, text));
      } },
      { text: "變成待辦", run: () => {
        store.write(INBOX, appendTask(store.textOf(INBOX) ?? "", taskSource({ body: thought.text.replace(/\s+/g, " "), tags: [], day })));
        store.write(file, removeThought(store.textOf(file), thought));
      } },
      null,
      { text: "刪除", danger: true, run: () => {
        const old = store.textOf(file);
        store.write(file, removeThought(old, thought));
        notice("已刪除隨手記", () => store.write(file, old));
      } },
    ]) }, icon("more"));
    return h("div.thought", h("time", thought.time ?? ""), h("p", linked(thought.text)), more);
  }

  drawRhythm();
  drawAside();
  const editor = noteEditor(holder, path, { hint: day > now ? "先為這天寫點什麼" : "今天過得怎麼樣？" });
  const diary = h("div.diary.scroll", { onclick: (event) => event.target.matches(".diary, .editor") && editor.focusEnd() }, holder);
  const body = h("div.today");
  const small = matchMedia("(max-width: 760px)");
  const place = () => {
    body.replaceChildren();
    if (small.matches) body.append(h("div.scroll.today-scroll.page-scroll", h("div.diary", holder), h("div.aside", aside)));
    else body.append(diary, h("div.aside", aside)), diary.prepend(holder);
  };
  place();
  small.addEventListener("change", place);

  const numEl = h("a.head-num", { href: `#/calendar/${day.slice(0, 7)}`, "aria-label": "打開日曆" });
  rollNumber(numEl, "today", currentNum, day);
  const el = h("section.page",
    h("header.head",
      numEl,
      h("div.head-side", h("p", `${month}月`), h("p.soft", weekdayName(day))),
      h("div.head-acts",
        day !== now && h("a.today-link", { href: "#/today" }, "今天"),
        ...phoneActs())),
    rhythm, body);
  return {
    el, title: dayName(day, now),
    update(paths) {
      if (paths.has(path)) editor.replace(store.textOf(path) ?? "");
      drawRhythm();
      if (!aside.contains(document.activeElement) || !document.activeElement.matches("input")) drawAside();
    },
    key(event) {
      const step = { ArrowLeft: -1, ArrowRight: 1 }[event.key];
      if (step) location.hash = toDay(addDays(day, step));
      else if (event.key === "Enter") (event.preventDefault(), editor.focusEnd());
    },
    leave: () => (small.removeEventListener("change", place), store.flush(), editor.destroy()),
  };
}

function linked(text) {
  const plain = text.replace(/\[([^\]]+)\]\((https?:[^)\s]+)\)/g, "\u0001$1\u0002$2\u0001");
  return plain.split("\u0001").flatMap((part) => {
    if (part.includes("\u0002")) {
      const [name, href] = part.split("\u0002");
      return h("a", { href, target: "_blank", rel: "noopener" }, name);
    }
    return part.split(/(https?:\/\/[^\s，。、）]+)/).map((bit, i) => (i % 2 ? h("a", { href: bit, target: "_blank", rel: "noopener" }, bit.replace(/^https?:\/\/(www\.)?|\/$/g, "")) : bit));
  });
}

function swipe(el, go) {
  let start = null;
  el.addEventListener("touchstart", (event) => (start = event.touches[0].clientX), { passive: true });
  el.addEventListener("touchmove", (event) => (el.style.translate = `${(event.touches[0].clientX - start) * 0.5}px 0`), { passive: true });
  el.addEventListener("touchend", (event) => {
    const moved = event.changedTouches[0].clientX - start;
    el.style.translate = "";
    if (Math.abs(moved) > 50) go(moved < 0 ? 1 : -1);
  });
}

// ---------- Calendar

export function calendar([wanted]) {
  const now = todayIn();
  const month = /^\d{4}-\d{2}$/.test(wanted ?? "") ? wanted : now.slice(0, 7);
  const small = matchMedia("(max-width: 760px)");
  let chosen = month === now.slice(0, 7) ? now : `${month}-01`;
  const grid = h("div.month");
  const below = h("div.cal-summary.scroll.page-scroll.only-phone");
  const shift = (by) => {
    const [year, m] = month.split("-").map(Number);
    const at = year * 12 + m - 1 + by;
    return `#/calendar/${Math.floor(at / 12)}-${String((at % 12) + 1).padStart(2, "0")}`;
  };
  function draw() {
    const first = addDays(`${month}-01`, -weekday(`${month}-01`));
    const tasks = store.tasks().filter((task) => task.day);
    const weeks = addDays(first, 35).slice(0, 7) === month ? 6 : addDays(first, 28).slice(0, 7) === month ? 5 : 4;
    grid.replaceChildren(..."日一二三四五六".split("").map((name) => h("small", name)),
      ...Array.from({ length: weeks * 7 }, (_, i) => {
        const day = addDays(first, i);
        const chars = charsOf(day);
        const barW = chars > 0 ? Math.round(5 + 19 * Math.sqrt(Math.min(chars, 800) / 800)) : 0;
        const text = plain(store.textOf(diaryPath(day)) ?? "") || plain(parseThoughts(store.textOf(thoughtsPath(day)) ?? "").map((t) => t.text).join("，"));
        const own = tasks.filter((task) => task.day === day);
        return h("button.cell", {
          "aria-label": `${dateName(day, now)} ${weekdayName(day)}`,
          "aria-current": small.matches && day === chosen && "date",
          class: `${day.slice(0, 7) === month ? "" : "is-other"} ${day === now ? "is-today" : ""} ${own.some((t) => !t.done) ? "has-tasks" : ""}`,
          onclick: () => {
            if (!small.matches || day === chosen) return (location.hash = toDay(day));
            chosen = day;
            draw();
          },
        },
        h("b", String(Number(day.slice(8)))),
        text && h("p", text),
        own.slice(0, 2).map((task) => h("span.cal-task", { class: task.done && "is-done" }, task.body)),
        barW > 0 && h("s.cal-bar", { style: { width: `${barW}px` } }));
      }));
    const own = tasks.filter((task) => task.day === chosen);
    const text = store.textOf(diaryPath(chosen))?.trim();
    below.replaceChildren(
      h("a", { href: toDay(chosen), style: { color: "inherit", "text-decoration": "none" } },
        h("p", plain(text ?? "") || "還沒寫日記")),
      ...own.map((task) => taskRow(task, { today: now, hideDay: chosen })));
  }
  draw();
  const [year, m] = month.split("-");
  const numEl = h("span.head-num");
  rollNumber(numEl, "calendar", Number(m), month);
  const el = h("section.page",
    h("header.head",
      numEl,
      h("div.head-side", h("p", "月"), h("p.soft", year)),
      h("div.head-acts",
        month !== now.slice(0, 7) && h("a.today-link", { href: "#/calendar" }, "今天"),
        h("a.round", { href: shift(-1), "aria-label": "上個月" }, icon("back")),
        h("a.round", { href: shift(1), "aria-label": "下個月" }, icon("forward")))),
    grid, below);
  swipe(grid, (step) => (location.hash = shift(step)));
  small.addEventListener("change", draw);
  return {
    el, title: "日曆", update: draw, leave: () => small.removeEventListener("change", draw),
    key: (event) => ({ ArrowLeft: () => (location.hash = shift(-1)), ArrowRight: () => (location.hash = shift(1)) })[event.key]?.(),
  };
}

/** The words of a text without its marks. */
const plain = (text) => text.replace(/^---\n[\s\S]*?\n---\n/, "").replace(/!\[[^\]]*\]\([^)]*\)|!\[\[[^\]]*\]\]/g, "").replace(/\[\[(?:[^\]|]*\|)?([^\]]*)\]\]/g, "$1")
  .replace(/\[([^\]]*)\]\([^)]*\)/g, "$1").replace(/^\s*(?:#{1,6}|>|[-*+]|\d+[.)])\s+(?:\[[ xX]\]\s+)?/gm, "").replace(/(\*\*|__|~~|==|`+)/g, "").replace(/(^|[^*\w])\*(\S(?:[^*\n]*\S)?)\*(?!\*)/g, "$1$2").replace(/^\s*[-|:\s]+$/gm, "").replace(/\s*\n\s*/g, "\n").trim();

// ---------- All tasks

export function tasks() {
  let tag = null;
  let showsDone = false;
  const now = todayIn();
  const numEl = h("span.head-num");
  const lateEl = h("p.late");
  const list = h("div.body.scroll.page-scroll");

  function draw() {
    const all = store.tasks();
    const open = all.filter((task) => !task.done);
    const lateCount = open.filter((task) => task.day && task.day < now).length;
    rollNumber(numEl, "tasks", open.length);
    lateEl.textContent = lateCount > 0 ? `${lateCount} 件過期` : "";
    lateEl.hidden = lateCount === 0;

    const tags = [...new Set(open.flatMap((task) => task.tags))].sort((a, b) => a.localeCompare(b, "zh-Hant"));
    if (tag && !tags.includes(tag)) tag = null;
    const wanted = (task) => !tag || task.tags.includes(tag);
    const left = open.filter(wanted).sort(byDay);
    const done = all.filter((task) => task.done && wanted(task)).sort((a, b) => byDay(b, a));
    const groups = [
      ["", left.filter((task) => task.day && task.day < now)],
      ["今天", left.filter((task) => task.day === now)],
      ["接下來", left.filter((task) => task.day && task.day > now)],
      ["沒有日期", left.filter((task) => !task.day)],
    ].filter(([, items]) => items.length);
    const at = list.scrollTop;
    list.replaceChildren(h("div.column",
      tags.length > 0 && h("div.filters", [null, ...tags].map((name) => h("button.tag-btn", {
        "aria-pressed": String(name === tag),
        onclick: () => (tag = name, draw()),
      }, name ?? "全部"))),
      groups.map(([name, items]) => h("section.group",
        name && h("h2.label", name),
        items.map((task) => taskRow(task, { today: now, hideDay: name === "今天" ? now : null })))),
      !left.length && h("p.none", "沒有要做的事"),
      done.length > 0 && h("section.group",
        h("button.label", { "aria-expanded": String(showsDone), onclick: () => (showsDone = !showsDone, draw()) },
          icon(showsDone ? "down" : "forward"), `已完成 ${done.length}`),
        showsDone && done.slice(0, 300).map((task) => taskRow(task, { today: now })))));
    list.scrollTop = at;
  }
  draw();
  const el = h("section.page",
    h("header.head",
      numEl,
      h("div.head-side", h("p", "待辦"), lateEl),
      h("div.head-acts", ...phoneActs())),
    list);
  return { el, title: "待辦", update: () => !list.contains(document.activeElement?.closest("form")) && draw() };
}

// ---------- Notes

const ago = (seconds) => {
  const day = new Date(seconds * 1000).toLocaleDateString("sv");
  return day === todayIn() ? new Date(seconds * 1000).toTimeString().slice(0, 5) : dayName(day, todayIn());
};

const FOLDER_PATH = "M.6 14C.6 5 5 .6 14 .6H56c6 0 9 2 12.5 6l3 3.5c3 3.5 6 5 11 5h63c9 0 14 5 14 14V75.4c0 9-5 14-14 14H14c-9 0-13.4-5-13.4-14Z";

/** How a note begins, without the title that repeats its name. */
const opening = ({ path, text }, length) => plain(text.slice(0, length)).replace(new RegExp(`^${escape(store.nameOf(path))}\\n?`), "");

function folderCard(name, inside, notes) {
  const first = notes[0];
  const front = document.createElementNS("http://www.w3.org/2000/svg", "svg");
  front.setAttribute("class", "front");
  front.setAttribute("viewBox", "0 0 160 90");
  front.setAttribute("preserveAspectRatio", "none");
  front.innerHTML = `<path d="${FOLDER_PATH}"/>`;
  const preview = first ? opening(first, 400).slice(0, 60) : "";
  const link = h("a.card-item", {
    href: `#/notes/${(inside + name).split("/").map(encodeURIComponent).join("/")}`,
  },
  h("div.fold",
    notes.length > 1 && h("div.note-sheet.p2"),
    h("div.note-sheet.p1", first && h("h4", store.nameOf(first.path)), preview && h("p", preview)),
    front),
  h("b", name),
  h("small.num", String(notes.length)));
  link.addEventListener("dragover", (e) => (e.preventDefault(), link.classList.add("is-over")));
  link.addEventListener("dragleave", () => link.classList.remove("is-over"));
  link.addEventListener("drop", () => link.classList.remove("is-over"));
  return link;
}

export function library(parts) {
  const folder = parts.filter(Boolean).join("/");
  const numEl = h("span.head-num");
  const body = h("div.body.scroll.page-scroll");

  function draw() {
    const inside = folder ? `${folder}/` : "";
    const all = store.all().filter(({ path }) => path.startsWith(inside) && isNote(path) && (folder || (path !== INBOX && !dayOf(path))));
    rollNumber(numEl, `notes/${folder}`, all.length);
    const folders = new Map();
    for (const note of all) {
      const rest = note.path.slice(inside.length);
      if (rest.includes("/")) {
        const key = rest.split("/")[0];
        if (!folders.has(key)) folders.set(key, []);
        folders.get(key).push(note);
      }
    }
    const own = all.filter(({ path }) => !path.slice(inside.length).includes("/")).sort((a, b) => b.modified - a.modified);
    const items = [
      ...[...folders].sort(([a], [b]) => a.localeCompare(b, "zh-Hant")).map(([name, notes]) => folderCard(name, inside, notes)),
      ...own.map((note) => {
        const { path, modified } = note;
        const snippet = opening(note, 1200);
        return h("a.card-item", { href: dayOf(path)?.part === "diary" ? toDay(dayOf(path).day) : toNote(path) },
          h("div.note-sheet", h("p", snippet)),
          h("b", store.nameOf(path)),
          h("small.num", ago(modified)));
      }),
    ];
    body.replaceChildren(items.length ? h("div.cards", items) : h("p.none", "這裡還沒有筆記"));
  }
  draw();
  const up = store.folderOf(folder);
  const el = h("section.page",
    h("header.head",
      folder && h("a.round", { href: `#/notes/${up.split("/").map(encodeURIComponent).join("/")}`, "aria-label": "上一層", style: { "margin-bottom": "10px" } }, icon("back")),
      numEl,
      h("div.head-side", h("p", "筆記"), h("p.soft", folder ? folder.split("/").pop() : "最近修改")),
      h("div.head-acts", ...phoneActs())),
    body);
  return { el, title: folder || "筆記", update: draw };
}
const escape = (text) => text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

export function note(parts) {
  let path = parts.join("/");
  if (!store.exists(path)) {
    const el = h("section.page", h("header.head", h("h1.head-title", "找不到這篇筆記")), h("div.body", h("p.none", "它可能改了名字，或已經刪除。")));
    return { el, title: "", update: () => store.exists(path) && dispatchEvent(new HashChangeEvent("hashchange")) };
  }
  const holder = h("div.paper");
  const outline = h("nav.outline", { "aria-label": "大綱" });
  const name = h("input.name", {
    value: store.nameOf(path),
    "aria-label": "名稱",
    spellcheck: false,
    onchange: () => rename(name.value.trim()),
    onkeydown: (event) => (event.key === "Enter" && !event.isComposing ? (event.preventDefault(), name.blur(), editor.focus()) : event.key === "Escape" && (name.value = store.nameOf(path), name.blur())),
  });
  const editorBox = h("div.editor");
  const links = h("div.links");
  const small = h("span.note-file");

  /** A note that opens with its own title does not need its name above it. */
  function drawName(text) {
    const title = text.replace(/^---\r?\n[\s\S]*?\n---\r?\n/, "").trimStart().match(/^# +(.+?)\s*#*\s*(?:\n|$)/)?.[1];
    name.hidden = Boolean(title) && fresh !== path;
    small.textContent = name.hidden && plain(title) !== store.nameOf(path) ? store.nameOf(path) : "";
  }

  function drawOutline(text) {
    let fenced = false;
    const found = text.split("\n").flatMap((line, at) => {
      if (/^\s*(```|~~~)/.test(line)) fenced = !fenced;
      const heading = !fenced && line.match(/^(#{1,4})\s+(.+?)\s*#*$/);
      return heading ? [{ at, depth: heading[1].length, text: plain(heading[2]) }] : [];
    });
    const least = Math.min(...found.map(({ depth }) => depth));
    outline.replaceChildren(...(found.length > 1 ? found : []).map(({ at, depth, text }) =>
      h("button", { style: { "padding-left": `${8 + (depth - least) * 14}px` }, onclick: () => editor.goTo(at) }, text)));
  }
  function drawLinks() {
    const own = store.nameOf(path);
    const found = store.all().filter((other) => other.path !== path && [...other.text.matchAll(/\[\[([^\]|#]+)/g)].some(([, target]) => {
      const clean = target.trim().replace(/\.md$/, "");
      return (clean === own || clean.endsWith(`/${own}`)) && resolve(target, other.path) === path;
    }));
    links.replaceChildren(...(found.length ? [h("div.label", "連到這裡的筆記"), ...found.map((other) => h("a.found", { href: toNote(other.path) }, store.nameOf(other.path)))] : []));
  }
  async function rename(to) {
    if (!to || to === store.nameOf(path)) return (name.value = store.nameOf(path));
    const end = path.match(/\.[^.]+$/)?.[0] ?? ".md";
    await go(`${store.folderOf(path) ? `${store.folderOf(path)}/` : ""}${to.replace(/[\\/:*?"<>|]/g, "-")}${end}`);
  }
  async function go(target) {
    if (store.exists(target)) return (name.value = store.nameOf(path), notice("那裡已經有同名的筆記"));
    const old = path;
    if (!(await store.move(old, target))) return (name.value = store.nameOf(path), notice("沒有改成，請再試一次"));
    path = target;
    history.replaceState(null, "", toNote(target));
    dispatchEvent(new HashChangeEvent("hashchange"));
  }

  const more = h("button.round", { "aria-label": "更多", onclick: () => menu(more, [
    { text: "插入表格", run: () => editor.addTable() },
    null,
    { text: "重新命名…", run: async () => {
      const to = await ask({ title: "重新命名", value: store.nameOf(path), action: "重新命名" });
      if (to) rename(to);
    } },
    { text: "移到資料夾…", run: async () => {
      const folders = [...new Set(store.all().map((note) => store.folderOf(note.path)))].sort();
      const target = await ask({ title: "移到資料夾", value: store.folderOf(path), action: "移動", options: ["", ...folders.filter(Boolean)].map((value) => ({ value, text: value || "最上層" })) });
      if (target !== null && target !== store.folderOf(path)) go(`${target ? `${target}/` : ""}${path.split("/").pop()}`);
    } },
    { text: "以前的版本…", run: versions },
    null,
    { text: "刪除", danger: true, run: async () => {
      if (await store.remove(path)) (notice("已移到最近刪除"), window.history.length > 1 ? window.history.back() : (location.hash = "#/notes"));
      else notice("沒有刪除，請再試一次");
    } },
  ]) }, icon("more"));

  async function versions() {
    await store.flush();
    const { versions } = await store.history(path);
    const past = versions.filter((version) => version.sha256).slice(0, 60);
    if (!past.length) return notice("還沒有以前的版本");
    const wanted = await ask({ title: "換回以前的版本", detail: "現在的內容也會留在版本裡。", action: "換回", value: String(past[0].version),
      options: past.map(({ version, at }) => ({ value: String(version), text: new Date(at * 1000).toLocaleString("zh-TW", { dateStyle: "medium", timeStyle: "short" }) })) });
    if (!wanted) return;
    const text = await store.versionText(path, wanted);
    store.write(path, text, { now: true });
    editor.replace(text);
    drawName(text);
  }

  const back = store.folderOf(path);
  holder.append(name, editorBox, links);
  const el = h("section.page",
    h("header.head", { style: { "padding-bottom": "8px", "align-items": "center" } },
      h("a.round", { href: `#/notes/${back.split("/").map(encodeURIComponent).join("/")}`, "aria-label": back || "筆記" }, icon("back")),
      small,
      more),
    h("div.note.scroll.page-scroll", { onclick: (event) => event.target.matches(".note, .paper") && editor.focusEnd() }, holder, outline));
  const editor = noteEditor(editorBox, path, { hint: "寫點什麼", onText: drawOutline });
  drawName(editor.text);
  drawOutline(editor.text);
  drawLinks();
  return {
    el, title: store.nameOf(path),
    entered() {
      if (fresh !== path) return;
      fresh = null;
      name.focus();
      name.select();
    },
    update(paths) {
      if (!paths.has(path)) return drawLinks();
      const text = store.textOf(path);
      if (text !== null) (editor.replace(text), drawName(text), drawOutline(text));
    },
    leave: () => (store.flush(), editor.destroy()),
  };
}

// ---------- Search

let query = "";
export function search() {
  const results = h("div.body.scroll.page-scroll");
  let at = 0;
  const field = h("input.big-field", {
    value: query,
    placeholder: "搜尋",
    "aria-label": "搜尋",
    type: "search",
    autocomplete: "off",
    oninput: () => (query = field.value, at = 0, draw()),
    onkeydown: (event) => {
      const found = [...results.querySelectorAll(".found")];
      const step = { ArrowDown: 1, ArrowUp: -1 }[event.key];
      if (step && found.length) (event.preventDefault(), at = (at + step + found.length) % found.length, mark());
      if (event.key === "Enter" && !event.isComposing) found[at]?.click();
      if (event.key === "Escape") history.back();
    },
  });
  const mark = () => results.querySelectorAll(".found").forEach((el, i) => (el.classList.toggle("is-on", i === at), i === at && el.scrollIntoView({ block: "nearest" })));
  function draw() {
    const words = query.toLowerCase().split(/\s+/).filter(Boolean);
    if (!words.length) return results.replaceChildren();
    const found = store.all().flatMap((note) => {
      const name = store.nameOf(note.path).toLowerCase();
      const text = note.text.toLowerCase();
      if (!words.every((word) => name.includes(word) || text.includes(word))) return [];
      return [{ ...note, rank: words.every((word) => name.includes(word)) ? 1 : 0 }];
    }).sort((a, b) => b.rank - a.rank || b.modified - a.modified).slice(0, 60);
    const lit = (text) => text.split(new RegExp(`(${words.map(escape).join("|")})`, "gi")).map((part, i) => (i % 2 ? h("mark", part) : part));
    results.replaceChildren(h("div.column", found.length ? found.map((note) => {
      const line = note.text.split("\n").find((line) => words.some((word) => line.toLowerCase().includes(word))) ?? "";
      const where = line.toLowerCase().indexOf(words.find((word) => line.toLowerCase().includes(word)) ?? "");
      return h("a.found", { href: dayOf(note.path)?.part === "diary" ? toDay(dayOf(note.path).day) : toNote(note.path) },
        h("b", lit(store.nameOf(note.path))),
        line && h("p", lit(plain(line.slice(Math.max(0, where - 24), where + 160)))));
    }) : h("p.none", "沒有符合的筆記")));
    mark();
  }
  draw();
  const el = h("section.page", h("header.head", h("div", { style: { flex: "1", "max-width": "720px" } }, field)), results);
  return { el, title: "搜尋", entered: () => (field.focus(), field.select()), update: draw };
}

// ---------- Settings

export function settings() {
  const { HUES, apply } = window.look;
  const get = (key, normal) => localStorage.getItem(key) ?? normal;
  const box = h("div.column");
  function draw() {
    const set = (key, value) => () => (localStorage.setItem(key, value), apply(), draw());
    box.replaceChildren(
      h("div.setting", h("span", "外觀"), h("div.segments", [["auto", "自動"], ["light", "淺色"], ["dark", "深色"]].map(([value, text]) =>
        h("button.chip", { "aria-pressed": String(get("dayleaf.mode", "auto") === value), onclick: set("dayleaf.mode", value) }, text)))),
      h("div.setting", h("span", "顏色"), h("div.hues", Object.entries(HUES).map(([id, [name, color]]) =>
        h("button", { "aria-label": name, "aria-pressed": String(get("dayleaf.hue", "leaf") === id), style: { "--c": color }, onclick: set("dayleaf.hue", id) })))),
      h("div.setting", h("span", "帳號、裝置和 AI 連線"), h("a", { href: "/account" }, "管理")));
  }
  draw();
  return { el: h("section.page", h("header.head", h("h1.head-title", "設定")), h("div.body.scroll.page-scroll", box)), title: "設定" };
}
