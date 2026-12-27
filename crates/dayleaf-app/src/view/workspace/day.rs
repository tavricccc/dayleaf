//! An open day: its week above the diary, and the panel with its tasks and thoughts.

mod thought;

use dayleaf_i18n::t;
use dayleaf_markdown::daily::DateKey;
use dayleaf_render::{FontKind, Frame, Rect};

use crate::app::App;
use crate::app::animation::NumberPlace;
use crate::app::workspace::writing::{DayViewHits, active_diary_day, local_today};
use crate::theme::RADIUS_ROW;
use crate::view::writing::page::{
    HEAD_H, HeadTools, NARROW, SMALL, TEXT, draw_hero_header, draw_none, margin, week_height,
};
use crate::view::writing::todo_row::{BLEED, TodoRows};

const THOUGHT_LINE: f32 = 23.0;
const TIME_W: f32 = 50.0;

pub(crate) fn draw(app: &mut App, frame: &mut Frame<'_>) {
    app.writing.day.hits = DayViewHits::default();
    let area = app.layout.day_header;
    let Some(day) = active_diary_day(app).filter(|_| area.h > 0.0) else {
        return;
    };
    let mut hits = DayViewHits::default();
    frame.rect(area, app.palette.editor_bg);
    let today = local_today();

    draw_hero_header(
        app,
        frame,
        area,
        (
            NumberPlace::Day,
            day.day as usize,
            (i64::from(day.year) * 12 + i64::from(day.month)) * 31 + i64::from(day.day),
        ),
        &format!("{}月", day.month),
        day.weekday_zh_tw(),
    );
    if day != today {
        let title = t!("writing-back-to-today");
        hits.back_to_today = HeadTools::new(area).chip(app, frame, title);
    }
    draw_rhythm(app, frame, area, day, &mut hits);
    draw_panel(app, frame, day, today, &mut hits);
    app.writing.day.hits = hits;
}

/// The month rhythm bar: one thin vertical bar per day of the month.
/// Height reflects how much was written; the shown day is accent and 44px high;
/// a small dot below indicates open tasks on that day.
fn draw_rhythm(app: &App, frame: &mut Frame<'_>, area: Rect, day: DateKey, hits: &mut DayViewHits) {
    let p = &app.palette;
    let accent = app.active_accent();
    let mouse = app.page_mouse();
    let side = margin(area);
    let y = area.y + HEAD_H;
    let h = week_height(area.w).max(60.0);
    let total_days = dayleaf_markdown::daily::days_in_month(day.year, day.month).max(1);
    let width = (area.w - side * 2.0).max(1.0);
    let step = width / total_days as f32;
    let bar_bottom = y + 48.0;
    let bar_max_h = 44.0;
    let quiet_accent = p.editor_bg.mix(accent.fill, 0.42);

    for d_num in 1..=total_days {
        let d = DateKey {
            year: day.year,
            month: day.month,
            day: d_num,
        };
        let cx = area.x + side + (d_num as f32 - 0.5) * step;
        let hit = Rect::new(area.x + side + (d_num - 1) as f32 * step, y, step, h);
        let shown = d == day;
        let written = app.writing.index.written_days.contains(&d);
        let (bar_w, bar_h, color) = if shown {
            (3.0, bar_max_h, accent.fill)
        } else if written {
            let chars = app.writing.index.day_excerpt(d).chars().count().min(800) as f32;
            let bar_h = 5.0 + 33.0 * (chars / 800.0).sqrt();
            (3.0, bar_h, quiet_accent)
        } else {
            (2.0, 2.0, p.text_dim.alpha(0.6))
        };
        let hover = !shown && hit.contains(mouse.0, mouse.1);
        let draw_color = if hover { p.text_muted } else { color };
        let bar = Rect::new(cx - bar_w * 0.5, bar_bottom - bar_h, bar_w, bar_h);
        frame.rounded(bar, draw_color, dayleaf_render::Corners::all(bar_w * 0.5));

        let has_open_todo = app
            .writing
            .index
            .todos
            .iter()
            .any(|todo| !todo.done && todo.day == Some(d));
        if has_open_todo {
            let dot = Rect::new(cx - 1.5, bar_bottom + 6.0, 3.0, 3.0);
            frame.rounded(dot, p.text_muted, dayleaf_render::Corners::all(1.5));
        }
        hits.week_days.push((hit, d));
    }
    let _ = NARROW;
}

fn draw_panel(
    app: &mut App,
    frame: &mut Frame<'_>,
    day: DateKey,
    today: DateKey,
    hits: &mut DayViewHits,
) {
    let panel = app.layout.day_panel;
    if panel.h <= 0.0 {
        return;
    }
    let p = app.palette;
    // Same ground with a single hairline: horizontal when stacked (narrow), vertical on wide.
    let stacked = panel.y > app.layout.editor.y + 1.0;
    let (x, w) = if stacked {
        let side = margin(app.layout.day_header);
        let left = app.layout.day_header.x + side;
        let width = (app.layout.day_header.w - side * 2.0).max(0.0);
        frame.rect(Rect::new(left, panel.y, width, 1.0), p.border);
        (left, width)
    } else {
        frame.rect(
            Rect::new(panel.x, panel.y + 8.0, 1.0, (panel.h - 16.0).max(0.0)),
            p.border,
        );
        (panel.x + 28.0, panel.w - 48.0)
    };
    let list = Rect::new(
        panel.x,
        panel.y + 4.0,
        panel.w,
        (panel.bottom() - 4.0 - panel.y).max(0.0),
    );
    let scroll = app.writing.day.panel_scroll;
    let mut y = list.y + 12.0 - scroll;
    let thoughts = app.writing.index.thoughts_on(day).to_vec();
    let todos = app.day_todos(day, today);
    let rows = TodoRows {
        today,
        on: Some(day),
        x,
        w,
        clip: list,
    };
    frame.within(list, |frame| {
        if todos.is_empty() {
            let text = if day < today {
                t!("writing-day-no-tasks-past")
            } else {
                t!("writing-day-no-tasks")
            };
            draw_none(app, frame, x, y, text, list);
            y += 36.0;
        }
        for todo in &todos {
            y += rows.draw(app, frame, y, todo, &mut hits.todos);
        }
        if !thoughts.is_empty() {
            y += 12.0;
            frame.rect_clipped(Rect::new(x, y, w, 1.0), p.border, 0.0, list);
            y += 12.0;
        }
        for thought in &thoughts {
            y += draw_thought(app, frame, (x, y, w), thought, list, hits);
        }
    });
    hits.todos.clip(list);
    let max = (y + scroll + 12.0 - list.bottom()).max(0.0);
    let state = &mut app.writing.day;
    state.panel_max_scroll = max;
    if state.panel_scroll > max {
        state.panel_scroll = max;
        app.request_redraw();
    }
    crate::view::writing::tiles::draw_thumb(frame, &p, list, scroll, max);
}

/// Draw a thought with its time beside it; returns the height of its row.
fn draw_thought(
    app: &App,
    frame: &mut Frame<'_>,
    (x, y, w): (f32, f32, f32),
    thought: &dayleaf_markdown::daily::Thought,
    clip: Rect,
    hits: &mut DayViewHits,
) -> f32 {
    let p = &app.palette;
    let left = x + TIME_W;
    let sources: Vec<_> = thought.text.lines().map(thought::Line::new).collect();
    let lines: Vec<_> = sources
        .iter()
        .flat_map(|line| line.wrap(w - TIME_W, |s| frame.measure(FontKind::Ui, TEXT, s)))
        .collect();
    let h = lines.len().max(1) as f32 * THOUGHT_LINE + 13.0;
    let row = Rect::new(x - BLEED, y, w + BLEED * 2.0, h);
    if row.bottom() < clip.y || row.y > clip.bottom() {
        return h;
    }
    let mouse = app.page_mouse();
    if row.contains(mouse.0, mouse.1) {
        frame.rect_clipped(row, p.ink_wash(), RADIUS_ROW, clip);
    }
    let baseline = y + 6.5 + THOUGHT_LINE * 0.5 + 5.4;
    if let Some(time) = &thought.time {
        frame.text(
            FontKind::Ui,
            SMALL,
            x,
            baseline - 0.6,
            time,
            p.text_muted,
            clip,
        );
    }
    for (i, line) in lines.into_iter().enumerate() {
        let baseline = baseline + i as f32 * THOUGHT_LINE;
        let mut x = left;
        for (text, url) in line {
            let color = if url.is_some() {
                app.active_accent().text
            } else {
                p.text
            };
            let end = frame.text(FontKind::Ui, TEXT, x, baseline, text, color, clip);
            if let Some(url) = url {
                let link = Rect::new(x, baseline - 17.0, end - x, THOUGHT_LINE);
                let under = Rect::new(x, baseline + 2.5, end - x, 1.0);
                frame.rect_clipped(under, color.alpha(0.6), 0.0, clip);
                hits.links.push((link.intersect(clip), url.to_owned()));
            }
            x = end;
        }
    }
    hits.thoughts.push((row.intersect(clip), thought.clone()));
    h
}
