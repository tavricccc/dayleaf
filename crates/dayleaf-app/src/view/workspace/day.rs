//! The diary fills the column below the selected week and any quick thoughts.

mod thought;

use dayleaf_markdown::daily::DateKey;
use dayleaf_render::{FontKind, Frame, Rect};

use crate::app::App;
use crate::app::workspace::writing::{DayViewHits, active_diary_day};
use crate::theme::RADIUS_ROW;
use crate::view::writing::page::{SMALL, TEXT, margin};
use crate::view::writing::todo_row::BLEED;

const THOUGHT_LINE: f32 = 23.0;
const TIME_W: f32 = 50.0;

fn column_width(app: &App, panel: Rect) -> f32 {
    (panel.w - 2.0 * margin(panel)).min(app.markdown_content_width())
}

fn row_height(lines: usize) -> f32 {
    lines.max(1) as f32 * THOUGHT_LINE + 13.0
}

impl App {
    /// Use the same wrapping as the painted rows. Empty days reserve no space.
    pub(crate) fn jottings_height(
        &self,
        day: DateKey,
        body: Rect,
        renderer: Option<&dayleaf_render::Renderer>,
    ) -> f32 {
        let thoughts = self.writing.index.thoughts_on(day);
        if thoughts.is_empty() {
            return 0.0;
        }
        let width = column_width(self, body) - TIME_W;
        let limit = (body.h * 0.32).min((body.h - 70.0).max(0.0));
        let mut height = 20.0;
        for thought in thoughts {
            let lines = thought
                .text
                .lines()
                .map(|source| {
                    let Some(renderer) = renderer else {
                        return 1;
                    };
                    thought::Line::new(source)
                        .wrap(width, |s| renderer.measure(FontKind::Ui, TEXT, s))
                        .len()
                })
                .sum();
            height += row_height(lines);
            if height >= limit {
                return limit;
            }
        }
        height
    }
}

pub(crate) fn draw(app: &mut App, frame: &mut Frame<'_>) {
    let Some(day) = active_diary_day(app).filter(|_| app.layout.day_header.h > 0.0) else {
        app.writing.day.hits = DayViewHits::default();
        return;
    };
    let mut hits = DayViewHits::default();
    super::calendar::draw(app, frame, day, &mut hits);
    draw_panel(app, frame, day, &mut hits);
    app.writing.day.hits = hits;
}

fn draw_panel(app: &mut App, frame: &mut Frame<'_>, day: DateKey, hits: &mut DayViewHits) {
    let panel = app.layout.day_panel;
    if panel.h <= 0.0 {
        return;
    }
    let p = app.palette;
    let x = panel.x + margin(panel);
    let w = column_width(app, panel);
    frame.rect(Rect::new(x, panel.bottom() - 1.0, w, 1.0), p.border);
    let list = panel.inset(0.0, 4.0);
    let scroll = app.writing.day.panel_scroll;
    let mut y = list.y + 6.0 - scroll;
    frame.within(list, |frame| {
        for thought in app.writing.index.thoughts_on(day) {
            y += draw_thought(app, frame, (x, y, w), thought, list, hits);
        }
    });
    let max = (y + scroll + 6.0 - list.bottom()).max(0.0);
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
    let h = row_height(lines.len());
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
