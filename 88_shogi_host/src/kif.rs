//! 棋譜の表記(KIF 形式)
use crate::shogi::*;

const NAMES: [&str; 14] = ["歩", "香", "桂", "銀", "金", "角", "飛", "玉", "と", "成香", "成桂", "成銀", "馬", "龍"];
const ZEN: [&str; 9] = ["１", "２", "３", "４", "５", "６", "７", "８", "９"];
const KAN: [&str; 9] = ["一", "二", "三", "四", "五", "六", "七", "八", "九"];

fn sq_name(sq: usize) -> String {
    format!("{}{}", ZEN[8 - sq % 9], KAN[sq / 9])
}

/// 「▲７六歩(77)」のような1手の表記。prev_to は直前の手の行き先(同じなら「同」)
pub fn move_text(before: &Position, m: &Move, prev_to: Option<u8>) -> String {
    let mark = if before.turn == 0 { "▲" } else { "△" };
    let dest = if prev_to == Some(m.to) { "同　".to_string() } else { sq_name(m.to as usize) };
    let name = NAMES[m.kind as usize];
    if m.from < 0 {
        return format!("{mark}{dest}{name}打");
    }
    let f = m.from as usize;
    let c = before.turn;
    let suffix = if m.promote {
        "成"
    } else if can_promote_kind(m.kind) && (in_zone(c, f / 9) || in_zone(c, m.to as usize / 9)) {
        "不成"
    } else {
        ""
    };
    format!("{mark}{dest}{name}{suffix}({}{})", 9 - f % 9, f / 9 + 1)
}

fn clock(secs: u32) -> String {
    format!("{}:{:02}", secs / 60, secs % 60)
}

/// 日本時間の「2026/12/22 13:05:00」
pub fn jst_now() -> String {
    use std::time::{SystemTime, UNIX_EPOCH};
    let secs = SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs() as i64).unwrap_or(0) + 9 * 3600;
    let (days, rem) = (secs.div_euclid(86400), secs.rem_euclid(86400));
    let z = days + 719468;
    let era = z.div_euclid(146097);
    let doe = z - era * 146097;
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = if mp < 10 { mp + 3 } else { mp - 9 };
    let y = yoe + era * 400 + if m <= 2 { 1 } else { 0 };
    format!("{y}/{m:02}/{d:02} {:02}:{:02}:{:02}", rem / 3600, rem % 3600 / 60, rem % 60)
}

/// 対局の記録を KIF 形式の文字列にする。texts は「▲７六歩(77)」形式、used は各手の消費ミリ秒
pub fn to_kif(started: &str, names: [&str; 2], time: &str, texts: &[String], used: &[u32], winner: Option<u8>, reason: &str) -> String {
    let mut s = format!("開始日時：{started}\n手合割：平手\n先手：{}\n後手：{}\n持ち時間：{time}\n手数----指手---------消費時間--\n", names[0], names[1]);
    let mut total = [0u32; 2];
    for (i, t) in texts.iter().enumerate() {
        let sec = used.get(i).copied().unwrap_or(0) / 1000;
        total[i % 2] += sec;
        let body: String = t.chars().skip(1).collect();
        let tt = total[i % 2];
        s += &format!("{:>4} {:<14}( {}/{:02}:{:02}:{:02})\n", i + 1, body, clock(sec), tt / 3600, tt % 3600 / 60, tt % 60);
    }
    let last = match reason {
        "詰み" => "詰み",
        "投了" => "投了",
        "時間切れ" => "切れ負け",
        "千日手" => "千日手",
        "入玉宣言" => "入玉勝ち",
        "引き分け合意" | "最大手数(持将棋)" | "持将棋" => "持将棋",
        "中断" => "中断",
        _ => "反則負け",
    };
    s += &format!("{:>4} {}\n", texts.len() + 1, last);
    let n = texts.len();
    let mark = match winner {
        Some(0) => format!("まで{n}手で先手の勝ち"),
        Some(_) => format!("まで{n}手で後手の勝ち"),
        None if last == "持将棋" => format!("まで{n}手で持将棋"),
        None if last == "中断" => format!("まで{n}手で中断"),
        None => format!("まで{n}手で千日手"),
    };
    s + &mark + "\n"
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn first_move_text() {
        let p = Position::start();
        let m = Move { from: 6 * 9 + 2, to: 5 * 9 + 2, kind: P, promote: false };
        assert_eq!(move_text(&p, &m, None), "▲７六歩(77)");
    }

    #[test]
    fn date_shape() {
        assert_eq!(jst_now().len(), 19);
    }
}
