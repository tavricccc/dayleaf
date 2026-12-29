//! A month of leaves: what was written on each day and what is due, or in a narrow window just the
//! numbers with the chosen day below them.

use std::collections::BTreeMap;

use dayleaf_i18n::t;
use dayleaf_markdown::daily::DateKey;
use dayleaf_markdown::todos::Todo;
use dayleaf_render::{FontKind, Frame, Rect};

use crate::app::App;
use crate::app::animation::NumberPlace;
use crate::app::workspace::writing::{CalendarHits, local_today};
use crate::icons::Direction;
use crate::theme::{R_BADGE, R_BUD, R_CARD, R_DAYCARD};
use crate::view::writing::page::{
    HEAD_H, HeadTools, NARROW, SMALL, TEXT, draw_hero_header, draw_none, margin,
};
use crate::view::writing::tiles::truncate_to_width;
use crate::view::writing::todo_row::TodoRows;
use crate::view::writing::{BOLD, bold_text};

const WEEKDAYS_H: f32 = 28.0;
const LINE: f32 = 19.5;
/// Height of a day in a narrow window.
const SMALL_CELL: f32 = 54.0;

/// Draw the Calendar page inside `app.layout.editor`.
pub(crate) fn draw(app: &mut App, frame: &mut Frame<'_>) {
    if app.home_shown() {
        return super::day::draw_home(app, frame);
    }
    let area = app.layout.editor;
    app.writing.calendar.hits = CalendarHits::default();
    if area.w <= 0.0 || area.h <= 0.0 {
        return;
    }
    let today = local_today();
    let first = app.writing.calendar.first_day(today);
    let narrow = area.w < NARROW;
    let mut hits = CalendarHits::default();
    frame.rect(area, app.palette.editor_bg);

    draw_hero_header(
        app,
        frame,
        area,
        (
            NumberPlace::Calendar,
            first.month as usize,
            i64::from(first.year) * 12 + i64::from(first.month),
        ),
        "月",
        &first.year.to_string(),
    );
    let mut tools = HeadTools::new(area);
    hits.next = tools.arrow(app, frame, Direction::Right);
    hits.prev = tools.arrow(app, frame, Direction::Left);
    if app.writing.calendar.month != 0 {
        hits.back_to_today = tools.chip(app, frame, t!("writing-back-to-today"));
    }

    let gap = if narrow { 4.0 } else { 6.0 };
    let side = margin(area) - 8.0;
    let left = area.x + side;
    let cell_w = (area.w - side * 2.0 + gap) / 7.0;
    let top = area.y + HEAD_H;
    for (i, name) in ["日", "一", "二", "三", "四", "五", "六"]
        .into_iter()
        .enumerate()
    {
        let w = frame.measure(FontKind::Ui, SMALL, name);
        let x = left + i as f32 * cell_w + (cell_w - gap - w) * 0.5;
        let color = app.palette.text_muted;
        frame.text(FontKind::Ui, SMALL, x, top + 14.0, name, color, area);
    }

    // Whole weeks from the Sunday before the first day to the end of the month.
    let start = first.add_days(-i64::from(first.weekday_sun0()));
    let days =
        first.weekday_sun0() + dayleaf_markdown::daily::days_in_month(first.year, first.month);
    let weeks = days.div_ceil(7);
    let grid_top = top + WEEKDAYS_H - 4.0;
    let cell_h = if narrow {
        SMALL_CELL
    } else {
        ((area.bottom() - 18.0 - grid_top + gap) / weeks as f32 - gap).max(40.0)
    };
    let mut due: BTreeMap<DateKey, Vec<Todo>> = BTreeMap::new();
    for todo in &app.writing.index.todos {
        if let Some(day) = todo.day {
            due.entry(day).or_default().push(todo.clone());
        }
    }
    let chosen = narrow.then(|| {
        let shown_today = app.writing.calendar.month == 0;
        app.writing
            .calendar
            .chosen
            .unwrap_or(if shown_today { today } else { first })
    });
    app.writing.calendar.chosen = chosen;

    for i in 0..weeks * 7 {
        let day = start.add_days(i64::from(i));
        let cell = Rect::new(
            left + (i % 7) as f32 * cell_w,
            grid_top + (i / 7) as f32 * (cell_h + gap),
            cell_w - gap,
            cell_h,
        );
        let todos = due.get(&day).map_or(&[][..], Vec::as_slice);
        let opacity = if day.month == first.month { 1.0 } else { 0.45 };
        frame.with_opacity(opacity, |frame| {
            if narrow {
                draw_small_day(app, frame, cell, day, today, todos, chosen == Some(day));
            } else {
                draw_day(app, frame, cell, day, today, todos);
            }
        });
        hits.days.push((cell.intersect(area), day));
    }
    if !narrow {
        let row_w = (cell_w * 7.0 - gap).max(0.0);
        for row in 0..weeks {
            let line_y = grid_top + row as f32 * (cell_h + gap) + cell_h;
            frame.rect(Rect::new(left, line_y, row_w, 1.0), app.palette.border);
        }
    }
    if let Some(day) = chosen {
        let y = grid_top + weeks as f32 * (cell_h + gap) + 8.0;
        draw_chosen(app, frame, area, y, day, today, due.get(&day), &mut hits);
    }
    app.writing.calendar.hits = hits;
}

/// Minimal day cell: no filled box; row hairlines are drawn once across the full width.
fn draw_leaf(app: &App, frame: &mut Frame<'_>, cell: Rect, _day: DateKey) {
    let p = &app.palette;
    let mouse = app.page_mouse();
    if cell.contains(mouse.0, mouse.1) {
        frame.rounded(cell, p.ink_wash(), R_DAYCARD);
    }
}

fn draw_day(
    app: &App,
    frame: &mut Frame<'_>,
    cell: Rect,
    day: DateKey,
    today: DateKey,
    todos: &[Todo],
) {
    let p = &app.palette;
    let accent = app.active_accent();
    draw_leaf(app, frame, cell, day);
    let (x, w) = (cell.x + 11.0, cell.w - 21.0);
    let number = day.day.to_string();
    let baseline = cell.y + 23.0;
    let written = app.writing.index.written_days.contains(&day);
    let number_w = if day == today {
        bold_text(frame, TEXT, x, baseline, &number, accent.text, cell) - x
    } else {
        frame.text(FontKind::Display, TEXT, x, baseline, &number, p.text, cell) - x
    };

    // Thin 2px line below the number indicating written volume.
    if written {
        let chars = app.writing.index.day_excerpt(day).chars().count().min(800) as f32;
        let line_w = (5.0 + 19.0 * (chars / 800.0).sqrt()).min(w);
        let line_color = if day == today {
            accent.fill
        } else {
            p.editor_bg.mix(accent.fill, 0.42)
        };
        frame.rounded(
            Rect::new(x, cell.y + 27.0, line_w.max(number_w.min(5.0)), 2.0),
            line_color,
            dayleaf_render::Corners::all(1.0),
        );
    }

    // Small dot at the top right for open tasks.
    if todos.iter().any(|t| !t.done) {
        frame.rounded(
            Rect::new(cell.right() - 12.0, cell.y + 11.0, 4.0, 4.0),
            p.text_muted,
            dayleaf_render::Corners::all(2.0),
        );
    }

    // Whole lines only: two of what was written, then up to two tasks.
    let bottom = cell.bottom() - 6.0;
    let mut y = cell.y + 34.0;
    let excerpt = app.writing.index.day_excerpt(day).replace('\n', " ");
    if !excerpt.is_empty() {
        let room = ((bottom - y) / LINE).floor().clamp(0.0, 2.0) as usize;
        for line in clamp_lines(frame, &excerpt, w, room) {
            frame.text(FontKind::Ui, SMALL, x, y + 14.2, &line, p.text_muted, cell);
            y += LINE;
        }
        y += 2.0;
    }
    for todo in todos.iter().take(2) {
        if y + LINE > bottom {
            break;
        }
        let (dot, ink) = if todo.done {
            (p.text_dim, p.text_dim)
        } else {
            (accent.fill, p.text)
        };
        frame.rounded(Rect::new(x, y + 6.2, 6.0, 6.0), dot, R_BUD);
        let text = truncate_to_width(frame, FontKind::Ui, SMALL, &todo.text, w - 12.0);
        frame.text(FontKind::Ui, SMALL, x + 12.0, y + 14.2, &text, ink, cell);
        y += LINE + 1.5;
    }
}

fn draw_small_day(
    app: &App,
    frame: &mut Frame<'_>,
    cell: Rect,
    day: DateKey,
    today: DateKey,
    todos: &[Todo],
    chosen: bool,
) {
    let p = &app.palette;
    let accent = app.active_accent();
    let mouse = app.page_mouse();
    if cell.contains(mouse.0, mouse.1) {
        frame.rounded(cell, p.ink_wash(), R_DAYCARD);
    }
    let number = day.day.to_string();
    let (cx, cy) = (cell.x + cell.w * 0.5, cell.y + cell.h * 0.5 - 2.0);
    let shown = chosen || day == today;
    let ink = if shown { accent.text } else { p.text };
    let w = if shown {
        frame.measure_faux(FontKind::Ui, BOLD, TEXT, &number)
    } else {
        frame.measure(FontKind::Display, TEXT, &number)
    };
    if shown {
        bold_text(frame, TEXT, cx - w * 0.5, cy + 5.4, &number, ink, cell);
    } else {
        frame.text(
            FontKind::Display,
            TEXT,
            cx - w * 0.5,
            cy + 5.4,
            &number,
            ink,
            cell,
        );
    }
    if app.writing.index.written_days.contains(&day) {
        let chars = app.writing.index.day_excerpt(day).chars().count().min(800) as f32;
        let line_w = (5.0 + 19.0 * (chars / 800.0).sqrt()).min(cell.w - 8.0);
        let line_color = if shown {
            accent.fill
        } else {
            p.editor_bg.mix(accent.fill, 0.42)
        };
        frame.rounded(
            Rect::new(cx - line_w * 0.5, cell.bottom() - 10.0, line_w, 2.0),
            line_color,
            dayleaf_render::Corners::all(1.0),
        );
    }
    if todos.iter().any(|todo| !todo.done) {
        let dot = Rect::new(cx + w * 0.5 + 3.0, cy - 8.0, 4.0, 4.0);
        frame.rounded(dot, p.text_muted, dayleaf_render::Corners::all(2.0));
    }
    let _ = (R_BADGE, R_CARD);
}

/// The chosen day under a small month: what was written, which opens it, and its tasks.
#[allow(clippy::too_many_arguments)]
fn draw_chosen(
    app: &mut App,
    frame: &mut Frame<'_>,
    area: Rect,
    y: f32,
    day: DateKey,
    today: DateKey,
    todos: Option<&Vec<Todo>>,
    hits: &mut CalendarHits,
) {
    let p = app.palette;
    let below = Rect::new(area.x, y, area.w, (area.bottom() - y).max(0.0));
    let side = margin(area) - 8.0;
    let card = Rect::new(area.x + side, y, area.w - side * 2.0, 68.0);
    if below.h < card.h {
        return;
    }
    let mouse = app.page_mouse();
    frame.rect(Rect::new(card.x, y, card.w, 1.0), p.border);
    if card.contains(mouse.0, mouse.1) {
        frame.rounded(card, p.ink_wash(), R_CARD);
    }
    let x = card.x + 12.0;
    let excerpt = app.writing.index.day_excerpt(day).replace('\n', " ");
    if excerpt.is_empty() {
        draw_none(app, frame, x, y + 12.0, t!("writing-day-unwritten"), card);
    } else {
        let text = truncate_to_width(frame, FontKind::Ui, TEXT, &excerpt, card.w - 24.0);
        frame.text(FontKind::Ui, TEXT, x, y + 34.0, &text, p.text_muted, card);
    }
    hits.chosen = card;
    let rows = TodoRows {
        today,
        on: Some(day),
        x,
        w: card.w - 24.0,
        clip: below,
    };
    let mut y = card.bottom() + 4.0;
    for todo in todos.into_iter().flatten() {
        y += rows.draw(app, frame, y, todo, &mut hits.todos);
    }
}

/// The first `count` lines of `text`, the last one with an ellipsis when there is more.
pub(crate) fn clamp_lines(frame: &mut Frame<'_>, text: &str, w: f32, count: usize) -> Vec<String> {
    let lines: Vec<String> =
        crate::layout::wrap_text(text, w, |s| frame.measure(FontKind::Ui, SMALL, s))
            .into_iter()
            .map(str::to_owned)
            .collect();
    let more = lines.len() > count;
    let mut lines: Vec<String> = lines.into_iter().take(count).collect();
    if more && let Some(last) = lines.last_mut() {
        last.push('…');
        while frame.measure(FontKind::Ui, SMALL, last) > w && last.chars().count() > 1 {
            last.pop();
            last.pop();
            last.push('…');
        }
    }
    lines
}
