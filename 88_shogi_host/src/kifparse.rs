//! KIF 形式の棋譜を読む(平手の初形から始まるものだけ)。一手ずつ合法手と突き合わせて局面を再現する。
use crate::{kif, shogi::*};

pub struct Parsed {
    pub names: [Option<String>; 2],
    pub positions: Vec<Position>,
    pub moves: Vec<Move>,
    pub texts: Vec<String>,
    pub used: Vec<u32>,
    pub winner: Option<u8>,
    pub reason: &'static str,
}

const KAN: [char; 9] = ['一', '二', '三', '四', '五', '六', '七', '八', '九'];
// 長い名前を先に。種類の番号は shogi.rs の並びと同じ
const NAMES: [(&str, u8); 19] = [
    ("成香", 9), ("成桂", 10), ("成銀", 11), ("歩", 0), ("香", 1), ("桂", 2), ("銀", 3), ("金", 4), ("角", 5), ("飛", 6),
    ("玉", 7), ("王", 7), ("と", 8), ("杏", 9), ("圭", 10), ("全", 11), ("馬", 12), ("龍", 13), ("竜", 13),
];

fn digit(c: char) -> Option<usize> {
    match c {
        '１'..='９' => Some(c as usize - '１' as usize + 1),
        '1'..='9' => Some(c as usize - '1' as usize + 1),
        _ => None,
    }
}

/// 行き先(「７六」「同」)を読んで、残りを返す
fn dest(s: &str, prev: Option<u8>) -> Option<(u8, &str)> {
    if let Some(r) = s.strip_prefix('同') {
        return Some((prev?, r.trim_start_matches([' ', '　'])));
    }
    let mut it = s.chars();
    let f = digit(it.next()?)?;
    let r = it.next()?;
    let rank = KAN.iter().position(|&k| k == r).map(|i| i + 1).or_else(|| digit(r))?;
    Some((((rank - 1) * 9 + (9 - f)) as u8, it.as_str()))
}

/// 1手(行き先以降)。戻り値は (駒の種類, 成り, 打ち, 元のマス)
fn body(s: &str) -> Option<(u8, bool, bool, Option<usize>)> {
    let (kind, mut rest) = NAMES.iter().find_map(|(n, k)| s.strip_prefix(n).map(|r| (*k, r)))?;
    let (mut promote, mut drop) = (false, false);
    if let Some(r) = rest.strip_prefix("不成") {
        rest = r;
    } else if let Some(r) = rest.strip_prefix('成') {
        promote = true;
        rest = r;
    }
    if let Some(r) = rest.strip_prefix('打') {
        drop = true;
        rest = r;
    }
    let from = rest.strip_prefix('(').and_then(|r| {
        let mut it = r.chars();
        let (f, rk) = (digit(it.next()?)?, digit(it.next()?)?);
        Some((rk - 1) * 9 + (9 - f))
    });
    if !drop && from.is_none() {
        return None;
    }
    Some((kind, promote, drop, from))
}

/// 行末の「( 0:16/00:00:16)」から、その手の消費ミリ秒
fn used_ms(line: &str) -> u32 {
    let Some(i) = line.rfind('(') else { return 0 };
    let t = &line[i + 1..];
    let Some((a, _)) = t.split_once('/') else { return 0 };
    let Some((m, s)) = a.trim().split_once(':') else { return 0 };
    (m.trim().parse::<u32>().unwrap_or(0) * 60 + s.trim().parse::<u32>().unwrap_or(0)) * 1000
}

pub fn parse(text: &str) -> Result<Parsed, String> {
    let mut names: [Option<String>; 2] = [None, None];
    let mut positions = vec![Position::start()];
    let (mut moves, mut texts, mut used) = (vec![], vec![], vec![]);
    let mut term: Option<&'static str> = None;
    let mut foot: Option<Option<u8>> = None;
    for raw in text.lines() {
        let line = raw.trim_start_matches('\u{feff}').trim();
        if line.is_empty() || line.starts_with('#') || line.starts_with('*') || line.starts_with('&') {
            continue;
        }
        if line.starts_with('|') || line.starts_with("+--") {
            return Err("途中の局面から始まる棋譜は読み込めません(平手のみ)".into());
        }
        if line.starts_with("変化") {
            break;
        }
        if let Some((k, v)) = line.split_once(['：', ':']) {
            let v = v.trim();
            match k.trim() {
                "手合割" if v != "平手" && !v.is_empty() => return Err(format!("手合割「{v}」は読み込めません(平手のみ)")),
                "先手" | "下手" => names[0] = Some(v.chars().take(crate::defs::NAME_MAX).collect()),
                "後手" | "上手" => names[1] = Some(v.chars().take(crate::defs::NAME_MAX).collect()),
                _ => {}
            }
            if !line.starts_with(|c: char| c.is_ascii_digit()) {
                continue;
            }
        }
        if let Some(r) = line.strip_prefix("まで") {
            foot = Some(if r.contains("先手の勝ち") || r.contains("下手の勝ち") { Some(0) } else if r.contains("後手の勝ち") || r.contains("上手の勝ち") { Some(1) } else { None });
            continue;
        }
        let digits: String = line.chars().take_while(|c| c.is_ascii_digit()).collect();
        if digits.is_empty() {
            continue;
        }
        let n: usize = digits.parse().unwrap_or(0);
        let rest = line[digits.len()..].trim().trim_start_matches(['▲', '△', '☗', '☖']);
        if term.is_some() {
            break;
        }
        let word = |w: &str| rest.starts_with(w);
        term = if word("投了") { Some("投了") } else if word("詰") { Some("詰み") } else if word("切れ負け") || word("時間切れ") { Some("時間切れ") }
            else if word("千日手") { Some("千日手") } else if word("持将棋") { Some("持将棋") } else if word("入玉勝ち") { Some("入玉宣言") }
            else if word("反則負け") { Some("反則負け") } else if word("反則勝ち") { Some("反則勝ち") } else if word("中断") || word("不戦") { Some("中断") } else { None };
        if term.is_some() {
            continue;
        }
        let pos = positions.last().unwrap();
        let bad = || format!("{n}手目が読めません: {rest}");
        let (to, after) = dest(rest, moves.last().map(|m: &Move| m.to)).ok_or_else(bad)?;
        let (kind, promote, drop, from) = body(after).ok_or_else(bad)?;
        let m = pos
            .legal_moves()
            .into_iter()
            .find(|m| {
                m.to == to
                    && if drop { m.from < 0 && m.kind == kind } else { m.from == from.unwrap() as i8 && m.promote == promote }
            })
            .ok_or_else(|| format!("{n}手目が反則です: {rest}"))?;
        texts.push(kif::move_text(pos, &m, moves.last().map(|p: &Move| p.to)));
        positions.push(pos.make(&m));
        moves.push(m);
        used.push(used_ms(line));
        if moves.len() > 600 {
            return Err("手数が多すぎます".into());
        }
    }
    if moves.is_empty() {
        return Err("指し手が見つかりません".into());
    }
    let turn = positions.last().unwrap().turn;
    let (mut winner, reason) = match term {
        Some("投了") | Some("詰み") | Some("時間切れ") | Some("反則負け") => (Some(1 - turn), term.unwrap()),
        Some("入玉宣言") | Some("反則勝ち") => (Some(turn), term.unwrap()),
        Some("千日手") => (None, "千日手"),
        Some("持将棋") => (None, "持将棋"),
        _ => (None, "中断"),
    };
    if let Some(f) = foot {
        winner = f;
    }
    Ok(Parsed { names, positions, moves, texts, used, winner, reason })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn roundtrip_with_our_kif() {
        let mut p = Position::start();
        let (mut texts, mut moves) = (vec![], vec![]);
        // 先頭から数手(角交換を含む)を合法手から選ぶ
        for want in ["77>76", "33>34", "88>22+", "31>22", "-1>55:5"] {
            let ms = p.legal_moves();
            let m = if let Some((f, t)) = want.split_once('>') {
                let (t, pr) = (t.trim_end_matches('+'), t.ends_with('+'));
                let sq = |s: &str| ((s[1..].parse::<usize>().unwrap() - 1) * 9 + (9 - s[..1].parse::<usize>().unwrap())) as i8;
                if f == "-1" {
                    *ms.iter().find(|m| m.from < 0).unwrap()
                } else {
                    *ms.iter().find(|m| m.from == sq(f) && m.to as i8 == sq(t) && m.promote == pr).unwrap()
                }
            } else {
                unreachable!()
            };
            texts.push(kif::move_text(&p, &m, moves.last().map(|x: &Move| x.to)));
            p = p.make(&m);
            moves.push(m);
        }
        let k = kif::to_kif("2026/12/22 13:00:00", ["あ", "い"], "5分+30秒", &texts, &[0; 5], Some(0), "投了");
        let r = parse(&k).unwrap();
        assert_eq!(r.moves, moves);
        assert_eq!(r.texts, texts);
        assert_eq!(r.names[0].as_deref(), Some("あ"));
        assert_eq!((r.winner, r.reason), (Some(0), "投了"));
    }

    #[test]
    fn rejects_handicap_and_illegal() {
        assert!(parse("手合割：二枚落ち\n   1 ７六歩(77)\n").is_err());
        assert!(parse("   1 ７五歩(77)\n").is_err());
        assert!(parse("").is_err());
    }
}
