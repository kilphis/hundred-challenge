//! 色とフォント。見た目の調整はここだけ。
use crate::texview::Ink;
use gpui::{rgb, Hsla};

pub const BG: u32 = 0x12121a;
pub const PANEL: u32 = 0x1c1c28;
pub const PANEL2: u32 = 0x252536;
pub const PAPER: u32 = 0xf4efe4;
pub const PAPER_INK: u32 = 0x24242e;
pub const FG: u32 = 0xe4e4ee;
pub const DIM: u32 = 0x7d82a0;
pub const ACCENT: u32 = 0x7aa2f7;
pub const OK: u32 = 0x9ece6a;
pub const WARN: u32 = 0xe0af68;
pub const BAD: u32 = 0xf7768e;

pub const MATH: &str = "STIXGeneral";
pub const MONO: &str = "Menlo";
pub const UI: &str = "Hiragino Sans";

pub fn c(hex: u32) -> Hsla {
    rgb(hex).into()
}
/// 紙(明るい地)の上に組む数式
pub fn paper_ink() -> Ink {
    Ink { fg: c(PAPER_INK), bad: c(0xc0392b) }
}
/// 暗い地の上に組む数式
pub fn dark_ink() -> Ink {
    Ink { fg: c(FG), bad: c(BAD) }
}
