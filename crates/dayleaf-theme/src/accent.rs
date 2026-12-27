//! User-selectable accent hues and WCAG-derived accent colors.
//!
//! `ios/Dayleaf/Core/Hue.swift` mirrors [`Accent::of`], so iOS and desktop produce
//! identical colors for every hue in light and dark. The same percentages are in
//! `cloud/dayleaf-sync-worker/public/css/tokens.css`.

use crate::{PaperTokens, Rgba};

/// The colors to choose from, for both folders and the interface accent.
///
/// The numeric `u8` discriminants are persisted in config/settings and shared
/// with iOS (`Hue.swift`); do not renumber them.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Default)]
#[repr(u8)]
pub enum Hue {
    /// Blue (`#2B7FFE`).
    Blue = 0,
    /// Orange (`#FF6801`).
    Orange = 1,
    /// Green (`#019866`).
    Green = 2,
    /// Purple (`#7007E7`).
    Purple = 3,
    /// Pink (`#F63299`).
    Pink = 4,
    /// Yellow (`#F0B001`).
    Yellow = 5,
    /// Teal (`#009589`).
    Teal = 6,
    /// Magenta (`#8A0094`).
    Magenta = 7,
    /// Gray (`#52525C`), the default folder color.
    Gray = 8,
    /// Cyan (`#0091B8`).
    Cyan = 9,
    /// Leaf green (`#3F7A56`), the default accent hue.
    #[default]
    Leaf = 10,
}

impl Hue {
    /// Display order in settings, the default first.
    pub const ALL: [Hue; 11] = [
        Hue::Leaf,
        Hue::Blue,
        Hue::Cyan,
        Hue::Teal,
        Hue::Green,
        Hue::Yellow,
        Hue::Orange,
        Hue::Pink,
        Hue::Magenta,
        Hue::Purple,
        Hue::Gray,
    ];

    /// Stored numeric identifier matching iOS `Hue.rawValue`.
    pub const fn id(self) -> u8 {
        self as u8
    }

    /// Decode a stored numeric identifier.
    pub const fn from_id(id: u8) -> Option<Self> {
        match id {
            0 => Some(Self::Blue),
            1 => Some(Self::Orange),
            2 => Some(Self::Green),
            3 => Some(Self::Purple),
            4 => Some(Self::Pink),
            5 => Some(Self::Yellow),
            6 => Some(Self::Teal),
            7 => Some(Self::Magenta),
            8 => Some(Self::Gray),
            9 => Some(Self::Cyan),
            10 => Some(Self::Leaf),
            _ => None,
        }
    }

    /// Base saturated RGB color of this hue.
    pub const fn color(self) -> Rgba {
        match self {
            Self::Leaf => Rgba::hex(0x3F7A56),
            Self::Blue => Rgba::hex(0x2B7FFE),
            Self::Cyan => Rgba::hex(0x0091B8),
            Self::Teal => Rgba::hex(0x009589),
            Self::Green => Rgba::hex(0x019866),
            Self::Yellow => Rgba::hex(0xF0B001),
            Self::Orange => Rgba::hex(0xFF6801),
            Self::Pink => Rgba::hex(0xF63299),
            Self::Magenta => Rgba::hex(0x8A0094),
            Self::Purple => Rgba::hex(0x7007E7),
            Self::Gray => Rgba::hex(0x52525C),
        }
    }

    /// Traditional Chinese (Taiwan) display name.
    pub const fn name_zh_tw(self) -> &'static str {
        match self {
            Self::Leaf => "葉綠",
            Self::Blue => "藍色",
            Self::Cyan => "湖藍色",
            Self::Teal => "青綠色",
            Self::Green => "綠色",
            Self::Yellow => "黃色",
            Self::Orange => "橘色",
            Self::Pink => "桃紅色",
            Self::Magenta => "紫紅色",
            Self::Purple => "紫色",
            Self::Gray => "灰色",
        }
    }

    /// Folder card body color: gray folders stay paper-neutral; colored folders use the hue.
    pub const fn folder_color(self, dark: bool) -> Rgba {
        if matches!(self, Self::Gray) {
            if dark {
                Rgba::hex(0x454545)
            } else {
                Rgba::hex(0xFAFAFA)
            }
        } else {
            self.color()
        }
    }

    /// Derived accent color set for light (`dark = false`) or dark (`dark = true`) mode.
    pub fn accent(self, dark: bool) -> Accent {
        Accent::of(self, dark)
    }
}

/// Colors derived from a [`Hue`]: what is chosen, done or current, and the main button.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Accent {
    /// Checked boxes, caret, the shown day and the main button.
    pub fill: Rgba,
    /// Text and check marks on `fill`: always the paper.
    pub on_fill: Rgba,
    /// Behind a chosen item, a written day or a chip.
    pub soft: Rgba,
    /// Text and icons on `soft`, and links.
    pub text: Rgba,
    /// Quiet accent for written-day bars and lines.
    pub quiet: Rgba,
}

impl Accent {
    /// The accent colors of `hue`. All mixing happens in Oklab:
    ///
    /// | | light | dark |
    /// | --- | --- | --- |
    /// | `fill` | hue | 64% hue + 36% white |
    /// | `on_fill` | paper `#FFFFFF` | paper `#0D0E0D` |
    /// | `soft` | 15% hue + paper | 26% hue + paper |
    /// | `text` | hue | 64% hue + 36% white |
    /// | `quiet` | 40% hue + paper | 42% hue + paper |
    pub fn of(hue: Hue, dark: bool) -> Self {
        let base = hue.color();
        let paper = PaperTokens::for_dark(dark).editor_bg;
        let white = Rgba::hex(0xFFFFFF);
        if dark {
            let fill = if matches!(hue, Hue::Leaf) {
                Rgba::hex(0x9ED3B2)
            } else {
                mix_oklab(base, white, 0.64)
            };
            let soft = mix_oklab(base, paper, 0.26);
            let quiet = mix_oklab(base, paper, 0.42);
            Self {
                fill,
                on_fill: paper,
                soft,
                text: fill,
                quiet,
            }
        } else {
            let soft = mix_oklab(base, paper, 0.15);
            let quiet = mix_oklab(base, paper, 0.40);
            Self {
                fill: base,
                on_fill: paper,
                soft,
                text: base,
                quiet,
            }
        }
    }
}

/// CSS `color-mix(in oklab, a share, b)` of two opaque colors.
pub fn mix_oklab(a: Rgba, b: Rgba, share: f32) -> Rgba {
    let (a, b) = (to_oklab(a), to_oklab(b));
    from_oklab(std::array::from_fn(|i| b[i] + (a[i] - b[i]) * share))
}

fn to_oklab(c: Rgba) -> [f32; 3] {
    let [r, g, b] = [c.r, c.g, c.b].map(|v| {
        if v <= 0.04045 {
            v / 12.92
        } else {
            ((v + 0.055) / 1.055).powf(2.4)
        }
    });
    let l = (0.412_221_46 * r + 0.536_332_55 * g + 0.051_445_995 * b).cbrt();
    let m = (0.211_903_5 * r + 0.680_699_5 * g + 0.107_396_96 * b).cbrt();
    let s = (0.088_302_46 * r + 0.281_718_85 * g + 0.629_978_7 * b).cbrt();
    [
        0.210_454_26 * l + 0.793_617_8 * m - 0.004_072_047 * s,
        1.977_998_5 * l - 2.428_592_2 * m + 0.450_593_7 * s,
        0.025_904_037 * l + 0.782_771_77 * m - 0.808_675_77 * s,
    ]
}

fn from_oklab([l, a, b]: [f32; 3]) -> Rgba {
    let cube = |v: f32| v * v * v;
    let long = cube(l + 0.396_337_78 * a + 0.215_803_76 * b);
    let medium = cube(l - 0.105_561_346 * a - 0.063_854_17 * b);
    let short = cube(l - 0.089_484_18 * a - 1.291_485_5 * b);
    let [r, g, b] = [
        4.076_741_7 * long - 3.307_711_6 * medium + 0.230_969_94 * short,
        -1.268_438 * long + 2.609_757_4 * medium - 0.341_319_38 * short,
        -0.004_196_086_3 * long - 0.703_418_6 * medium + 1.707_614_7 * short,
    ]
    .map(|v| {
        let v = if v <= 0.003_130_8 {
            v * 12.92
        } else {
            1.055 * v.powf(1.0 / 2.4) - 0.055
        };
        v.clamp(0.0, 1.0)
    });
    Rgba { r, g, b, a: 1.0 }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::format_hex_rgb;

    #[test]
    fn hue_ids_roundtrip() {
        for hue in Hue::ALL {
            assert_eq!(Hue::from_id(hue.id()), Some(hue));
        }
        assert_eq!(Hue::from_id(11), None);
        assert_eq!(Hue::default(), Hue::ALL[0]);
        assert_eq!(Hue::default().id(), 10);
    }

    #[test]
    fn derived_accent_table_matches_ios_hue_swift() {
        let expected: [(Hue, [&str; 4], [&str; 4]); 11] = [
            (
                Hue::Leaf,
                ["#3F7A56", "#FFFFFF", "#E1EAE4", "#3F7A56"],
                ["#9ED3B2", "#0D0E0D", "#1A271E", "#9ED3B2"],
            ),
            (
                Hue::Blue,
                ["#2B7FFE", "#FFFFFF", "#E0EDFF", "#2B7FFE"],
                ["#7CB0FF", "#0D0E0D", "#182943", "#7CB0FF"],
            ),
            (
                Hue::Cyan,
                ["#0091B8", "#FFFFFF", "#E0EEF5", "#0091B8"],
                ["#79B9D2", "#0D0E0D", "#162C33", "#79B9D2"],
            ),
            (
                Hue::Teal,
                ["#009589", "#FFFFFF", "#E0EFEC", "#009589"],
                ["#7ABBB2", "#0D0E0D", "#172D29", "#7ABBB2"],
            ),
            (
                Hue::Green,
                ["#019866", "#FFFFFF", "#E0F0E7", "#019866"],
                ["#7ABD9B", "#0D0E0D", "#172D22", "#7ABD9B"],
            ),
            (
                Hue::Yellow,
                ["#F0B001", "#FFFFFF", "#FDF4E3", "#F0B001"],
                ["#F6CE82", "#0D0E0D", "#3F3319", "#F6CE82"],
            ),
            (
                Hue::Orange,
                ["#FF6801", "#FFFFFF", "#FFEAE0", "#FF6801"],
                ["#FFA479", "#0D0E0D", "#442516", "#FFA479"],
            ),
            (
                Hue::Pink,
                ["#F63299", "#FFFFFF", "#FFE4EF", "#F63299"],
                ["#FF8ABD", "#0D0E0D", "#421D2D", "#FF8ABD"],
            ),
            (
                Hue::Magenta,
                ["#8A0094", "#FFFFFF", "#EFDDF0", "#8A0094"],
                ["#B770BC", "#0D0E0D", "#2B152C", "#B770BC"],
            ),
            (
                Hue::Purple,
                ["#7007E7", "#FFFFFF", "#E6E1FF", "#7007E7"],
                ["#9C7EF6", "#0D0E0D", "#22193F", "#9C7EF6"],
            ),
            (
                Hue::Gray,
                ["#52525C", "#FFFFFF", "#E3E3E5", "#52525C"],
                ["#8C8C93", "#0D0E0D", "#1D1E1F", "#8C8C93"],
            ),
        ];

        for (hue, light_exp, dark_exp) in expected {
            for (dark, exp) in [(false, light_exp), (true, dark_exp)] {
                let a = Accent::of(hue, dark);
                let got = [
                    format_hex_rgb(a.fill),
                    format_hex_rgb(a.on_fill),
                    format_hex_rgb(a.soft),
                    format_hex_rgb(a.text),
                ];
                assert_eq!(got, exp, "hue={hue:?} dark={dark}");
            }
        }
    }
}
