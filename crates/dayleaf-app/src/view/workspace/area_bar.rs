//! The three places as an icon capsule at the bottom left of a narrow window.

use dayleaf_render::{Color, Frame, Rect};

use crate::app::App;
use crate::app::workspace::writing::WritingArea;
use crate::icons;
use crate::view::draw_card;

const CAPSULE_H: f32 = 58.0;
const PLUS_SLOT: f32 = 58.0;

pub(crate) fn draw(app: &mut App, frame: &mut Frame<'_>) {
    app.writing.tabs.clear();
    let area = app.layout.tabs;
    if area.h <= 0.0 {
        return;
    }
    let p = app.palette;
    let accent = app.active_accent();
    let mouse = app.page_mouse();
    let capsule_w = (area.w - 16.0 - 16.0 - 12.0 - PLUS_SLOT).max(160.0);
    let capsule = Rect::new(
        area.x + 16.0,
        (area.bottom() - 20.0 - CAPSULE_H).max(area.y),
        capsule_w,
        CAPSULE_H,
    );
    draw_card(
        frame,
        &p,
        capsule,
        (CAPSULE_H * 0.5).into(),
        p.popup_bg.alpha(1.0),
    );
    let inner = capsule.inset(6.0, 6.0);
    let w = inner.w / WritingArea::ALL.len() as f32;
    let place = app.writing_place();
    let chosen_bg = if p.dark {
        Color::hex(0xFFFFFF).alpha(0.11)
    } else {
        Color::hex(0x000000).alpha(0.06)
    };
    let mut tabs = Vec::with_capacity(WritingArea::ALL.len());
    for (i, kind) in WritingArea::ALL.into_iter().enumerate() {
        let tab = Rect::new(inner.x + i as f32 * w, inner.y, w, inner.h);
        let active = place == kind;
        let r = tab.h * 0.5;
        if active {
            frame.rounded(tab, chosen_bg, r);
        } else if tab.contains(mouse.0, mouse.1) {
            frame.rounded(tab, p.ink_wash(), r);
        }
        let color = if active { accent.text } else { p.text };
        icons::ui(
            frame,
            kind.icon(),
            (tab.x + tab.w * 0.5, tab.y + tab.h * 0.5),
            20.0,
            color,
            tab,
        );
        tabs.push((tab, kind));
    }
    app.writing.tabs = tabs;
}
