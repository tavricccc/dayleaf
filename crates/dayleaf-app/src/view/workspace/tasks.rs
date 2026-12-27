//! Every task of the notes, in groups by when it is due, with the finished ones folded away.

use dayleaf_i18n::t;
use dayleaf_markdown::todos::{Todo, sort_by_day};
use dayleaf_render::{FontKind, Frame, Rect};

use crate::app::App;
use crate::app::animation::NumberPlace;
use crate::app::workspace::writing::{TasksHits, local_today};
use crate::icons::{self, UiIcon};
use crate::theme::{PAPER_MAX_WIDTH, RADIUS_ROW};
use crate::view::writing::page::{
    HEAD_H, HeadTools, LABEL_H, SMALL, draw_hero_header_with_color, draw_label, draw_none, margin,
};
use crate::view::writing::tiles::{draw_chip, draw_thumb, flow_chips, measure_chip};
use crate::view::writing::todo_row::{BLEED, TodoRows};

/// Space between two groups.
const GROUP_GAP: f32 = 16.0;
const CHIP_ROW: f32 = 38.0;

/// Draw the Tasks page inside `app.layout.editor`.
pub(crate) fn draw(app: &mut App, frame: &mut Frame<'_>) {
    let area = app.layout.editor;
    app.writing.tasks.hits = TasksHits::default();
    if area.w <= 0.0 || area.h <= 0.0 {
        return;
    }
    let p = app.palette;
    let accent = app.active_accent();
    let mouse = app.page_mouse();
    let today = local_today();
    let mut hits = TasksHits::default();
    frame.rect(area, p.editor_bg);

    let open_count = app.writing.index.todos.iter().filter(|t| !t.done).count();
    let late_count = app
        .writing
        .index
        .todos
        .iter()
        .filter(|t| !t.done && t.day.is_some_and(|d| d < today))
        .count();
    let late_line = if late_count > 0 {
        format!("{late_count} 件過期")
    } else {
        String::new()
    };
    let late_color = if late_count > 0 {
        p.late_color()
    } else {
        p.text_muted
    };
    draw_hero_header_with_color(
        app,
        frame,
        area,
        (NumberPlace::Tasks, open_count, open_count as i64),
        t!("writing-area-tasks"),
        &late_line,
        late_color,
    );
    if app.writing.index.has_inbox {
        hits.open_inbox_btn = HeadTools::new(area).icon(app, frame, UiIcon::FileText);
    }

    let x = area.x + margin(area);
    let w = (area.w - margin(area) * 2.0).clamp(1.0, PAPER_MAX_WIDTH);
    let list = Rect::new(
        area.x,
        area.y + HEAD_H,
        area.w,
        (area.bottom() - 8.0 - area.y - HEAD_H).max(0.0),
    );
    let scroll = app.writing.tasks.scroll;
    let mut y = list.y - scroll;

    // The todos behind the filter, by day; what was finished on this visit stays in its group.
    let filter = app.writing.tasks.tag_filter.clone();
    let ticked = &app.writing.tasks.ticked;
    let (mut done, mut open): (Vec<Todo>, Vec<Todo>) = (app.writing.index.todos.iter())
        .filter(|todo| filter.as_ref().is_none_or(|tag| todo.tags.contains(tag)))
        .cloned()
        .partition(|todo| todo.done && !ticked.contains(&todo.id));
    // By day alone: ticking one must not move it to the end of its day.
    sort_by_day(&mut open);
    open.sort_by_key(|todo| todo.day.map_or(i64::MAX, |day| day.to_days()));
    done.sort_by_key(|todo| std::cmp::Reverse(todo.day.map(|day| day.to_days())));
    let group = |todo: &Todo| match todo.day {
        Some(day) if day < today => t!("writing-tasks-late"),
        Some(day) if day == today => t!("writing-area-today"),
        Some(_) => t!("writing-tasks-next"),
        None => t!("writing-tasks-no-date"),
    };

    frame.within(list, |frame| {
        // Tags as plain words in a row (chosen: accent).
        if !app.writing.index.tags.is_empty() {
            let tags = app.writing.index.tags.iter().cloned().map(Some);
            let chips: Vec<Option<String>> = std::iter::once(None).chain(tags).collect();
            let label = |tag: &Option<String>| match tag {
                Some(tag) => tag.clone(),
                None => t!("writing-tasks-all").to_owned(),
            };
            let mut tx = x;
            for tag in chips {
                let text = label(&tag);
                let tw = frame.measure(FontKind::Ui, SMALL, &text);
                let chip = Rect::new(tx, y, tw + 16.0, 28.0);
                let (chosen, over) = (filter == tag, chip.contains(mouse.0, mouse.1));
                let color = if chosen {
                    accent.text
                } else if over {
                    p.text
                } else {
                    p.text_muted
                };
                frame.text(FontKind::Ui, SMALL, tx, y + 18.0, &text, color, list);
                hits.tag_chips.push((chip.intersect(list), tag));
                tx += tw + 24.0;
            }
            let _ = (draw_chip, flow_chips, measure_chip);
            y += CHIP_ROW + 4.0;
        }

        let rows = |on| TodoRows {
            today,
            on,
            x,
            w,
            clip: list,
        };
        let late_label = t!("writing-tasks-late");
        let mut last: Option<&str> = None;
        for todo in &open {
            let name = group(todo);
            if last != Some(name) {
                if last.is_some() {
                    y += GROUP_GAP;
                }
                // Late group has no title per spec.
                if name != late_label {
                    draw_label(app, frame, x, y + 3.0, name, list);
                    y += LABEL_H + 3.0;
                }
                last = Some(name);
            }
            let on = todo.day.filter(|&day| day == today);
            y += rows(on).draw(app, frame, y, todo, &mut hits.todos);
        }
        if open.is_empty() {
            draw_none(app, frame, x, y, t!("writing-tasks-none"), list);
            y += 40.0;
        }
        if !done.is_empty() {
            y += GROUP_GAP;
            let shown = app.writing.tasks.shows_done;
            let row = Rect::new(x - BLEED, y, w + BLEED * 2.0, 34.0);
            if row.contains(mouse.0, mouse.1) {
                frame.rect_clipped(row, p.ink_wash(), RADIUS_ROW, list);
            }
            let turn = if shown {
                std::f32::consts::FRAC_PI_2
            } else {
                0.0
            };
            let at = (x + 9.5, y + 17.0);
            icons::chevron_turned(frame, at, 8.0, turn, p.text_muted, list);
            let title = t!("writing-tasks-done", count = done.len());
            let color = p.text_muted;
            frame.text(FontKind::Ui, SMALL, x + 30.0, y + 21.7, &title, color, list);
            hits.done_header = row.intersect(list);
            y += 36.0;
            if shown {
                for todo in &done {
                    y += rows(None).draw(app, frame, y, todo, &mut hits.todos);
                }
            }
        }
    });
    hits.todos.clip(list);

    let max = (y + scroll + 16.0 - list.bottom()).max(0.0);
    let tasks = &mut app.writing.tasks;
    tasks.max_scroll = max;
    tasks.hits = hits;
    // The list may have become shorter; what was beyond its end comes back on the next frame.
    if tasks.scroll > max {
        tasks.scroll = max;
        app.request_redraw();
    }
    draw_thumb(frame, &p, list, scroll, max);
}
