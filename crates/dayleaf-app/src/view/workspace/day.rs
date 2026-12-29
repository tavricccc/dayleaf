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
    HEAD_H, HeadTools, SMALL, TEXT, draw_arrow, draw_hero_header, draw_none, header_height, margin,
    week_height,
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
    draw_header(app, frame, area, day, &mut hits);
    draw_panel(app, frame, day, &mut hits);
    app.writing.day.hits = hits;
}

pub(super) fn draw_home(app: &mut App, frame: &mut Frame<'_>) {
    let area = app.layout.editor;
    let today = local_today();
    let day = app.writing.day.selected.unwrap_or(today);
    let mut hits = DayViewHits::default();
    let p = app.palette;
    frame.rect(area, p.editor_bg);
    let header = header_height(area.w) + 40.0 + app.writing.day.extra_height(day, area.w, area.h);
    let head = Rect::new(area.x, area.y, area.w, header);
    draw_header(app, frame, head, day, &mut hits);
    let list = Rect::new(area.x, head.bottom(), area.w, (area.h - header).max(0.0));
    let x = area.x + margin(area);
    let rows = TodoRows {
        today,
        on: Some(day),
        x,
        w: (area.w - margin(area) * 2.0).max(1.0),
        clip: list,
    };
    let todos = app.day_todos(day, today);
    let scroll = app.writing.day.panel_scroll;
    let mut y = list.y + 8.0 - scroll;
    frame.within(list, |frame| {
        if todos.is_empty() {
            draw_none(
                app,
                frame,
                x,
                y,
                if day < today {
                    t!("writing-day-no-tasks-past")
                } else {
                    t!("writing-day-no-tasks")
                },
                list,
            );
        }
        for todo in &todos {
            y += rows.draw(app, frame, y, todo, &mut hits.todos);
        }
    });
    hits.todos.clip(list);
    let max = (y + scroll + 84.0 - list.bottom()).max(0.0);
    app.writing.day.panel_max_scroll = max;
    app.writing.day.panel_scroll = scroll.min(max);
    crate::view::writing::tiles::draw_thumb(frame, &p, list, scroll, max);
    app.writing.day.hits = hits;
}

fn draw_header(app: &App, frame: &mut Frame<'_>, area: Rect, day: DateKey, hits: &mut DayViewHits) {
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
        &day.month_zh_tw(today),
        day.weekday_zh_tw(),
    );
    let mut tools = HeadTools::new(area);
    hits.month_toggle = tools.chip(
        app,
        frame,
        if app.writing.day.expanded {
            t!("writing-week")
        } else {
            t!("writing-area-calendar")
        },
    );
    if day != today {
        hits.back_to_today = tools.chip(app, frame, t!("writing-back-to-today"));
    }
    let p = app.palette;
    let accent = app.active_accent();
    let mouse = app.page_mouse();
    let side = margin(area);
    let top = area.y + HEAD_H;
    let h = week_height(area.w);
    let extra = (area.h - header_height(area.w) - 40.0).max(0.0);
    let left = area.x + side;
    let width = (area.w - side * 2.0).max(1.0);
    let mid = top + extra * 0.5;
    hits.prev_week = Rect::new(left, mid, 26.0, h);
    hits.next_week = Rect::new(left + width - 26.0, mid, 26.0, h);
    draw_arrow(app, frame, hits.prev_week, crate::icons::Direction::Left);
    draw_arrow(app, frame, hits.next_week, crate::icons::Direction::Right);
    let grid = Rect::new(left + 26.0, top, (width - 52.0).max(1.0), h + extra);
    let cell_w = grid.w / 7.0;
    let state = &app.writing.day;
    let shift = state.shift
        + state
            .motion
            .map_or(0.0, |(dx, _, clock)| dx * (1.0 - clock.progress()));
    let first = day.start_of_month();
    let row = (day.day - 1 + first.weekday_sun0()) / 7;
    let weeks = (first.weekday_sun0()
        + dayleaf_markdown::daily::days_in_month(day.year, day.month))
    .div_ceil(7);
    // Keep the selected week in place as the rows above and below it are revealed.
    let expansion = state.expansion();
    let pitch = (grid.h - (1.0 - expansion) * h) / weeks as f32 + (1.0 - expansion) * h;
    let start_y = top - row as f32 * h * (1.0 - expansion);
    let sunday = first.week(0)[0];
    frame.within(grid, |frame| {
        for r in 0..weeks {
            let y = start_y + r as f32 * pitch;
            if y >= grid.bottom() || y + pitch <= top {
                continue;
            }
            for col in -7_i32..14 {
                let cell = Rect::new(grid.x + col as f32 * cell_w + shift, y, cell_w, pitch);
                let clip = cell.intersect(grid);
                if clip.w <= 0.0 || clip.h <= 0.0 {
                    continue;
                }
                let d = if state.expanded && !(0..7).contains(&col) {
                    let other = if col < 0 {
                        first.add_days(-1)
                    } else {
                        first.add_days(32)
                    };
                    other.start_of_month().week(0)[0]
                        .add_days(i64::from(r) * 7 + i64::from(col.rem_euclid(7)))
                } else {
                    sunday.add_days(i64::from(r) * 7 + i64::from(col))
                };
                let selected = d == day;
                if selected || cell.contains(mouse.0, mouse.1) {
                    frame.rect_clipped(
                        cell.inset(1.0, 1.0),
                        if selected { accent.soft } else { p.ink_wash() },
                        9.0,
                        grid,
                    );
                }
                let color = if selected || d == today {
                    accent.text
                } else if extra > 0.0 && d.month != day.month {
                    p.text_dim
                } else {
                    p.text
                };
                let cx = cell.x + cell.w * 0.5;
                if pitch >= 43.0 {
                    let label = d.weekday_short_zh_tw();
                    let w = frame.measure(FontKind::Ui, SMALL, label);
                    frame.text(
                        FontKind::Ui,
                        SMALL,
                        cx - w * 0.5,
                        y + 14.0,
                        label,
                        p.text_muted,
                        clip,
                    );
                }
                let label = d.day.to_string();
                let w = frame.measure(FontKind::Ui, TEXT, &label);
                frame.text(
                    FontKind::Ui,
                    TEXT,
                    cx - w * 0.5,
                    y + pitch * 0.5 + if pitch >= 43.0 { 11.0 } else { 4.0 },
                    &label,
                    color,
                    clip,
                );
                if app.writing.index.written_days.contains(&d)
                    || app
                        .writing
                        .index
                        .todos
                        .iter()
                        .any(|t| !t.done && t.day == Some(d))
                {
                    frame.rect_clipped(
                        Rect::new(cx - 1.5, cell.bottom() - 6.0, 3.0, 3.0),
                        accent.fill,
                        1.5,
                        clip,
                    );
                }
                hits.week_days.push((clip, d));
            }
        }
    });
    let bar = Rect::new(left, area.bottom() - 42.0, width.min(244.0), 34.0);
    frame.rounded(bar, p.ink_wash(), 17.0);
    hits.tasks = Rect::new(bar.x + 2.0, bar.y + 2.0, bar.w * 0.5 - 2.0, 30.0);
    hits.diary = Rect::new(bar.x + bar.w * 0.5, bar.y + 2.0, bar.w * 0.5 - 2.0, 30.0);
    for (r, label, active) in [
        (hits.tasks, t!("writing-area-tasks"), app.home_shown()),
        (hits.diary, t!("writing-diary"), !app.home_shown()),
    ] {
        if active {
            frame.rounded(r, p.editor_bg, 15.0);
        }
        let w = frame.measure(FontKind::Ui, SMALL, label);
        frame.text(
            FontKind::Ui,
            SMALL,
            r.x + (r.w - w) * 0.5,
            r.y + 19.5,
            label,
            if active { p.text } else { p.text_muted },
            r,
        );
    }
}

fn draw_panel(app: &mut App, frame: &mut Frame<'_>, day: DateKey, hits: &mut DayViewHits) {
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
    frame.within(list, |frame| {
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
