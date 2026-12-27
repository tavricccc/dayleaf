//! The week above the diary expands into a month in the same column.

use dayleaf_i18n::t;
use dayleaf_markdown::daily::DateKey;
use dayleaf_render::{FontKind, Frame, Rect};

use crate::app::App;
use crate::app::animation::NumberPlace;
use crate::app::workspace::writing::{DayViewHits, local_today};
use crate::icons::Direction;
use crate::view::writing::page::{
    DATE_TITLE, HeadTools, SMALL, WEEKDAYS, draw_arrow, draw_hero_header, margin, picker_rows,
};

pub(super) fn draw(app: &App, frame: &mut Frame<'_>, day: DateKey, hits: &mut DayViewHits) {
    let area = app.layout.day_header;
    let month = app.writing.day.month;
    let today = local_today();
    let anchor = month.unwrap_or(day);
    let p = app.palette;
    frame.rect(area, p.editor_bg);
    let mut tools = HeadTools::new(area);
    hits.next = tools.arrow(app, frame, Direction::Right);
    hits.previous = tools.arrow(app, frame, Direction::Left);
    let left = area.x + margin(area);
    let right = if month.is_some() || day != today {
        hits.back_to_today = tools.chip(app, frame, t!("writing-back-to-today"));
        hits.back_to_today.x
    } else {
        hits.previous.x
    };
    hits.toggle = Rect::new(left - 6.0, area.y, right - left, DATE_TITLE - 6.0);
    let order = i64::from(anchor.year) * 12 + i64::from(anchor.month);
    let end = if month.is_some() {
        draw_hero_header(
            app,
            frame,
            area,
            (NumberPlace::Calendar, anchor.month as usize, order),
            "月",
            &anchor.year.to_string(),
        )
    } else {
        draw_hero_header(
            app,
            frame,
            area,
            (
                NumberPlace::Day,
                day.day as usize,
                order * 31 + i64::from(day.day),
            ),
            &format!("{}月", day.month),
            day.weekday_zh_tw(),
        )
    };
    let arrow = Rect::new(end.min(right - 26.0), area.y + 6.0, 26.0, 28.0);
    draw_arrow(
        app,
        frame,
        arrow,
        if month.is_some() {
            Direction::Up
        } else {
            Direction::Down
        },
    );

    let rows = picker_rows(month);
    let first = anchor.add_days(-i64::from(anchor.weekday_sun0()));
    let width = (area.w - 2.0 * margin(area)) / 7.0;
    let height = (area.h - DATE_TITLE - WEEKDAYS) / rows as f32;
    let top = area.y + DATE_TITLE;
    for (i, name) in ["日", "一", "二", "三", "四", "五", "六"]
        .into_iter()
        .enumerate()
    {
        let w = frame.measure(FontKind::Ui, SMALL, name);
        let x = left + i as f32 * width + (width - w) * 0.5;
        frame.text(FontKind::Ui, SMALL, x, top + 14.0, name, p.text_muted, area);
    }
    let mouse = app.page_mouse();
    let accent = app.active_accent().text;
    for i in 0..rows * 7 {
        let date = first.add_days(i64::from(i));
        let cell = Rect::new(
            left + (i % 7) as f32 * width,
            top + WEEKDAYS + (i / 7) as f32 * height,
            width,
            height,
        );
        let color = if date == day || date == today || cell.contains(mouse.0, mouse.1) {
            accent
        } else if month.is_some() && anchor.month != date.month {
            p.text_dim
        } else {
            p.text
        };
        let size = (height - 6.0).clamp(11.0, 17.0);
        let label = date.day.to_string();
        let w = frame.measure(FontKind::Ui, size, &label);
        let mid = cell.x + width * 0.5;
        let y = cell.y + height * 0.5 + size * 0.26;
        frame.text(FontKind::Ui, size, mid - w * 0.5, y, &label, color, cell);
        if date == day {
            frame.rect(Rect::new(mid - 10.0, y + 2.0, 20.0, 1.5), accent);
        }
        if app.writing.index.written_days.contains(&date) && height >= 29.0 {
            frame.rounded(
                Rect::new(mid - 2.0, cell.bottom() - 5.0, 4.0, 4.0),
                accent,
                2.0,
            );
        }
        hits.week_days.push((cell, date));
    }
}
