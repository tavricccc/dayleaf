//! Floating Quick Capture panel.

use dayleaf_i18n::t;
use dayleaf_render::{FontKind, Frame, Rect};

use crate::app::animation::{Card, dialog_curve};
use crate::app::workspace::writing::capture::{
    CaptureChoice, CaptureHits, CaptureMode, DayChipAction, NoteStart, SHOWN_TEMPLATES,
    TagChipAction,
};
use crate::app::workspace::writing::{local_today, to_simple_date};
use crate::app::{App, Focus};
use crate::field::TextField;
use crate::icons::{self, UiIcon};
use crate::theme::R_CHIP;
use crate::view::fields::{AREA_LINE, AreaWrap, draw_area_field, wrap_area_field_font};
use crate::view::writing::day_picker::{day_picker_bounds, draw_day_picker};
use crate::view::writing::tiles::{draw_checkmark, draw_chip, flow_chips, measure_chip};
use crate::view::{draw_card, draw_card_ghost, draw_moving_card};

const PANEL_W: f32 = 560.0;
const PANEL_RADIUS: f32 = 28.0;
const PLUS_SIZE: f32 = 58.0;
const PLUS_MARGIN: f32 = 28.0;
const SEND_SIZE: f32 = 40.0;

/// What a new note can start from, with the label of each: Typst instead of Markdown, or a template.
fn note_starts(app: &App) -> Vec<(String, NoteStart)> {
    let templates = &app.writing.capture.templates;
    let mut starts = vec![("Typst".to_owned(), NoteStart::Typst)];
    starts.extend(
        (templates.iter().take(SHOWN_TEMPLATES).enumerate())
            .map(|(i, template)| (template.title.clone(), NoteStart::Template(i))),
    );
    if templates.len() > SHOWN_TEMPLATES {
        starts.push((t!("capture-all-templates").to_owned(), NoteStart::More));
    }
    starts
}

/// Rows of text the field shows before it scrolls, however tall the window is.
const MAX_ROWS: usize = 12;
/// Height of a row of chips, with the space below it.
const CHIP_ROW: f32 = 38.0;
const BAR_H: f32 = 44.0;

/// What the row of options under the field offers.
#[derive(Clone)]
enum ChipAction {
    Day(DayChipAction),
    Tag(TagChipAction),
}

struct OptionChip {
    label: String,
    selected: bool,
    action: ChipAction,
}

/// The dates, or the tags, to choose from; what has been chosen when nothing is being chosen.
fn option_chips(app: &App) -> Vec<OptionChip> {
    let capture = &app.writing.capture;
    let today = local_today();
    let day = |label: &str, selected, action| OptionChip {
        label: label.to_owned(),
        selected,
        action: ChipAction::Day(action),
    };
    let tag = |label: &str, selected, action| OptionChip {
        label: label.to_owned(),
        selected,
        action: ChipAction::Tag(action),
    };
    match capture.choosing {
        Some(CaptureChoice::Day) => {
            let mut chips: Vec<_> = [
                ("今天", today),
                ("明天", today.add_days(1)),
                ("下週一", today.next_monday()),
            ]
            .into_iter()
            .map(|(label, date)| {
                day(
                    label,
                    capture.task_day() == Some(date),
                    DayChipAction::Set(date),
                )
            })
            .collect();
            chips.push(day(
                "選日期",
                capture.day_picker.is_some(),
                DayChipAction::OpenPicker,
            ));
            if capture.task_day().is_some() {
                chips.push(day("不設日期", false, DayChipAction::Clear));
            }
            chips
        }
        Some(CaptureChoice::Tags) => {
            let known = &app.writing.index.tags;
            let own = capture.tags.iter().filter(|tag| !known.contains(tag));
            let mut chips: Vec<_> = known
                .iter()
                .chain(own)
                .map(|name| {
                    let action = TagChipAction::Toggle(name.clone());
                    tag(name, capture.tags.contains(name), action)
                })
                .collect();
            chips.push(tag("＋ 新增", false, TagChipAction::AddNew));
            chips
        }
        None => {
            let date = capture.task_day().map(|date| {
                day(
                    &date.label_zh_tw(today),
                    true,
                    DayChipAction::ReopenDayChoice,
                )
            });
            let tags = capture
                .tags
                .iter()
                .map(|name| tag(name, true, TagChipAction::ReopenTagChoice));
            date.into_iter().chain(tags).collect()
        }
    }
}

/// Draw the floating plus button on Today, Calendar, Tasks and Notes.
pub(crate) fn draw_plus_button(app: &mut App, frame: &mut Frame<'_>) {
    if !app.plus_button_shown() || app.writing.capture.open {
        app.writing.capture.plus_btn = Rect::default();
        return;
    }
    let page = {
        let side = app.layout.sidebar.w;
        Rect::new(
            app.layout.window.x + side,
            app.layout.window.y,
            (app.layout.window.w - side).max(0.0),
            app.layout.window.h,
        )
    };
    let btn = if app.layout.tabs.h > 0.0 {
        Rect::new(
            (page.right() - 16.0 - PLUS_SIZE).round(),
            (app.layout.tabs.bottom() - 20.0 - PLUS_SIZE)
                .max(app.layout.tabs.y)
                .round(),
            PLUS_SIZE,
            PLUS_SIZE,
        )
    } else {
        Rect::new(
            (page.right() - PLUS_MARGIN - PLUS_SIZE).round(),
            (page.bottom() - PLUS_MARGIN - PLUS_SIZE).round(),
            PLUS_SIZE,
            PLUS_SIZE,
        )
    };
    app.writing.capture.plus_btn = btn;

    let p = app.palette;
    let radius = PLUS_SIZE * 0.5;
    draw_card(frame, &p, btn, radius.into(), p.popup_bg.alpha(1.0));
    let (mx, my) = app.mouse();
    if btn.contains(mx, my) {
        frame.rounded(btn, p.ink_wash(), radius);
    }
    icons::ui(
        frame,
        UiIcon::Plus,
        (btn.x + PLUS_SIZE * 0.5, btn.y + PLUS_SIZE * 0.5),
        22.0,
        p.text,
        btn,
    );
    let _ = t!("writing-add-button");
}

/// Draw the floating Quick Capture overlay (scrim + card at the bottom middle of the page), or
/// what is left of it while it fades out.
pub(crate) fn draw_capture_overlay(app: &mut App, frame: &mut Frame<'_>) {
    draw_plus_button(app, frame);
    let open = app.writing.capture.open;
    app.track_card(Card::Capture, open);
    let fade = match app.motion.capture_card.motion {
        Some((opening, clock)) => dialog_curve(opening, clock).0,
        None if open => 1.0,
        None => return,
    };
    let window = app.layout.window;
    let scrim_alpha = if app.palette.dark { 0.55 } else { 0.14 };
    frame.rect(
        window,
        dayleaf_render::Color::hex(0x000000).alpha(scrim_alpha * fade),
    );
    if !open {
        draw_card_ghost(app, frame, Card::Capture);
        return;
    }

    let content = {
        let side = app.layout.sidebar.w;
        Rect::new(
            window.x + side,
            window.y,
            (window.w - side).max(0.0),
            window.h,
        )
    };
    let mode = app.writing.capture.mode;
    let panel_w = PANEL_W.min((content.w - 24.0).max(280.0));
    let inner_w = panel_w - 24.0;

    // Options of a task, or what a note can start from.
    let naming_tag = app.writing.capture.new_tag_input.is_some();
    let chips = if mode == CaptureMode::Task && !naming_tag {
        option_chips(app)
    } else {
        Vec::new()
    };
    let widths: Vec<f32> = (chips.iter())
        .map(|chip| measure_chip(frame, &chip.label, false))
        .collect();
    let (places, rows) = flow_chips(&widths, inner_w);
    let starts = if mode == CaptureMode::Note
        && !app.writing.capture.is_changing()
        && !app.capture_in_diary()
    {
        note_starts(app)
    } else {
        Vec::new()
    };
    let rows = if naming_tag || !starts.is_empty() {
        1
    } else {
        rows
    };
    let strip_h = if rows > 0 {
        rows as f32 * CHIP_ROW + 8.0
    } else {
        0.0
    };

    // The field grows with its text until the panel would leave the window.
    let focused = app.focus == Focus::Capture && !naming_tag;
    let mut input = std::mem::take(&mut app.writing.capture.input);
    let wrap = wrap_area_field_font(
        app,
        frame,
        panel_w - 40.0,
        &mut input,
        focused,
        FontKind::Ui,
        18.0,
    );
    let extra_bar = if panel_w < 460.0 && !app.writing.capture.is_changing() {
        42.0
    } else {
        0.0
    };
    let rest = extra_bar + 22.0 + strip_h + 12.0 + BAR_H + 14.0;
    let room = ((content.h - 32.0 - rest) / AREA_LINE).floor().max(1.0) as usize;
    let least = 2;
    let lines = wrap.lines().max(least).min(MAX_ROWS).min(room);
    let field_h = (lines as f32 * AREA_LINE).max(52.0);

    // Bottom middle of the page, above a 28px bottom margin.
    let panel_h = rest + field_h;
    let panel = Rect::new(
        (content.x + (content.w - panel_w) * 0.5).round(),
        (content.bottom() - 28.0 - panel_h)
            .max(content.y + 16.0)
            .round(),
        panel_w,
        panel_h,
    );
    let parts = Parts {
        panel,
        field: Rect::new(panel.x + 20.0, panel.y + 20.0, panel.w - 40.0, field_h),
        strip_y: panel.y + 20.0 + field_h + 10.0,
        bar_y: panel.bottom() - 14.0 - BAR_H,
        chips: chips.into_iter().zip(places).collect(),
        starts,
        focused,
    };
    draw_moving_card(app, frame, Card::Capture, panel, |app, frame| {
        draw_panel(app, frame, parts, &mut input, wrap);
        app.writing.capture.input = input;
    });

    // The day picker hangs from the chip that opened it.
    if let Some(showing) = app.writing.capture.day_picker {
        let anchor = (app.writing.capture.hits.day_chips.iter())
            .find(|(_, action)| *action == DayChipAction::OpenPicker)
            .map_or(panel, |(rect, _)| *rect);
        let bounds = day_picker_bounds(anchor.x, anchor, window, showing);
        let (p, accent, mouse) = (app.palette, app.active_accent(), app.mouse());
        let selected = app.writing.capture.task_day().map(to_simple_date);
        let today = to_simple_date(local_today());
        app.writing.capture.hits.day_picker = draw_day_picker(
            frame,
            &p,
            accent,
            bounds,
            showing,
            today,
            selected,
            Some(mouse),
        );
    }
}

/// Where the parts of the panel go, and the chips they hold.
struct Parts {
    panel: Rect,
    field: Rect,
    strip_y: f32,
    bar_y: f32,
    chips: Vec<(OptionChip, (f32, usize))>,
    starts: Vec<(String, NoteStart)>,
    focused: bool,
}

fn draw_panel(
    app: &mut App,
    frame: &mut Frame<'_>,
    parts: Parts,
    input: &mut TextField,
    wrap: AreaWrap,
) {
    let p = app.palette;
    let accent = app.active_accent();
    let panel = parts.panel;
    // Nothing under the day picker is hovered.
    let picker = app.writing.capture.day_picker.is_some();
    let mouse = if picker || app.dragging() {
        (f32::MIN, f32::MIN)
    } else {
        app.mouse()
    };
    let mode = app.writing.capture.mode;
    let is_changing = app.writing.capture.is_changing();
    let is_empty = input.text().trim().is_empty()
        || (mode == CaptureMode::Task
            && dayleaf_markdown::task_words::read_task(input.text(), local_today())
                .body
                .is_empty());
    let choosing = app.writing.capture.choosing;

    draw_card(frame, &p, panel, PANEL_RADIUS.into(), p.popup_bg.alpha(1.0));

    let mut hits = CaptureHits {
        panel,
        ..CaptureHits::default()
    };

    // 1. Input field.
    hits.field = parts.field;
    let placeholder = match mode {
        CaptureMode::Thoughts => t!("writing-thought-prompt"),
        CaptureMode::Task => t!("writing-task-prompt"),
        CaptureMode::Folder => t!("writing-folder-prompt"),
        CaptureMode::Note if app.capture_in_diary() => t!("writing-diary-hint"),
        CaptureMode::Note => t!("writing-note-prompt"),
    };
    let accents = if mode == CaptureMode::Task {
        dayleaf_markdown::task_words::task_accent_ranges(input.text(), local_today())
    } else {
        Vec::new()
    };
    let caret = draw_area_field(
        app,
        frame,
        parts.field,
        input,
        wrap,
        placeholder,
        parts.focused,
        &accents,
    );
    if caret.is_some() {
        app.ime.cursor = caret;
    }

    // 2. What a note can start from, or the date and tags of a task.
    if !parts.starts.is_empty() {
        let starts = &parts.starts;
        let mut x = panel.x + 12.0;
        // The menu with every template has to fit, whatever else does not.
        let menu_w = (starts.iter())
            .find(|(_, start)| *start == NoteStart::More)
            .map_or(0.0, |(label, _)| measure_chip(frame, label, false) + 8.0);
        for (label, start) in starts {
            let w = measure_chip(frame, label, false);
            let kept = if *start == NoteStart::More {
                0.0
            } else {
                menu_w
            };
            if x + w + kept > panel.right() - 12.0 {
                continue;
            }
            let r = Rect::new(x, parts.strip_y, w, 30.0);
            let hovered = r.contains(mouse.0, mouse.1);
            draw_chip(frame, &p, accent, r, None, label, false, hovered, panel);
            hits.note_starts.push((r, *start));
            x += w + 8.0;
        }
    }
    if let Some(mut tag_field) = app.writing.capture.new_tag_input.take() {
        let tag_box = Rect::new(
            panel.x + 12.0,
            parts.strip_y,
            220.0_f32.min(panel.w - 24.0),
            30.0,
        );
        frame.rect_clipped(tag_box, p.ink_wash(), R_CHIP, panel);
        let caret = crate::view::draw_bar_field(
            app,
            frame,
            tag_box.inset(12.0, 0.0),
            &mut tag_field,
            "標籤名稱",
            app.focus == Focus::Capture,
        );
        if caret.is_some() {
            app.ime.cursor = caret;
        }
        hits.tag_field = tag_box;
        app.writing.capture.new_tag_input = Some(tag_field);
    }
    for (chip, (x, row)) in parts.chips {
        let r = Rect::new(
            panel.x + 12.0 + x,
            parts.strip_y + row as f32 * CHIP_ROW,
            measure_chip(frame, &chip.label, false).min(panel.w - 24.0),
            30.0,
        );
        let hovered = r.contains(mouse.0, mouse.1);
        draw_chip(
            frame,
            &p,
            accent,
            r,
            None,
            &chip.label,
            chip.selected,
            hovered,
            panel,
        );
        match chip.action {
            ChipAction::Day(action) => hits.day_chips.push((r, action)),
            ChipAction::Tag(action) => hits.tag_chips.push((r, action)),
        }
    }

    // 3. Bottom controls bar.
    let bar_y = parts.bar_y;
    if is_changing {
        let del = Rect::new(panel.x + 12.0, bar_y + 3.0, 32.0, 32.0);
        if del.contains(mouse.0, mouse.1) {
            frame.rect_clipped(del, p.ink_wash(), crate::theme::R_CHIP, panel);
        }
        icons::ui(
            frame,
            UiIcon::Trash2,
            (del.x + 16.0, del.y + 16.0),
            16.0,
            p.error,
            panel,
        );
        hits.delete_btn = del;
    } else {
        let mut mx = panel.x + 14.0;
        let bar_y = if panel.w < 460.0 { bar_y - 42.0 } else { bar_y };
        let chosen_bg = if p.dark {
            dayleaf_render::Color::hex(0xFFFFFF).alpha(0.11)
        } else {
            dayleaf_render::Color::hex(0x000000).alpha(0.06)
        };
        for (i, m) in CaptureMode::ALL.iter().copied().enumerate() {
            let title = if m == CaptureMode::Note && app.capture_in_diary() {
                t!("writing-diary")
            } else {
                m.title()
            };
            let selected = mode == m;
            let w = (frame.measure(FontKind::Ui, 14.0, title) + 20.0).min((panel.w - 40.0) / 4.0);
            let r = Rect::new(mx, bar_y + 4.0, w, 34.0);
            let hovered = r.contains(mouse.0, mouse.1);
            if selected {
                frame.rect_clipped(r, chosen_bg, 17.0, panel);
            } else if hovered {
                frame.rect_clipped(r, p.ink_wash(), 17.0, panel);
            }
            let text_color = if selected { p.text } else { p.text_muted };
            let tx = r.x + (r.w - frame.measure(FontKind::Ui, 14.0, title)) * 0.5;
            frame.text(FontKind::Ui, 14.0, tx, r.y + 22.0, title, text_color, panel);
            hits.modes[i] = (r, m);
            mx += w + 4.0;
        }
    }

    // Right side buttons: 40px round Send in ink (always), Expand (Note), Date & Tag toggles (Task).
    let mut rx = panel.right() - 14.0 - SEND_SIZE;
    let send = Rect::new(rx, bar_y + 2.0, SEND_SIZE, SEND_SIZE);
    frame.with_opacity(if is_empty { 0.30 } else { 1.0 }, |frame| {
        frame.rect_clipped(send, p.text, SEND_SIZE * 0.5, panel);
        let center = (send.x + SEND_SIZE * 0.5, send.y + SEND_SIZE * 0.5);
        if is_changing {
            draw_checkmark(frame, center, 12.0, 1.8, p.on_ink(), panel);
        } else {
            icons::ui(frame, UiIcon::ArrowUp, center, 18.0, p.on_ink(), panel);
        }
    });
    hits.send_btn = send;
    rx -= 44.0;

    if mode == CaptureMode::Note && !is_changing {
        let exp = Rect::new(rx, bar_y + 3.0, 32.0, 32.0);
        if exp.contains(mouse.0, mouse.1) {
            frame.rect_clipped(exp, p.ink_wash(), crate::theme::R_CHIP, panel);
        }
        icons::ui(
            frame,
            UiIcon::Fullscreen,
            (exp.x + 16.0, exp.y + 16.0),
            15.0,
            p.text,
            panel,
        );
        hits.expand_btn = exp;
    } else if mode == CaptureMode::Task {
        let tag_btn = Rect::new(rx, bar_y + 3.0, 32.0, 32.0);
        let tag_on = !app.writing.capture.tags.is_empty();
        let tag_choosing = choosing == Some(CaptureChoice::Tags);
        if tag_choosing {
            frame.rect_clipped(tag_btn, accent.soft, crate::theme::R_CHIP, panel);
        } else if tag_btn.contains(mouse.0, mouse.1) {
            frame.rect_clipped(tag_btn, p.ink_wash(), crate::theme::R_CHIP, panel);
        }
        icons::ui(
            frame,
            UiIcon::Hash,
            (tag_btn.x + 16.0, tag_btn.y + 16.0),
            15.0,
            if tag_on || tag_choosing {
                accent.text
            } else {
                p.text
            },
            panel,
        );
        hits.tag_toggle = tag_btn;
        rx -= 38.0;

        let day_btn = Rect::new(rx, bar_y + 3.0, 32.0, 32.0);
        let day_on = app.writing.capture.day.is_some()
            || dayleaf_markdown::task_words::read_task(input.text(), local_today())
                .day
                .is_some()
                && !app.writing.capture.manual_day;
        let day_choosing = choosing == Some(CaptureChoice::Day);
        if day_choosing {
            frame.rect_clipped(day_btn, accent.soft, crate::theme::R_CHIP, panel);
        } else if day_btn.contains(mouse.0, mouse.1) {
            frame.rect_clipped(day_btn, p.ink_wash(), crate::theme::R_CHIP, panel);
        }
        icons::ui(
            frame,
            UiIcon::Calendar,
            (day_btn.x + 16.0, day_btn.y + 16.0),
            15.0,
            if day_on || day_choosing {
                accent.text
            } else {
                p.text
            },
            panel,
        );
        hits.day_toggle = day_btn;
    }

    app.writing.capture.hits = hits;
}
