//! Paper and floating surfaces with two-layer paper shadows and crisp physical-pixel hairlines.

use dayleaf_render::Corners;
use dayleaf_render::{Color, Frame, Rect};

use super::{hairline, snap_rect};
use crate::theme::Palette;

/// Draw a floating surface (96% `popup_bg` + 1-physical-pixel `border` + `floating` shadow).
///
/// Desktop replacement for iOS Liquid Glass.
pub(crate) fn draw_floating(frame: &mut Frame<'_>, p: &Palette, rect: Rect, radius: Corners) {
    let scale = frame.scale();
    let snapped = snap_rect(rect, scale);
    let px = hairline(scale);
    let covered = frame.covered(snapped, radius);
    let shadow_a = if p.dark { 0.50 } else { 0.14 };
    frame.shadow(
        snapped,
        radius,
        24.0,
        10.0,
        Color::hex(0x000000).alpha(shadow_a),
        Some(covered),
    );
    // Opaque: without a backdrop blur, see-through panels just show garbled text underneath.
    let fill = p.popup_bg.alpha(1.0);
    let edge = snapped.inset(-px, -px);
    frame.rect_except(edge, p.paper_tokens().border, radius + px, covered);
    frame.rounded(snapped, fill, radius);
}
