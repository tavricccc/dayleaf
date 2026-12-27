//! Measures the pages share.

use dayleaf_render::Rect;

/// Height of the hero header (large number + breathing room), down to what follows it.
pub(crate) const HEAD_H: f32 = 96.0;
/// Height of the small words over a group of rows.
pub(crate) const LABEL_H: f32 = 28.0;
/// Text size of the pages, and of the quiet words on them.
pub(crate) const TEXT: f32 = 15.0;
pub(crate) const SMALL: f32 = 13.0;
/// Below this width a page is laid out like on a phone.
pub(crate) const NARROW: f32 = 600.0;

pub(crate) const DATE_TITLE: f32 = 58.0;
pub(crate) const WEEKDAYS: f32 = 20.0;

/// Height of the tabs of a narrow window, with the space below them.
pub(crate) const TABS_H: f32 = 78.0;

pub(crate) fn picker_rows(month: Option<dayleaf_markdown::daily::DateKey>) -> u32 {
    month.map_or(1, |first| {
        (first.weekday_sun0() + dayleaf_markdown::daily::days_in_month(first.year, first.month))
            .div_ceil(7)
    })
}

/// Space on both sides of the text of a page.
pub(crate) fn margin(area: Rect) -> f32 {
    if area.w < NARROW { 20.0 } else { 36.0 }
}
