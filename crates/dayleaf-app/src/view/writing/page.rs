//! What the four pages have in common: the title, the labels, and the round-less
//! buttons beside a title.

use dayleaf_render::{FontKind, Frame, Rect};

use crate::app::App;
use crate::app::animation::NumberPlace;
use crate::icons::{self, Direction, UiIcon};
pub(crate) use crate::layout::page::*;
use crate::theme::RADIUS_ROW;

/// Draw the minimal hero header: a large thin 76px number with two stacked 16px lines at its foot.
/// Line 1 is drawn in `ink`, line 2 in `soft ink`. Returns the right edge of the header block.
pub(crate) fn draw_hero_header(
    app: &App,
    frame: &mut Frame<'_>,
    area: Rect,
    (place, number, order): (NumberPlace, usize, i64),
    line1: &str,
    line2: &str,
) -> f32 {
    draw_hero_header_with_color(
        app,
        frame,
        area,
        (place, number, order),
        line1,
        line2,
        app.palette.text_muted,
    )
}

/// Same as [`draw_hero_header`], with a custom colour for line 2.
pub(crate) fn draw_hero_header_with_color(
    app: &App,
    frame: &mut Frame<'_>,
    area: Rect,
    (place, number, order): (NumberPlace, usize, i64),
    line1: &str,
    line2: &str,
    line2_color: dayleaf_render::Color,
) -> f32 {
    let p = &app.palette;
    let x = area.x + margin(area);
    let num_size = if matches!(place, NumberPlace::Day | NumberPlace::Calendar) {
        46.0
    } else if area.w < NARROW {
        60.0
    } else {
        76.0
    };
    let num_baseline = area.y + num_size * 0.78;
    let tracking = -0.045 * num_size;
    let mut end = x - 4.0;
    // Digits that roll reach above the head.
    let clip = Rect::new(
        area.x,
        area.y - num_size * 0.5,
        area.w,
        area.h + num_size * 0.5,
    );
    let mut buf = [0u8; 4];
    let mut roll = app.motion.number_roll.get();
    let digits = roll.step(place, number, order, app.motion_shown());
    let travel = if roll.goes_up { 0.42 } else { -0.42 } * num_size;
    app.motion.number_roll.set(roll);
    for (i, digit) in digits.into_iter().enumerate() {
        if i > 0 {
            end += tracking;
        }
        let x = end;
        let mut draw = |ch: char, dy: f32, opacity: f32| {
            let color = p.text.alpha(p.text.a * opacity);
            let s = ch.encode_utf8(&mut buf);
            frame.text(
                FontKind::Display,
                num_size,
                x,
                num_baseline + dy,
                s,
                color,
                clip,
            )
        };
        let t = digit.progress;
        if let Some(old) = digit.old {
            draw(old, -travel * t, (1.0 - t).powi(2));
        }
        end = draw(digit.digit, travel * (1.0 - t), t);
    }
    let side_x = end + 12.0;
    let line_size = if area.w < NARROW { 15.0 } else { 16.0 };
    let end1 = frame.text(
        FontKind::Ui,
        line_size,
        side_x,
        num_baseline - 20.0,
        line1,
        p.text,
        area,
    );
    let end2 = frame.text(
        FontKind::Ui,
        line_size,
        side_x,
        num_baseline + 1.0,
        line2,
        line2_color,
        area,
    );
    end1.max(end2)
}

/// The buttons at the right end of the title line, laid out from right to left.
pub(crate) struct HeadTools {
    right: f32,
    y: f32,
}

impl HeadTools {
    pub(crate) fn new(area: Rect) -> Self {
        Self {
            right: area.right() - margin(area) + 8.0,
            y: area.y - 1.0,
        }
    }

    fn place(&mut self, w: f32) -> Rect {
        let rect = Rect::new(self.right - w, self.y, w, 32.0);
        self.right = rect.x - 6.0;
        rect
    }

    pub(crate) fn icon(&mut self, app: &App, frame: &mut Frame<'_>, icon: UiIcon) -> Rect {
        let rect = self.place(34.0);
        let color = wash_when_hovered(app, frame, rect);
        icons::ui(frame, icon, center(rect), 18.0, color, rect);
        rect
    }

    pub(crate) fn arrow(&mut self, app: &App, frame: &mut Frame<'_>, dir: Direction) -> Rect {
        let rect = self.place(34.0);
        draw_arrow(app, frame, rect, dir);
        rect
    }

    pub(crate) fn chip(&mut self, app: &App, frame: &mut Frame<'_>, title: &str) -> Rect {
        let tw = frame.measure(FontKind::Ui, SMALL, title);
        let rect = self.place(tw + 12.0);
        let (x, y) = app.page_mouse();
        let color = if rect.contains(x, y) {
            app.palette.text
        } else {
            app.palette.text_muted
        };
        frame.text(
            FontKind::Ui,
            SMALL,
            rect.x + 6.0,
            rect.y + 20.5,
            title,
            color,
            rect,
        );
        rect
    }
}

/// Draw an arrow that turns a page.
pub(crate) fn draw_arrow(app: &App, frame: &mut Frame<'_>, rect: Rect, dir: Direction) {
    let color = wash_when_hovered(app, frame, rect);
    icons::chevron(frame, center(rect), 9.0, dir, color, rect);
}

fn wash_when_hovered(app: &App, frame: &mut Frame<'_>, rect: Rect) -> dayleaf_render::Color {
    let (x, y) = app.page_mouse();
    if rect.contains(x, y) {
        frame.rounded(rect, app.palette.ink_wash(), RADIUS_ROW);
        app.palette.text
    } else {
        app.palette.text_muted
    }
}

fn center(rect: Rect) -> (f32, f32) {
    (rect.x + rect.w * 0.5, rect.y + rect.h * 0.5)
}

/// Draw the quiet words over a group of rows, whose text starts at `x`.
pub(crate) fn draw_label(app: &App, frame: &mut Frame<'_>, x: f32, y: f32, text: &str, clip: Rect) {
    let color = app.palette.text_muted;
    frame.text(FontKind::Ui, SMALL, x, y + 17.0, text, color, clip);
}

/// One short sentence where there is nothing yet.
pub(crate) fn draw_none(app: &App, frame: &mut Frame<'_>, x: f32, y: f32, text: &str, clip: Rect) {
    let color = app.palette.text_dim;
    frame.text(FontKind::Ui, TEXT, x, y + 23.0, text, color, clip);
}
