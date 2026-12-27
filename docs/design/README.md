# Dayleaf design

Windows, iOS and the web share one design. `mock/` holds the approved pictures of it as pages that open
in a browser (light and dark): `phone.html`, `phone-notes-add.html` (the panel of the plus button, and
notes) and `desktop.html`. Their CSS has the exact values. When this text and a mock differ, the mock wins.

Minimal and elegant. One flat ground, one large thin number on each screen, thin lines, much space, and
the user's words. Colour only where it means something. What floats is glass; what can be picked up is paper
with a soft shadow. Nothing else has a surface.

## Never

- No leaf shapes (unequal corners), no tinted panels behind lists, no filled cells in the calendar or the week.
- No rounded typeface, no bold headings. No outlines around groups, no gradients as decoration.
- No subtitles that explain, badges or decorative labels.

## Colours

| Token | Light | Dark |
| --- | --- | --- |
| ground | `#FFFFFF` | `#000000` (Windows and web wide: `#0D0E0D`) |
| ink | `#1B1D1B` | `#F3F4F2` |
| soft ink | `#6F7470` | `#8F9590` |
| faint (rings, days outside the month) | `#C3C7C4` | `#4A4F4B` |
| line | `#EDEDEB` | `#1E201E` |
| paper (note cards, dialogs, menus) | `#FFFFFF` | `#161817` |
| folder | `#F3F4F2` | `#1D201E` |
| chosen (row, tab, segment) | black 6% | white 11% |
| glass edge | black 7% | white 8% |
| late | `#B8562C` | `#F0A070` |
| danger | `#C2372E` | `#FF7F74` |
| accent (leaf) | `#3F7A56` | `#9ED3B2` |
| quiet accent (lines of written days) | `#A9C4B3` | `#4C6A58` |

The user's other accent colours keep working: accent and quiet accent are mixed from the hue in the same
proportions. Accent is used for: the shown day, the chosen tab's icon, dates and tags understood while
typing, the caret, a done task, links. Never as a large filled area.

Shadow of paper (note cards, folders): `0 1px 2px` black 5% and `0 8px 24px` black 8%. Clearly visible, soft.
Dark: black 40% and 50%, plus a 1 px white 8% edge. Shadow of glass: `0 8px 28px` black 9%.

## Glass

The tab capsule, the plus button, the add panel, and bars and buttons that float over what scrolls.

- iOS 26 and later: the real Liquid Glass (`glassEffect(.regular.interactive())` in one `GlassEffectContainer`,
  so capsule and plus button belong together, and the plus button morphs into the panel with `glassEffectID`).
  Before iOS 26: `.ultraThinMaterial` with the glass edge and shadow.
- Web: `backdrop-filter: blur(24px) saturate(180%)`, the ground at 72%, a 1 px glass edge and a light inner
  edge at the top. Solid when the browser lacks it or the user reduces transparency.
- Windows: the same look, with a real blur of what is behind when the renderer can do it cheaply, else 92% solid.

## Shapes

Circles for checkboxes, the plus button and send. Capsules for the tab bar, tabs and segments. Radii
otherwise: 28 the add panel, 20 dialogs, 14 note cards and folders, 12 rows, buttons, fields and menus, 6 code
and small marks. All corners equal (continuous on iOS).

## Type

- iOS: the system font (SF Pro with PingFang). Windows and web: SweiInter Light, Regular and Medium, Bold only
  for bold text inside a note.
- The large number: 76, weight light, line height 0.8, spacing -4.5%, tabular. Beside its foot two lines of 16:
  the first in ink, the second in soft ink.
- Text 16 (wide windows 15), diary and notes 17 with 1.85 line height, small text 14, group titles 13 in soft
  ink. Medium for the name of a note and the chosen filter, never heavier.

## Places

Four, always in this order: **Today, Calendar, Tasks, Notes**.

Phone: a glass capsule at the bottom left with the four icons and **no text** (accessibility labels stay), a
round glass plus button at the bottom right. Search and more (with settings) are quiet icons at the top right.
Wide windows (Windows, web, iPad): a side column of 216 on the same ground behind one hairline: search, the
four places with icon and name, recent notes, settings at the bottom; the plus button at the bottom right.
The icons at the top right do not repeat search there.

- **Today**: number = day; beside it month and weekday. Below, the **rhythm**: one thin line for each day of the
  month, its height how much was written that day (`5 + 33 * sqrt(min(characters, 800) / 800)` px, 2 px faint
  when nothing). The shown day is accent and 44 high. A dot below means open tasks. Dragging along it shows the day
  under the finger at once with a light tick on iOS; a click or tap picks the nearest day; the arrow keys move
  by a day; a swipe on the diary may keep moving by a day. The touch area is at least 60 high. It ends at the
  month; the number itself opens the calendar, and when another day than today is shown a quiet `今天` stands at
  the top right to come back. It replaces the week row. Then the diary, written straight on the ground, a hairline,
  tasks, a hairline, thoughts with their time. No titles above the two lists. Wide: diary left, tasks and thoughts in
  a 340 column right of a hairline.
- **Calendar**: number = month; `月` and the year. Days are light numbers without cells; below each a 2 px line
  whose width shows how much was written (`5 + 19 * sqrt(min(characters, 800) / 800)`), a small dot at the top right
  for open tasks. The shown day is accent and medium. Phone: the shown day is summed up under a hairline. Wide: each
  day also shows the first words of the diary and up to two tasks in small text, rows separated by hairlines.
- **Tasks**: number = open tasks; `待辦` and, only if there are any, `n 件過期` in late. Tags as plain words in a
  row (chosen: accent, medium). Late first without a title, then Today, Next, No date, and Done folded. A row: a 20 pt
  ring, the text, date or tag at the right in small soft text.
- **Notes**: number = notes; `筆記` and the folder or `最近修改`. A grid (two columns on a phone, as many of about
  170 to 220 as fit when wide): folders first, as real folders with a tab and the first notes looking out of them, then
  each note as a small sheet of paper, 1.12 wide to 1 high, that shows how it begins and fades out at its foot. Name (medium 15)
  and date (13, soft) stand **below** the sheet, not in it. Folders lift and open a little when pressed or
  dragged over. The old folder is in Git: `git show 9b401928:ios/Dayleaf/Library/FolderCard.swift`, `NoteCard.swift`,
  `Miniature.swift`.

## The plus button

Opens the add panel: on a phone right above the keyboard, on wide windows 560 wide at the bottom middle, over a light
dim. A text field, below it the segments 隨手記, 待辦, 筆記, at the right the tools of the segment (task: date and tag;
note: go on in the full window) and a round send button in ink. It starts with 待辦 on Tasks, 筆記 on Notes, else
隨手記; on a day that is shown, what is added belongs to that day. `明天`, `週三`, `1/5` and `#tag` turn accent as they are
understood. Return sends a task or thought and the panel stays open for the next one; Escape or a tap outside closes it
and keeps the text. Tab switches the segment. It replaces the entry line at the bottom of Today and Tasks.

## Everything else

Editor, search, settings, dialogs, menus, the outline, sign-in and empty states follow the same colours, type and shapes.
A note that is open has a quiet row of icons and its text on the ground, no sheet.

## Behaviour

- Checking a task fills the ring with accent and draws the tick (about 220 ms); the row stays where it is.
- Editing happens in place. Deleting says so in a short notice that can undo it.
- Movement follows a finger or lasts 120 to 240 ms; none with reduced motion.
- Empty places say one short thing (`沒有要做的事`), without pictures.
